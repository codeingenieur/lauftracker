import Foundation
import CoreLocation
import Observation
import AVFoundation

/// Zeichnet einen Lauf per GPS auf (iOS 17 CLLocationUpdate-API, läuft auch im Hintergrund).
@MainActor
@Observable
final class RunTracker {
    enum Phase { case idle, running, paused }

    // MARK: Live-Werte für die UI
    private(set) var phase: Phase = .idle
    private(set) var distance: Double = 0            // Meter
    private(set) var elapsed: TimeInterval = 0       // Sekunden ohne Pausen
    private(set) var currentPace: Double?            // s/km, gleitend über ~30 s
    private(set) var points: [RoutePoint] = []
    private(set) var splits: [Double] = []
    private(set) var accuracy: Double?
    private(set) var authorization: CLAuthorizationStatus = .notDetermined

    var isAuthorized: Bool {
        authorization == .authorizedWhenInUse || authorization == .authorizedAlways
    }

    // MARK: Intern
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

    // MARK: Lebenszyklus

    /// Beim Öffnen des Lauf-Tabs: Berechtigung anfragen und GPS vorwärmen.
    func prepare() {
        authorization = manager.authorizationStatus
        if authorization == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
        if isAuthorized { startGPS() }
    }

    /// Wird jede Sekunde von der UI aufgerufen.
    func refresh() {
        let status = manager.authorizationStatus
        if status != authorization { authorization = status }
        if isAuthorized { startGPS() }
        guard phase == .running else { return }
        updateElapsed()
        if let lastT = window.last?.t, elapsed - lastT > 10 {
            currentPace = nil   // steht gerade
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
        lastLocation = nil      // keine Distanz über die Pause hinweg
        runningSince = Date()
        phase = .running
    }

    /// Beendet den Lauf. Gibt nil zurück, wenn er zu kurz zum Speichern war.
    func finish() -> Run? {
        if phase == .running { updateElapsed() }
        let run = distance >= 50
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
        // Ungenaue oder veraltete Punkte verwerfen
        guard loc.horizontalAccuracy >= 0, loc.horizontalAccuracy <= 25,
              abs(loc.timestamp.timeIntervalSinceNow) < 10 else { return }

        updateElapsed()
        if let last = lastLocation {
            let d = loc.distance(from: last)
            let dt = loc.timestamp.timeIntervalSince(last.timestamp)
            guard dt > 0 else { return }
            if d / dt > 10 { return }   // > 36 km/h: GPS-Sprung
            if d < 3 { return }         // Rauschen im Stand
            distance += d
        }
        lastLocation = loc
        points.append(RoutePoint(lat: loc.coordinate.latitude,
                                 lon: loc.coordinate.longitude,
                                 alt: loc.altitude,
                                 time: loc.timestamp,
                                 seg: segment))

        // Aktuelle Pace über die letzten 30 Sekunden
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

    // MARK: Sprachansage

    private func announce(km: Int, split: TimeInterval) {
        guard !UserDefaults.standard.bool(forKey: "voiceOff") else { return }
        let avg = elapsed / (distance / 1000)
        let text = "\(km) Kilometer. Zeit \(Fmt.spoken(elapsed)). "
            + "Letzter Kilometer \(Fmt.spokenPace(split)). "
            + "Durchschnitt \(Fmt.spokenPace(avg))."

        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .voicePrompt,
                                 options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers])
        try? session.setActive(true)

        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "de-DE")
        speech.speak(utterance)

        // Musik nach der Ansage wieder laut machen
        Task {
            try? await Task.sleep(for: .seconds(10))
            if !self.speech.isSpeaking {
                try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            }
        }
    }

    // MARK: Helfer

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
