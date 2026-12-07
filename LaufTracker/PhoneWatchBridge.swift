import SwiftData
import UIKit
import WatchConnectivity

/// iPhone side of the watch link: sends the upcoming plan days, streams the live status while a run is recorded
/// on the iPhone, and carries out start/pause/resume/stop from the watch.
///
/// Starting needs the iPhone app in the foreground: iOS only lets the GPS start a background session from there.
/// Once running, pause/resume/stop also work with the phone locked in the pocket.
@MainActor
final class PhoneWatchBridge: NSObject {
    private let session: WCSession? = WCSession.isSupported() ? .default : nil
    private var tracker: RunTracker?
    private var context: ModelContext?
    private var health: HealthStore?
    private var statusLoop: Task<Void, Never>?
    private var lastSentPhase: RunTracker.Phase = .idle

    func start(tracker: RunTracker, context: ModelContext, health: HealthStore) {
        self.tracker = tracker
        self.context = context
        self.health = health
        guard let session, session.delegate == nil else { return }
        session.delegate = self
        session.activate()
        statusLoop = Task { [weak self] in
            while !Task.isCancelled {
                self?.sendStatusIfNeeded()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    // MARK: Plan

    /// Today and the next six days, with the current racket sport and target time.
    static func upcomingDays() -> [WatchPlanDay] {
        let target = UserDefaults.standard.object(forKey: "targetSeconds") as? Double ?? 6900
        let racePace = Fmt.pace(target / 21.0975)
        let today = Calendar.current.startOfDay(for: Date())
        let days = TrainingPlan.weeks(sport: RacketSport.load(), racePace: racePace).flatMap(\.days)
        return days.filter { $0.date >= today }.prefix(7).map { day in
            WatchPlanDay(
                date: day.date, title: day.main?.title ?? "Ruhetag", detail: day.main?.detail ?? "",
                minutes: day.main?.minutes ?? 0, kind: day.main?.kind.rawValue ?? "rest",
                isRun: day.main?.kind.isRun ?? false, extras: day.extras.map(\.title), racePace: racePace)
        }
    }

    /// Hands the plan to the watch; it arrives even if the watch app is closed right now.
    func sendPlan() {
        guard let session, session.activationState == .activated, session.isPaired, session.isWatchAppInstalled,
            let data = try? JSONEncoder().encode(Self.upcomingDays())
        else { return }
        try? session.updateApplicationContext([WatchLink.planKey: data])
    }

    // MARK: Live status

    private var currentStatus: PhoneRunStatus? {
        guard let tracker else { return nil }
        let phase: String
        switch tracker.phase {
        case .idle: phase = "idle"
        case .running: phase = "running"
        case .paused: phase = "paused"
        }
        return PhoneRunStatus(
            phase: phase, elapsed: tracker.elapsed, distance: tracker.distance, currentPace: tracker.currentPace,
            kilometers: tracker.splits.count)
    }

    /// Every second during a run, and once more when it ends so the watch leaves the remote screen.
    private func sendStatusIfNeeded() {
        guard let session, session.activationState == .activated, session.isReachable, let tracker,
            tracker.phase != .idle || lastSentPhase != .idle, let status = currentStatus,
            let data = try? JSONEncoder().encode(status)
        else { return }
        lastSentPhase = tracker.phase
        session.sendMessage([WatchLink.statusKey: data], replyHandler: nil, errorHandler: nil)
    }

    // MARK: Commands

    /// Returns a German note for the watch if the command could not be carried out.
    private func handle(_ command: WatchCommand) -> String? {
        guard let tracker else { return "Die iPhone-App ist noch nicht bereit." }
        switch command {
        case .start:
            guard tracker.phase == .idle else { return nil }
            guard UIApplication.shared.applicationState == .active, tracker.isAuthorized else {
                return "Öffne LaufTracker auf dem iPhone – dann klappt der Start von hier."
            }
            tracker.start()
        case .pause:
            tracker.pause()
        case .resume:
            tracker.resume()
        case .stop:
            guard tracker.phase != .idle else { return nil }
            guard let run = tracker.finish() else { return "Zu kurz zum Speichern (unter 50 m)." }
            context?.insert(run)
            try? context?.save()
            if let health, let context {
                Task { await health.syncRuns([run], context: context) }
            }
        }
        sendStatusIfNeeded()
        return nil
    }
}

extension PhoneWatchBridge: WCSessionDelegate {
    nonisolated func session(
        _ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?
    ) {
        Task { @MainActor in self.sendPlan() }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    /// Happens when the user switches to another watch; activate again for the new one.
    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in self.sendPlan() }
    }

    nonisolated func session(
        _ session: WCSession, didReceiveMessage message: [String: Any],
        replyHandler: @escaping ([String: Any]) -> Void
    ) {
        let raw = message[WatchLink.commandKey] as? String
        Task { @MainActor in
            let note = raw.flatMap(WatchCommand.init(rawValue:)).map(self.handle) ?? "Unbekannter Befehl."
            replyHandler(note.map { [WatchLink.noteKey: $0] } ?? [:])
        }
    }
}
