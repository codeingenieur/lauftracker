import CoreLocation
import HealthKit
import WatchKit

/// Records a run on the watch alone: an HKWorkoutSession collects heart rate, distance and energy,
/// CoreLocation adds the route. Guides run-walk intervals and announces every kilometer with a tap on the wrist.
/// The finished workout lands in Apple Health, where the iPhone app picks it up like any watch run.
@MainActor
@Observable
final class WorkoutManager: NSObject {
    enum Phase { case idle, starting, running, paused, ending, finished }

    /// What the summary screen shows after a run.
    struct Summary {
        var duration: TimeInterval
        var distance: Double
        var averageHeartRate: Double?
        var energy: Double
    }

    // MARK: Live values
    private(set) var phase: Phase = .idle
    private(set) var elapsed: TimeInterval = 0
    private(set) var distance: Double = 0
    private(set) var heartRate: Double?
    private(set) var energy: Double = 0
    private(set) var kilometerTimes: [TimeInterval] = []
    private(set) var intervals: RunWalkIntervals?
    private(set) var intervalPosition: RunWalkIntervals.Position?
    private(set) var summary: Summary?
    private(set) var errorText: String?

    var averagePace: Double? { distance > 50 ? elapsed / (distance / 1000) : nil }

    // MARK: Internal
    @ObservationIgnored private let store = HKHealthStore()
    @ObservationIgnored private var session: HKWorkoutSession?
    @ObservationIgnored private var builder: HKLiveWorkoutBuilder?
    @ObservationIgnored private var routeBuilder: HKWorkoutRouteBuilder?
    @ObservationIgnored private let location = CLLocationManager()
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var averageHeartRate: Double?
    /// Set by `discard()`: the session ends without saving anything.
    @ObservationIgnored private var isDiscarding = false
    /// The workout just saved, so the summary can delete it again.
    @ObservationIgnored private var savedWorkout: HKWorkout?

    // MARK: Permissions

    func requestAuthorization() async {
        // Distance and energy are written by the live builder – and need write access to be deleted again.
        let share: Set<HKSampleType> = [
            HKObjectType.workoutType(), HKSeriesType.workoutRoute(), HKQuantityType(.distanceWalkingRunning),
            HKQuantityType(.activeEnergyBurned),
        ]
        let read: Set<HKObjectType> = [
            HKQuantityType(.heartRate), HKQuantityType(.distanceWalkingRunning),
            HKQuantityType(.activeEnergyBurned), HKObjectType.workoutType(),
        ]
        try? await store.requestAuthorization(toShare: share, read: read)
        if location.authorizationStatus == .notDetermined {
            location.requestWhenInUseAuthorization()
        }
    }

    // MARK: Control

