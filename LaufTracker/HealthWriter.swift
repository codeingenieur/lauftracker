import CoreLocation
import HealthKit
import SwiftData

/// Writes runs recorded in the app to Apple Health as outdoor running workouts (with route, distance,
/// pauses and an energy estimate), so they show up in the Fitness app and count for the rings.
/// Only runs are written: other sports (padel …) are started on the watch, see docs/DECISIONS.md.
extension HealthStore {
    /// Marker in `Run.healthWorkoutID` for runs that are deliberately not written (a watch run covers them).
    static let skippedDuplicate = "skipped-duplicate"

    private var shareTypes: Set<HKSampleType> {
        [
            HKObjectType.workoutType(), HKSeriesType.workoutRoute(),
            HKQuantityType(.distanceWalkingRunning), HKQuantityType(.activeEnergyBurned),
        ]
    }

    /// True once the user allowed writing workouts (unlike reading, iOS does reveal this).
    var canWriteWorkouts: Bool {
        store.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized
    }

    /// Asks for write access if it was never asked – also for installs that connected before writing existed.
    func requestWriteAccessIfNeeded() async {
        guard isAvailable, isConnected,
            store.authorizationStatus(for: HKObjectType.workoutType()) == .notDetermined
        else { return }
        try? await store.requestAuthorization(toShare: shareTypes, read: [HKQuantityType(.bodyMass)])
    }

    /// Writes every run that isn't in Health yet. Runs that overlap a running workout from the watch are
    /// skipped – the watch already recorded them, and two workouts would double the rings.
    func syncRuns(_ runs: [Run], context: ModelContext) async {
        guard !isSyncingRuns else { return }
        isSyncingRuns = true
        defer { isSyncingRuns = false }
        await requestWriteAccessIfNeeded()
        guard canWriteWorkouts else { return }
        let watchRuns = workouts.filter { $0.group == .run }.map(\.interval)
        var changed = false
        for run in runs where run.healthWorkoutID.isEmpty {
            if watchRuns.contains(where: { $0.intersects(run.interval) }) {
                run.healthWorkoutID = Self.skippedDuplicate
            } else if let id = await save(run) {
                run.healthWorkoutID = id.uuidString
            } else {
                continue
            }
            changed = true
        }
        if changed { try? context.save() }
    }

    /// Writes one run; returns the workout's id or `nil` if Health refused.
    func save(_ run: Run) async -> UUID? {
        let interval = run.interval
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .running
        configuration.locationType = .outdoor
        let builder = HKWorkoutBuilder(healthStore: store, configuration: configuration, device: .local())
        do {
            try await builder.beginCollection(at: interval.start)
            try await builder.addSamples(
                [
                    quantitySample(.distanceWalkingRunning, .meter(), run.distance, interval),
                    quantitySample(.activeEnergyBurned, .kilocalorie(), await energy(for: run), interval),
                ])
            let pauses = pauseEvents(in: run.route)
            if !pauses.isEmpty { try await builder.addWorkoutEvents(pauses) }
            try await builder.addMetadata([HKMetadataKeyIndoorWorkout: false])
            try await builder.endCollection(at: interval.end)
            guard let workout = try await builder.finishWorkout() else { return nil }
            await saveRoute(run.route, for: workout)
            return workout.uuid
        } catch {
            lastError = "Lauf konnte nicht in Health gespeichert werden: \(error.localizedDescription)"
            return nil
        }
    }

    /// Workouts this app or its watch app wrote may be deleted from here; Health refuses others.
    func canDelete(_ workout: HealthWorkout) -> Bool {
        workout.bundleID.hasPrefix(Bundle.main.bundleIdentifier ?? "-")
    }

    /// Deletes a workout written by this app or its watch app, with its route, distance and energy.
    /// Returns false if Health refused; a workout that's already gone counts as deleted.
    @discardableResult
    func deleteWorkout(id: UUID) async -> Bool {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.workout(HKQuery.predicateForObject(with: id))], sortDescriptors: [], limit: 1)
        guard let workout = try? await descriptor.result(for: store).first else { return true }
        let linked = HKQuery.predicateForObjects(from: workout)
        let types: [HKSampleType] = [
            HKSeriesType.workoutRoute(), HKQuantityType(.distanceWalkingRunning), HKQuantityType(.activeEnergyBurned),
        ]
        for type in types {
            _ = try? await store.deleteObjects(of: type, predicate: linked)
        }
        do {
            try await store.delete(workout)
            workouts.removeAll { $0.id == id }
            return true
        } catch {
            lastError = "Health hat das Löschen abgelehnt: \(error.localizedDescription)"
            return false
        }
    }

    // MARK: - Pieces

    private func quantitySample(
        _ id: HKQuantityTypeIdentifier, _ unit: HKUnit, _ value: Double, _ interval: DateInterval
    ) -> HKQuantitySample {
        HKQuantitySample(
            type: HKQuantityType(id), quantity: HKQuantity(unit: unit, doubleValue: value),
            start: interval.start, end: interval.end)
    }

    /// Running costs roughly 1 kcal per kg body weight and km. Uses the latest weight from Health,
    /// 75 kg if there is none.
    private func energy(for run: Run) async -> Double {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(.bodyMass))],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)], limit: 1)
        let weight = (try? await descriptor.result(for: store))?.first?.quantity.doubleValue(
            for: .gramUnit(with: .kilo))
        return (weight ?? 75) * run.distance / 1000
    }

    /// A new route segment starts after each pause (see `RoutePoint.seg`): pause at the last point before,
    /// resume at the first point after.
    private func pauseEvents(in route: [RoutePoint]) -> [HKWorkoutEvent] {
        zip(route, route.dropFirst()).filter { $0.seg != $1.seg }.flatMap { before, after in
            [
                HKWorkoutEvent(
                    type: .pause, dateInterval: DateInterval(start: before.time, duration: 0), metadata: nil),
                HKWorkoutEvent(
                    type: .resume, dateInterval: DateInterval(start: after.time, duration: 0), metadata: nil),
            ]
        }
    }

    /// The GPS track, so the Fitness app shows the map. A missing route is not worth failing the workout over.
    private func saveRoute(_ route: [RoutePoint], for workout: HKWorkout) async {
        guard !route.isEmpty else { return }
        let locations = route.map { point in
            CLLocation(
                coordinate: CLLocationCoordinate2D(latitude: point.lat, longitude: point.lon),
                altitude: point.alt, horizontalAccuracy: 10, verticalAccuracy: 10, timestamp: point.time)
        }
        let builder = HKWorkoutRouteBuilder(healthStore: store, device: .local())
        do {
            try await builder.insertRouteData(locations)
            _ = try await builder.finishRoute(with: workout, metadata: nil)
        } catch {
            lastError = "Strecke konnte nicht in Health gespeichert werden: \(error.localizedDescription)"
        }
    }
}
