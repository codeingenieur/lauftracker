import Foundation
import HealthKit
import Observation

/// Coarse grouping of watch workouts for the plan, training load and colors.
enum WorkoutGroup: String, CaseIterable {
    case run, racket, strength, other
}

struct HRPoint {
    let date: Date
    let bpm: Double
}

/// A workout from Apple Health (usually recorded on the Apple Watch). Not persisted; it is read from
/// Health on every launch so Health stays the single source of truth.
struct HealthWorkout: Identifiable, Hashable {
    let id: UUID
    let type: HKWorkoutActivityType
    let start: Date
    let end: Date
    /// Seconds in motion (excluding pauses).
    let duration: TimeInterval
    /// Meters; only for running and walking.
    let distance: Double?
    let energy: Double?
    let avgHR: Double?
    let maxHR: Double?
    let source: String
    /// The app that wrote the workout. Health files the watch app under the iPhone app's id too.
    var bundleID: String = ""
    /// Written by the iPhone app itself (from a run in SwiftData) – not by the watch app.
    var isFromPhoneApp = false

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }

    var group: WorkoutGroup { Self.group(type) }
    var interval: DateInterval { DateInterval(start: start, end: max(start, end)) }

    var name: String {
        // HealthKit has no padel type, so racket workouts take the sport name from the plan settings.
        if group == .racket { return RacketSport.load(.standard).name }
        return Self.names[type] ?? "Training"
    }

    var icon: String {
        if group == .racket { return "figure.tennis" }
        return Self.icons[type] ?? "figure.mixed.cardio"
    }

    static func group(_ type: HKWorkoutActivityType) -> WorkoutGroup {
        switch type {
        case .running: return .run
        case .tennis, .pickleball, .squash, .racquetball, .badminton, .tableTennis: return .racket
        case .functionalStrengthTraining, .traditionalStrengthTraining, .coreTraining,
            .crossTraining, .highIntensityIntervalTraining:
            return .strength
        default: return .other
        }
    }

    private static let names: [HKWorkoutActivityType: String] = [
        .running: "Laufen", .walking: "Gehen", .hiking: "Wandern", .cycling: "Radfahren",
        .functionalStrengthTraining: "Funktionelles Krafttraining", .traditionalStrengthTraining: "Krafttraining",
        .coreTraining: "Core-Training", .highIntensityIntervalTraining: "HIIT", .crossTraining: "Cross-Training",
        .flexibility: "Beweglichkeit", .yoga: "Yoga", .swimming: "Schwimmen", .soccer: "Fußball",
        .cooldown: "Cooldown", .elliptical: "Crosstrainer", .rowing: "Rudern", .mixedCardio: "Cardio",
    ]

    private static let icons: [HKWorkoutActivityType: String] = [
        .running: "figure.run", .walking: "figure.walk", .hiking: "figure.hiking", .cycling: "figure.outdoor.cycle",
        .functionalStrengthTraining: "figure.strengthtraining.functional",
        .traditionalStrengthTraining: "figure.strengthtraining.traditional",
        .coreTraining: "figure.core.training", .highIntensityIntervalTraining: "figure.highintensity.intervaltraining",
        .crossTraining: "figure.cross.training", .flexibility: "figure.flexibility", .yoga: "figure.yoga",
        .swimming: "figure.pool.swim", .soccer: "figure.soccer", .cooldown: "figure.cooldown",
        .elliptical: "figure.elliptical", .rowing: "figure.rower",
    ]
}

/// Heart-rate analysis of one session: time in the five zones and training load (Edwards TRIMP).
struct HRSummary {
    /// Minutes in zones 1–5 (50–60 / 60–70 / 70–80 / 80–90 / 90–100 % of max heart rate).
    var zoneMinutes = [Double](repeating: 0, count: 5)
    var avg: Double?
    var max: Double?
    /// Share of the duration covered by heart-rate samples.
    var coverage: Double = 0

    /// Edwards TRIMP: minutes × zone number.
    var load: Double { zoneMinutes.enumerated().reduce(0) { $0 + $1.element * Double($1.offset + 1) } }
    var isUsable: Bool { coverage >= 0.5 }

    static let zoneNames = ["Sehr locker", "Locker", "Mittel", "Hart", "Maximal"]

    init() {}

    init(points: [HRPoint], interval: DateInterval, hrMax: Double) {
        guard !points.isEmpty, interval.duration > 0 else { return }
        var covered = 0.0
        var weighted = 0.0
        for (i, point) in points.enumerated() {
            let next = i + 1 < points.count ? points[i + 1].date : interval.end
            // Count gaps (pauses, loose watch) as 60 s at most.
            let dt = min(Swift.max(0, next.timeIntervalSince(point.date)), 60)
            covered += dt
            weighted += point.bpm * dt
            let pct = point.bpm / hrMax
            if pct >= 0.5 {
                zoneMinutes[Swift.min(4, Int((pct - 0.5) * 10))] += dt / 60
            }
        }
        avg = covered > 0 ? weighted / covered : nil
        max = points.map(\.bpm).max()
        coverage = Swift.min(1, covered / interval.duration)
    }
}