    /// Starts an outdoor run; with `intervals` the watch guides through run and walk phases.
    func start(intervals: RunWalkIntervals?) async {
        guard phase == .idle || phase == .finished else { return }
        reset()
        self.intervals = intervals
        phase = .starting
        await requestAuthorization()
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .running
        configuration.locationType = .outdoor
        do {
            let session = try HKWorkoutSession(healthStore: store, configuration: configuration)
            let builder = session.associatedWorkoutBuilder()
            builder.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: configuration)
            session.delegate = self
            builder.delegate = self
            self.session = session
            self.builder = builder
            routeBuilder = HKWorkoutRouteBuilder(healthStore: store, device: nil)
            let start = Date()
            session.startActivity(with: start)
            try await builder.beginCollection(at: start)
            location.delegate = self
            location.activityType = .fitness
            location.desiredAccuracy = kCLLocationAccuracyBest
            // No allowsBackgroundLocationUpdates: it throws without a `location` background mode, and the running
            // workout session already keeps the app (and GPS) alive with the screen off.
            location.startUpdatingLocation()
            phase = .running
            WKInterfaceDevice.current().play(.start)
            startTicker()
        } catch {
            errorText = "Training konnte nicht starten: \(error.localizedDescription)"
            phase = .idle
        }
    }

    func pause() {
        session?.pause()
    }

    func resume() {
        session?.resume()
    }

    /// Ends the session; saving happens once HealthKit confirms the end (see the session delegate).
    func end() {
        guard phase == .running || phase == .paused else { return }
        phase = .ending
        session?.end()
    }

    /// Ends a run started by mistake without saving anything to Health.
    func discard() {
        guard phase == .running || phase == .paused else { return }
        isDiscarding = true
        phase = .ending
        session?.end()
    }

    /// Removes the run just saved (workout, route, distance, energy) from Health and returns to the start screen.
    func deleteSavedRun() async {
        if let workout = savedWorkout {
            let linked = HKQuery.predicateForObjects(from: workout)
            let types: [HKSampleType] = [
                HKSeriesType.workoutRoute(), HKQuantityType(.distanceWalkingRunning),
                HKQuantityType(.activeEnergyBurned),
            ]
            for type in types {
                _ = try? await store.deleteObjects(of: type, predicate: linked)
            }
            do {
                try await store.delete(workout)
            } catch {
                errorText = "Löschen fehlgeschlagen: \(error.localizedDescription)"
                return
            }
        }
        WKInterfaceDevice.current().play(.click)
        reset()
    }

    /// Back to the start screen after the summary.
    func dismissSummary() {
        reset()
    }

    // MARK: Ticking

    private func startTicker() {
        ticker?.cancel()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                self?.tick()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private func tick() {
        guard let builder else { return }
        elapsed = builder.elapsedTime(at: Date())
        guard let intervals else { return }
        let position = intervals.position(at: elapsed)
        defer { intervalPosition = position }
        guard let previous = intervalPosition else { return }
        if let position, position.isRunning != previous.isRunning {
            // Two taps for "run", one long buzz for "walk" – distinguishable without looking.
            WKInterfaceDevice.current().play(position.isRunning ? .start : .stop)
        } else if position == nil {
            WKInterfaceDevice.current().play(.success)  // all rounds done
        }
    }

    /// One tap per kilometer, with the time of that kilometer kept for the summary.
    private func updateDistance(_ meters: Double) {
        distance = meters
        let completed = Int(meters / 1000)
        while kilometerTimes.count < completed {
            kilometerTimes.append(elapsed - kilometerTimes.reduce(0, +))
            WKInterfaceDevice.current().play(.notification)
        }
    }

    // MARK: Finishing

    private func finish(at end: Date) async {
        ticker?.cancel()
        location.stopUpdatingLocation()
        guard let builder else { return }
        if isDiscarding {
            // Never calling finishWorkout keeps the run out of Health entirely.
            try? await builder.endCollection(at: end)
            builder.discardWorkout()
            routeBuilder?.discard()
            WKInterfaceDevice.current().play(.directionDown)
            reset()
            return
        }
        do {
            try await builder.endCollection(at: end)
            let workout = try await builder.finishWorkout()
            if let workout, let routeBuilder {
                _ = try? await routeBuilder.finishRoute(with: workout, metadata: nil)
            }
            savedWorkout = workout
            summary = Summary(
                duration: builder.elapsedTime(at: end), distance: distance, averageHeartRate: averageHeartRate,
                energy: energy)
            phase = .finished
            WKInterfaceDevice.current().play(.success)
        } catch {
            errorText = "Speichern fehlgeschlagen: \(error.localizedDescription)"
            phase = .idle
        }
    }

    private func reset() {
        ticker?.cancel()
        session = nil
        builder = nil
        routeBuilder = nil
        elapsed = 0
        distance = 0
        heartRate = nil
        averageHeartRate = nil
        energy = 0
        kilometerTimes = []
        intervals = nil
        intervalPosition = nil
        summary = nil
        errorText = nil
        isDiscarding = false
        savedWorkout = nil
        phase = .idle
    }
}

// MARK: - HealthKit delegates

extension WorkoutManager: HKWorkoutSessionDelegate {
    nonisolated func workoutSession(
        _ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState,
        from fromState: HKWorkoutSessionState, date: Date
    ) {
        Task { @MainActor in
            switch toState {
            case .running:
                if self.phase == .paused { self.phase = .running }
            case .paused:
                self.phase = .paused
            case .ended:
                await self.finish(at: date)
            default:
                break
            }
        }
    }

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        Task { @MainActor in self.errorText = error.localizedDescription }
    }
}

extension WorkoutManager: HKLiveWorkoutBuilderDelegate {
    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}

    nonisolated func workoutBuilder(
        _ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>
    ) {
        let bpm = HKUnit.count().unitDivided(by: .minute())
        let heart = workoutBuilder.statistics(for: HKQuantityType(.heartRate))
        let current = heart?.mostRecentQuantity()?.doubleValue(for: bpm)
        let average = heart?.averageQuantity()?.doubleValue(for: bpm)
        let meters = workoutBuilder.statistics(for: HKQuantityType(.distanceWalkingRunning))?
            .sumQuantity()?.doubleValue(for: .meter())
        let kcal = workoutBuilder.statistics(for: HKQuantityType(.activeEnergyBurned))?
            .sumQuantity()?.doubleValue(for: .kilocalorie())
        Task { @MainActor in
            if let current { self.heartRate = current }
            if let average { self.averageHeartRate = average }
            if let meters { self.updateDistance(meters) }
            if let kcal { self.energy = kcal }
        }
    }
}

// MARK: - Route

extension WorkoutManager: CLLocationManagerDelegate {
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        // Poor fixes make the map zigzag; 50 m is what Apple's own workout route tolerates.
        let good = locations.filter { $0.horizontalAccuracy >= 0 && $0.horizontalAccuracy <= 50 }
        guard !good.isEmpty else { return }
        Task { @MainActor in
            guard self.phase == .running else { return }
            try? await self.routeBuilder?.insertRouteData(good)
        }
    }
}
