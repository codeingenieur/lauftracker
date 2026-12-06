import Foundation
import HealthKit
import Observation

/// Grobe Einteilung der Watch-Trainings für Plan, Belastung und Farben.
enum WorkoutGroup: String, CaseIterable {
    case run, racket, strength, other
}

struct HRPoint {
    let date: Date
    let bpm: Double
}

/// Ein Training aus Apple Health (meist von der Apple Watch). Wird nicht gespeichert, sondern bei jedem
/// Öffnen aus Health gelesen – Health bleibt die Quelle.
struct HealthWorkout: Identifiable, Hashable {
    let id: UUID
    let type: HKWorkoutActivityType
    let start: Date
    let end: Date
    /// Sekunden in Bewegung (ohne Pausen)
    let duration: TimeInterval
    /// Meter, nur bei Lauf/Gehen
    let distance: Double?
    let energy: Double?
    let avgHR: Double?
    let maxHR: Double?
    let source: String

    static func == (a: Self, b: Self) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }

    var group: WorkoutGroup { Self.group(type) }
    var interval: DateInterval { DateInterval(start: start, end: max(start, end)) }

    var name: String {
        // Padel gibt es in Health nicht als eigene Art – Schlägersport heißt so wie in den Plan-Einstellungen.
        if group == .racket { return RacketSport.load(.standard).name }
        return Self.names[type] ?? "Training"
    }

    var icon: String {
        if group == .racket { return "figure.tennis" }
        return Self.icons[type] ?? "figure.mixed.cardio"
    }

    static func group(_ t: HKWorkoutActivityType) -> WorkoutGroup {
        switch t {
        case .running: return .run
        case .tennis, .pickleball, .squash, .racquetball, .badminton, .tableTennis: return .racket
        case .functionalStrengthTraining, .traditionalStrengthTraining, .coreTraining,
             .crossTraining, .highIntensityIntervalTraining: return .strength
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

/// Puls-Auswertung einer Einheit: Zeit in den 5 Zonen und Belastung (Edwards-TRIMP).
struct HRSummary {
    /// Minuten in Zone 1–5 (50–60 / 60–70 / 70–80 / 80–90 / 90–100 % Maximalpuls)
    var zoneMinutes = [Double](repeating: 0, count: 5)
    var avg: Double?
    var max: Double?
    /// Anteil der Dauer, für den Pulswerte vorliegen
    var coverage: Double = 0

    /// Edwards-TRIMP: Minuten × Zonennummer
    var load: Double { zoneMinutes.enumerated().reduce(0) { $0 + $1.element * Double($1.offset + 1) } }
    var isUsable: Bool { coverage >= 0.5 }

    static let zoneNames = ["Sehr locker", "Locker", "Mittel", "Hart", "Maximal"]

    init() {}

    init(points: [HRPoint], interval: DateInterval, hrMax: Double) {
        guard !points.isEmpty, interval.duration > 0 else { return }
        var covered = 0.0, weighted = 0.0
        for (i, p) in points.enumerated() {
            let next = i + 1 < points.count ? points[i + 1].date : interval.end
            // Lücken (Pause, Watch locker) höchstens 60 s anrechnen
            let dt = min(Swift.max(0, next.timeIntervalSince(p.date)), 60)
            covered += dt; weighted += p.bpm * dt
            let pct = p.bpm / hrMax
            if pct >= 0.5 {
                zoneMinutes[Swift.min(4, Int((pct - 0.5) * 10))] += dt / 60
            }
        }
        avg = covered > 0 ? weighted / covered : nil
        max = points.map(\.bpm).max()
        coverage = Swift.min(1, covered / interval.duration)
    }
}

/// Einheit für die Wochenbelastung – Watch-Training oder in der App aufgezeichneter Lauf.
struct LoadEntry {
    let date: Date
    let group: WorkoutGroup
    let load: Double
    /// true = kein Puls vorhanden, Belastung aus der Dauer geschätzt
    let estimated: Bool

    /// Ohne Puls: Minuten × typische Zone (lockerer Lauf ≈ Zone 2, Padel ≈ Zone 3).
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
    /// Wie weit zurück Trainings und Puls gelesen werden
    static let workoutDays = 84

    var workouts: [HealthWorkout] = []
    var vo2Max: [DatedValue] = []
    var restingHR: [DatedValue] = []
    var hrv: [DatedValue] = []
    var lastError: String?
    var isLoading = false

    @ObservationIgnored private let store = HKHealthStore()
    @ObservationIgnored private var heartRates: [HRPoint] = []
    /// Erhöht sich bei jedem Laden, damit Ansichten Puls-Auswertungen neu berechnen
    var revision = 0

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }
    var isConnected: Bool { UserDefaults.standard.bool(forKey: Self.connectedKey) }

    private static let bpm = HKUnit.count().unitDivided(by: .minute())

    private var readTypes: Set<HKObjectType> {
        [HKObjectType.workoutType(),
         HKQuantityType(.heartRate), HKQuantityType(.restingHeartRate),
         HKQuantityType(.heartRateVariabilitySDNN), HKQuantityType(.vo2Max),
         HKQuantityType(.activeEnergyBurned), HKQuantityType(.distanceWalkingRunning)]
    }

    /// Fragt einmalig nach Lesezugriff. iOS verrät aus Datenschutzgründen nicht, ob Lesen erlaubt wurde –
    /// ohne Erlaubnis kommen einfach keine Daten.
    func connect(runs: [DateInterval]) async {
        guard isAvailable else { lastError = "Apple Health ist auf diesem Gerät nicht verfügbar."; return }
        do {
            try await store.requestAuthorization(toShare: [], read: readTypes)
            UserDefaults.standard.set(true, forKey: Self.connectedKey)
            await refresh(runs: runs)
        } catch {
            lastError = error.localizedDescription
        }
    }

    /// Liest Trainings, Puls und Fitnesswerte neu. `runs` = Zeiträume der App-Läufe, damit deren Puls mitkommt.
    func refresh(runs: [DateInterval]) async {
        guard isAvailable, isConnected, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        let now = Date()
        let cal = Calendar.current
        let since = cal.date(byAdding: .day, value: -Self.workoutDays, to: now) ?? now
        do {
            workouts = try await loadWorkouts(since: since)
            let intervals = workouts.map(\.interval) + runs.filter { $0.end >= since }
            heartRates = try await loadHeartRates(in: intervals)
            vo2Max = try await loadValues(.vo2Max, unit: HKUnit(from: "ml/kg*min"),
                                          since: cal.date(byAdding: .day, value: -365, to: now) ?? now)
            restingHR = try await loadValues(.restingHeartRate, unit: Self.bpm,
                                             since: cal.date(byAdding: .day, value: -90, to: now) ?? now)
            hrv = try await loadValues(.heartRateVariabilitySDNN, unit: .secondUnit(with: .milli),
                                       since: cal.date(byAdding: .day, value: -90, to: now) ?? now)
            lastError = nil
            revision += 1
        } catch {
            lastError = error.localizedDescription
        }
    }

    private func loadWorkouts(since: Date) async throws -> [HealthWorkout] {
        let pred = HKQuery.predicateForSamples(withStart: since, end: nil)
        let query = HKSampleQueryDescriptor(predicates: [.workout(pred)],
                                            sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)])
        return try await query.result(for: store).map { w in
            let hr = w.statistics(for: HKQuantityType(.heartRate))
            let dist = w.statistics(for: HKQuantityType(.distanceWalkingRunning))?.sumQuantity()?.doubleValue(for: .meter())
            return HealthWorkout(
                id: w.uuid, type: w.workoutActivityType, start: w.startDate, end: w.endDate,
                duration: w.duration,
                distance: dist.flatMap { $0 > 0 ? $0 : nil },
                energy: w.statistics(for: HKQuantityType(.activeEnergyBurned))?.sumQuantity()?.doubleValue(for: .kilocalorie()),
                avgHR: hr?.averageQuantity()?.doubleValue(for: Self.bpm),
                maxHR: hr?.maximumQuantity()?.doubleValue(for: Self.bpm),
                source: w.sourceRevision.source.name)
        }
    }

    /// Puls nur in den Zeiträumen der Einheiten – nicht den ganzen Tag, das wären unnötig viele Werte.
    private func loadHeartRates(in intervals: [DateInterval]) async throws -> [HRPoint] {
        guard !intervals.isEmpty else { return [] }
        let preds = intervals.map { HKQuery.predicateForSamples(withStart: $0.start, end: $0.end) }
        let query = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(.heartRate),
                                         predicate: NSCompoundPredicate(orPredicateWithSubpredicates: preds))],
            sortDescriptors: [SortDescriptor(\.startDate)])
        return try await query.result(for: store).map {
            HRPoint(date: $0.startDate, bpm: $0.quantity.doubleValue(for: Self.bpm))
        }
    }

    private func loadValues(_ id: HKQuantityTypeIdentifier, unit: HKUnit, since: Date) async throws -> [DatedValue] {
        let query = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(id),
                                         predicate: HKQuery.predicateForSamples(withStart: since, end: nil))],
            sortDescriptors: [SortDescriptor(\.startDate)])
        return try await query.result(for: store).map {
            DatedValue(date: $0.startDate, value: $0.quantity.doubleValue(for: unit))
        }
    }

    // MARK: - Auswertungen

    func heartRates(in interval: DateInterval) -> [HRPoint] {
        // binäre Suche nach dem ersten Wert ab Start
        var lo = 0, hi = heartRates.count
        while lo < hi {
            let mid = (lo + hi) / 2
            if heartRates[mid].date < interval.start { lo = mid + 1 } else { hi = mid }
        }
        var result: [HRPoint] = []
        var i = lo
        while i < heartRates.count, heartRates[i].date <= interval.end {
            result.append(heartRates[i]); i += 1
        }
        return result
    }

    func summary(for interval: DateInterval, hrMax: Double) -> HRSummary {
        HRSummary(points: heartRates(in: interval), interval: interval, hrMax: hrMax)
    }

    /// Maximalpuls: eigener Wert, sonst der höchste gemessene Trainingspuls, mindestens die Alters-Schätzung
    /// (Tanaka: 208 − 0,7 × 31 Jahre ≈ 186).
    func hrMax(override: Int) -> Double {
        if override > 0 { return Double(override) }
        let observed = workouts.compactMap(\.maxHR).filter { $0 < 215 }.max() ?? 0
        return max(186, observed.rounded())
    }

    /// Watch-Trainings, die sich nicht mit einem App-Lauf überschneiden (sonst doppelt).
    func workoutsExcludingOverlaps(with runs: [DateInterval]) -> [HealthWorkout] {
        workouts.filter { w in
            !(w.group == .run && runs.contains { $0.intersects(w.interval) })
        }
    }

    /// Schlüssel „yyyy-MM-dd-gruppe“ für alle Tage mit Watch-Training – fürs automatische Abhaken im Plan.
    var doneDayKeys: Set<String> {
        Set(workouts.filter { $0.duration >= 10 * 60 }
            .map { "\(TrainingPlan.dayKey($0.start))-\($0.group.rawValue)" })
    }
}

extension Run {
    /// Zeitraum des Laufs inkl. Pausen (Ende = letzter GPS-Punkt).
    var interval: DateInterval {
        let end = route.last?.time ?? date.addingTimeInterval(duration)
        return DateInterval(start: date, end: max(date.addingTimeInterval(duration), end))
    }
}

/// Halbmarathon-Prognose aus VO₂max nach Daniels/Gilbert (VDOT). Die Watch-VO₂max ist kein Labortest –
/// das Ergebnis ist ein grober Richtwert.
enum VDOT {
    static func raceTime(vo2: Double, meters: Double) -> TimeInterval? {
        guard vo2 > 20 else { return nil }
        func ratio(_ minutes: Double) -> Double {
            let v = meters / minutes
            let cost = -4.60 + 0.182258 * v + 0.000104 * v * v
            let pct = 0.8 + 0.1894393 * exp(-0.012778 * minutes) + 0.2989558 * exp(-0.1932605 * minutes)
            return cost / pct
        }
        var lo = 30.0, hi = 300.0   // Minuten
        for _ in 0..<60 {
            let mid = (lo + hi) / 2
            if ratio(mid) > vo2 { lo = mid } else { hi = mid }
        }
        return (lo + hi) / 2 * 60
    }
}
