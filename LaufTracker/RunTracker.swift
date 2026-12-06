import AVFoundation
import CoreLocation
import Foundation
import Observation

/// Records a run via GPS (iOS 17 `CLLocationUpdate` API, also works in the background).
@MainActor
@Observable
final class RunTracker {
    enum Phase { case idle, running, paused }

    // MARK: Live values for the UI
    private(set) var phase: Phase = .idle
    private(set) var distance: Double = 0  // meters
    private(set) var elapsed: TimeInterval = 0  // seconds excluding pauses
    private(set) var currentPace: Double?  // s/km, rolling over ~30 s
    private(set) var points: [RoutePoint] = []
    private(set) var splits: [Double] = []
    private(set) var accuracy: Double?
    private(set) var authorization: CLAuthorizationStatus = .notDetermined

    var isAuthorized: Bool {
        authorization == .authorizedWhenInUse || authorization == .authorizedAlways
    }

    // MARK: Internal
    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private var gpsTask: Task<Void, Never>?
    @ObservationIgnored private var background: CLBackgroundActivitySession?
    @ObservationIgnored private var lastLocation: CLLocation?
    @ObservationIgnored private var runningSince: Date?
    @ObservationIgnored private var accumulated: TimeInterval = 0
    @ObservationIgnored private var segment = 0
    @ObservationIgnored private var startDate = Date()
    @ObservationIgnored private var splitDistance: Double = 0
    @ObservationIgnored private var splitTime: TimeInterval = 0
    @ObservationIgnored private var window: [(t: TimeInterval, d: Double)] = []
    @ObservationIgnored private let speech = AVSpeechSynthesizer()

    // MARK: Lifecycle

    /// Called when the run tab opens: requests permission and warms up GPS.
    func prepare() {
        authorization = manager.authorizationStatus
        if authorization == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
        if isAuthorized { startGPS() }
    }

    /// Called by the UI once per second.
    func refresh() {
        let status = manager.authorizationStatus
        if status != authorization { authorization = status }
        if isAuthorized { startGPS() }
        guard phase == .running else { return }
        updateElapsed()
        if let lastT = window.last?.t, elapsed - lastT > 10 {
            currentPace = nil  // standing still
        }
    }

    func start() {
        reset()
        startDate = Date()
        background = CLBackgroundActivitySession()
        runningSince = Date()
        phase = .running
        startGPS()
    }

    func pause() {
        guard phase == .running else { return }
        updateElapsed()
        accumulated = elapsed
        runningSince = nil
        currentPace = nil
        window = []
        phase = .paused
    }

    func resume() {
        guard phase == .paused else { return }
        segment += 1
        lastLocation = nil  // no distance across the pause
        runningSince = Date()
        phase = .running
    }

    /// Finishes the run. Returns `nil` if it was too short to save.
    func finish() -> Run? {
        if phase == .running { updateElapsed() }
        let run =
            distance >= 50
            ? Run(date: startDate, distance: distance, duration: elapsed, route: points, splits: splits)
            : nil
        reset()
        return run
    }

    func discard() { reset() }

    // MARK: GPS

    private func startGPS() {
        guard gpsTask == nil else { return }
        gpsTask = Task { [weak self] in
            do {
                for try await update in CLLocationUpdate.liveUpdates(.fitness) {
                    guard let self else { return }
                    if let loc = update.location { self.handle(loc) }
                }
            } catch {
                self?.gpsTask = nil
            }
        }
    }

    private func handle(_ loc: CLLocation) {
        accuracy = loc.horizontalAccuracy
        guard phase == .running else { return }
        // Drop inaccurate or stale points.
        guard loc.horizontalAccuracy >= 0, loc.horizontalAccuracy <= 25,
            abs(loc.timestamp.timeIntervalSinceNow) < 10
        else { return }

        updateElapsed()
        if let last = lastLocation {
            let step = loc.distance(from: last)
            let dt = loc.timestamp.timeIntervalSince(last.timestamp)
            guard dt > 0 else { return }
            if step / dt > 10 { return }  // > 36 km/h: GPS jump
            if step < 3 { return }  // noise while standing
            distance += step
        }
        lastLocation = loc
        points.append(
            RoutePoint(
                lat: loc.coordinate.latitude,
                lon: loc.coordinate.longitude,
                alt: loc.altitude,
                time: loc.timestamp,
                seg: segment))

        // Current pace over the last 30 seconds.
        let now = elapsed
        window.append((now, distance))
        window.removeAll { now - $0.t > 30 }
        if let first = window.first, distance - first.d >= 15, now > first.t {
            currentPace = (now - first.t) / ((distance - first.d) / 1000)
        }
        checkSplits()
    }

    private func checkSplits() {
        while distance - splitDistance >= 1000 {
            let split = elapsed - splitTime
            splits.append(split)
            splitDistance += 1000
            splitTime = elapsed
            announce(km: splits.count, split: split)
        }
    }

    // MARK: Voice announcements

    private func announce(km: Int, split: TimeInterval) {
        guard !UserDefaults.standard.bool(forKey: "voiceOff") else { return }
        let avg = elapsed / (distance / 1000)
        let text =
            "\(km) Kilometer. Zeit \(Fmt.spoken(elapsed)). "
            + "Letzter Kilometer \(Fmt.spokenPace(split)). "
            + "Durchschnitt \(Fmt.spokenPace(avg))."

        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(
            .playback, mode: .voicePrompt,
            options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers])
        try? session.setActive(true)

        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "de-DE")
        speech.speak(utterance)

        // Restore music volume after the announcement.
        Task {
            try? await Task.sleep(for: .seconds(10))
            if !self.speech.isSpeaking {
                try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            }
        }
    }

    // MARK: Helpers

    private func updateElapsed() {
        if let since = runningSince {
            elapsed = accumulated + Date().timeIntervalSince(since)
        }
    }

    private func reset() {
        background?.invalidate()
        background = nil
        phase = .idle
        distance = 0
        elapsed = 0
        currentPace = nil
        points = []
        splits = []
        lastLocation = nil
        runningSince = nil
        accumulated = 0
        segment = 0
        splitDistance = 0
        splitTime = 0
        window = []
    }
}