/// One session in the weekly load – a watch workout or a run recorded in the app.
struct LoadEntry {
    let date: Date
    let group: WorkoutGroup
    let load: Double
    /// `true` if there was no heart rate and the load is estimated from the duration.
    let estimated: Bool

    /// Without heart rate: minutes × typical zone (easy run ≈ zone 2, padel ≈ zone 3).
    static func estimate(minutes: Double, group: WorkoutGroup) -> Double {
        switch group {
        case .run: return minutes * 2
        case .racket: return minutes * 3
        case .strength: return minutes * 2
        case .other: return minutes * 1.5
        }
    }
}

struct DatedValue: Identifiable {
    let date: Date
    let value: Double
    var id: Date { date }
}

@MainActor
@Observable
final class HealthStore {
    static let connectedKey = "healthConnected"
    /// How many days of workouts and heart rate to read.
    static let workoutDays = 84

    var workouts: [HealthWorkout] = []
    var vo2Max: [DatedValue] = []
    var restingHR: [DatedValue] = []
    var hrv: [DatedValue] = []
    var lastError: String?
    var isLoading = false

    /// Guards `syncRuns`: launch and "run saved" may call it at the same time.
    @ObservationIgnored var isSyncingRuns = false
    /// Internal (not private) so `HealthWriter.swift` can write workouts.
    @ObservationIgnored let store = HKHealthStore()
    /// Observed (not ignored) so views that analyze heart rate refresh after a reload.
    private var heartRates: [HRPoint] = []

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }
    var isConnected: Bool { UserDefaults.standard.bool(forKey: Self.connectedKey) }

    private static let bpm = HKUnit.count().unitDivided(by: .minute())

    private var readTypes: Set<HKObjectType> {
        [
            HKObjectType.workoutType(),
            HKQuantityType(.heartRate), HKQuantityType(.restingHeartRate),
            HKQuantityType(.heartRateVariabilitySDNN), HKQuantityType(.vo2Max),
            HKQuantityType(.activeEnergyBurned), HKQuantityType(.distanceWalkingRunning),
        ]
    }

    /// Asks once for read access. For privacy reasons iOS does not reveal whether reading was allowed;
    /// without permission the queries simply return no data.
    func connect(runs: [DateInterval]) async {
        guard isAvailable else {
            lastError = "Apple Health ist auf diesem Gerät nicht verfügbar."
            return
        }
        do {
            try await store.requestAuthorization(toShare: [], read: readTypes)
            UserDefaults.standard.set(true, forKey: Self.connectedKey)
            await refresh(runs: runs)
        } catch {
            lastError = error.localizedDescription
        }
    }

    /// Reloads workouts, heart rate and fitness values. `runs` are the intervals of app-recorded runs
    /// so their heart rate is fetched as well.
    func refresh(runs: [DateInterval]) async {
        guard isAvailable, isConnected, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        let now = Date()
        let cal = Calendar.current
        let since = cal.date(byAdding: .day, value: -Self.workoutDays, to: now) ?? now
        do {
            // Runs the iPhone app wrote are already in the history from SwiftData – don't read them back.
            // Runs from the watch app carry the same bundle id, so tell them apart by the recording device.
            workouts = try await loadWorkouts(since: since).filter { !$0.isFromPhoneApp }
            let intervals = workouts.map(\.interval) + runs.filter { $0.end >= since }
            heartRates = try await loadHeartRates(in: intervals)
            vo2Max = try await loadValues(
                .vo2Max, unit: HKUnit(from: "ml/kg*min"),
                since: cal.date(byAdding: .day, value: -365, to: now) ?? now)
            restingHR = try await loadValues(
                .restingHeartRate, unit: Self.bpm,
                since: cal.date(byAdding: .day, value: -90, to: now) ?? now)
            hrv = try await loadValues(
                .heartRateVariabilitySDNN, unit: .secondUnit(with: .milli),
                since: cal.date(byAdding: .day, value: -90, to: now) ?? now)
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
    }

    private func loadWorkouts(since: Date) async throws -> [HealthWorkout] {
        let pred = HKQuery.predicateForSamples(withStart: since, end: nil)
        let query = HKSampleQueryDescriptor(
            predicates: [.workout(pred)],
            sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)])
        return try await query.result(for: store).map { workout in
            let hr = workout.statistics(for: HKQuantityType(.heartRate))
            let dist = workout.statistics(for: HKQuantityType(.distanceWalkingRunning))?.sumQuantity()?.doubleValue(
                for: .meter())
            return HealthWorkout(
                id: workout.uuid, type: workout.workoutActivityType, start: workout.startDate, end: workout.endDate,
                duration: workout.duration,
                distance: dist.flatMap { $0 > 0 ? $0 : nil },
                energy: workout.statistics(for: HKQuantityType(.activeEnergyBurned))?.sumQuantity()?.doubleValue(
                    for: .kilocalorie()),
                avgHR: hr?.averageQuantity()?.doubleValue(for: Self.bpm),
                maxHR: hr?.maximumQuantity()?.doubleValue(for: Self.bpm),
                source: workout.sourceRevision.source.name,
                bundleID: workout.sourceRevision.source.bundleIdentifier,
                isFromPhoneApp: workout.sourceRevision.source.bundleIdentifier == Bundle.main.bundleIdentifier
                    && !(workout.sourceRevision.productType ?? "").hasPrefix("Watch"))
        }
    }

    /// Heart rate only within session intervals – the whole day would be far too many samples.
    private func loadHeartRates(in intervals: [DateInterval]) async throws -> [HRPoint] {
        guard !intervals.isEmpty else { return [] }
        let inIntervals = NSCompoundPredicate(
            orPredicateWithSubpredicates: intervals.map {
                HKQuery.predicateForSamples(withStart: $0.start, end: $0.end)
            })
        let samples = HKSamplePredicate.quantitySample(type: HKQuantityType(.heartRate), predicate: inIntervals)
        let query = HKSampleQueryDescriptor(predicates: [samples], sortDescriptors: [SortDescriptor(\.startDate)])
        return try await query.result(for: store).map {
            HRPoint(date: $0.startDate, bpm: $0.quantity.doubleValue(for: Self.bpm))
        }
    }

    private func loadValues(_ id: HKQuantityTypeIdentifier, unit: HKUnit, since: Date) async throws -> [DatedValue] {
        let samples = HKSamplePredicate.quantitySample(
            type: HKQuantityType(id), predicate: HKQuery.predicateForSamples(withStart: since, end: nil))
        let query = HKSampleQueryDescriptor(predicates: [samples], sortDescriptors: [SortDescriptor(\.startDate)])
        return try await query.result(for: store).map {
            DatedValue(date: $0.startDate, value: $0.quantity.doubleValue(for: unit))
        }
    }

    // MARK: - Analysis

    func heartRates(in interval: DateInterval) -> [HRPoint] {
        // Binary search for the first sample at or after the start.
        var lo = 0
        var hi = heartRates.count
        while lo < hi {
            let mid = (lo + hi) / 2
            if heartRates[mid].date < interval.start { lo = mid + 1 } else { hi = mid }
        }
        var result: [HRPoint] = []
        var i = lo
        while i < heartRates.count, heartRates[i].date <= interval.end {
            result.append(heartRates[i])
            i += 1
        }
        return result
    }

    func summary(for interval: DateInterval, hrMax: Double) -> HRSummary {
        HRSummary(points: heartRates(in: interval), interval: interval, hrMax: hrMax)
    }

    /// Max heart rate: the user's own value, otherwise the highest workout heart rate measured,
    /// but at least the age-based estimate (Tanaka: 208 − 0.7 × 31 years ≈ 186).
    func hrMax(override: Int) -> Double {
        if override > 0 { return Double(override) }
        let observed = workouts.compactMap(\.maxHR).filter { $0 < 215 }.max() ?? 0
        return max(186, observed.rounded())
    }

    /// Watch workouts that do not overlap an app-recorded run (those would be duplicates).
    func workoutsExcludingOverlaps(with runs: [DateInterval]) -> [HealthWorkout] {
        workouts.filter { workout in
            !(workout.group == .run && runs.contains { $0.intersects(workout.interval) })
        }
    }

    /// Keys "yyyy-MM-dd-group" for every day with a watch workout – used to tick off plan sessions.
    var doneDayKeys: Set<String> {
        Set(
            workouts.filter { $0.duration >= 10 * 60 }
                .map { "\(TrainingPlan.dayKey($0.start))-\($0.group.rawValue)" })
    }
}

extension Run {
    /// Time span of the run including pauses (end = last GPS point).
    var interval: DateInterval {
        let end = route.last?.time ?? date.addingTimeInterval(duration)
        return DateInterval(start: date, end: max(date.addingTimeInterval(duration), end))
    }
}

/// Race time prediction from VO₂max using Daniels/Gilbert (VDOT). The watch's VO₂max is not a lab test,
/// so the result is only a rough guide.
enum VDOT {
    static func raceTime(vo2: Double, meters: Double) -> TimeInterval? {
        guard vo2 > 20 else { return nil }
        func ratio(_ minutes: Double) -> Double {
            let speed = meters / minutes  // m/min
            let cost = -4.60 + 0.182258 * speed + 0.000104 * speed * speed
            let pct = 0.8 + 0.1894393 * exp(-0.012778 * minutes) + 0.2989558 * exp(-0.1932605 * minutes)
            return cost / pct
        }
        var lo = 30.0
        var hi = 300.0  // minutes
        for _ in 0..<60 {
            let mid = (lo + hi) / 2
            if ratio(mid) > vo2 { lo = mid } else { hi = mid }
        }
        return (lo + hi) / 2 * 60
    }
}
