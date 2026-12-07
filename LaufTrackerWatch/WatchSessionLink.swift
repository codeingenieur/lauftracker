import Foundation
import WatchConnectivity

/// Watch side of the link to the iPhone: receives the plan and the live status of a run on the iPhone,
/// sends start/pause/resume/stop. The last plan is kept so the watch knows today's session without the phone.
@MainActor
@Observable
final class WatchSessionLink: NSObject {
    private(set) var plan: [WatchPlanDay] = []
    private(set) var phoneStatus: PhoneRunStatus?
    /// Short German note, e.g. why a start from the watch didn't work.
    var note: String?

    @ObservationIgnored private var lastStatusDate = Date.distantPast
    @ObservationIgnored private let session: WCSession? = WCSession.isSupported() ? .default : nil
    private static let planStorageKey = "watchPlan"

    /// A run on the iPhone is going on (status arrived in the last few seconds).
    var phoneRunActive: Bool {
        guard let phoneStatus, phoneStatus.phase != "idle" else { return false }
        return Date().timeIntervalSince(lastStatusDate) < 6
    }

    var today: WatchPlanDay? {
        plan.first { Calendar.current.isDateInToday($0.date) }
    }

    var upcoming: [WatchPlanDay] {
        plan.filter { $0.date > Date() && !Calendar.current.isDateInToday($0.date) }
    }

    func activate() {
        if let data = UserDefaults.standard.data(forKey: Self.planStorageKey) {
            plan = (try? JSONDecoder().decode([WatchPlanDay].self, from: data)) ?? []
        }
        guard let session, session.delegate == nil else { return }
        session.delegate = self
        session.activate()
    }

    func send(_ command: WatchCommand) {
        guard let session, session.isReachable else {
            note = "iPhone nicht erreichbar – ist es in der Nähe und LaufTracker offen?"
            return
        }
        note = nil
        session.sendMessage(
            [WatchLink.commandKey: command.rawValue],
            replyHandler: { reply in
                let text = reply[WatchLink.noteKey] as? String
                Task { @MainActor in self.note = text }
            },
            errorHandler: { error in
                Task { @MainActor in self.note = "Keine Verbindung zum iPhone: \(error.localizedDescription)" }
            })
    }

    fileprivate func receivePlan(_ data: Data) {
        guard let days = try? JSONDecoder().decode([WatchPlanDay].self, from: data) else { return }
        plan = days
        UserDefaults.standard.set(data, forKey: Self.planStorageKey)
    }

    fileprivate func receiveStatus(_ data: Data) {
        guard let status = try? JSONDecoder().decode(PhoneRunStatus.self, from: data) else { return }
        phoneStatus = status
        lastStatusDate = Date()
    }
}

extension WatchSessionLink: WCSessionDelegate {
    nonisolated func session(
        _ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?
    ) {
        let data = session.receivedApplicationContext[WatchLink.planKey] as? Data
        Task { @MainActor in
            if let data { self.receivePlan(data) }
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        let data = applicationContext[WatchLink.planKey] as? Data
        Task { @MainActor in
            if let data { self.receivePlan(data) }
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        let data = message[WatchLink.statusKey] as? Data
        Task { @MainActor in
            if let data { self.receiveStatus(data) }
        }
    }
}
