import Charts
import SwiftUI

extension WorkoutGroup {
    var title: String {
        switch self {
        case .run: return "Laufen"
        case .racket: return RacketSport.load().name
        case .strength: return "Kraft"
        case .other: return "Sonstiges"
        }
    }

    var color: Color {
        switch self {
        case .run: return .orange
        case .racket: return .blue
        case .strength: return .green
        case .other: return .gray
        }
    }
}

private let zoneColors: [Color] = [.gray, .blue, .green, .orange, .red]

// MARK: - History

struct WorkoutRow: View {
    let workout: HealthWorkout

    var body: some View {
        HStack {
            Image(systemName: workout.icon)
                .font(.title3)
                .foregroundStyle(workout.group.color)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(workout.name).font(.headline)
                Text(workout.start.formatted(.dateTime.weekday(.wide).day().month().hour().minute()))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(Fmt.duration(workout.duration)).monospacedDigit()
                if let hr = workout.avgHR {
                    Label("\(Int(hr.rounded()))", systemImage: "heart.fill")
                        .font(.caption).foregroundStyle(.secondary)
                        .labelStyle(.titleAndIcon)
                }
            }
        }
    }
}

struct WorkoutDetailView: View {
    let workout: HealthWorkout
    @Environment(HealthStore.self) private var health
    @AppStorage("maxHeartRate") private var maxHROverride = 0

    var body: some View {
        let hrMax = health.hrMax(override: maxHROverride)
        let points = health.heartRates(in: workout.interval)
        let summary = HRSummary(points: points, interval: workout.interval, hrMax: hrMax)
        List {
            Section("Übersicht") {
                LabeledContent("Dauer", value: Fmt.duration(workout.duration))
                if let distance = workout.distance {
                    LabeledContent("Distanz", value: "\(Fmt.km(distance)) km")
                    if workout.group == .run, distance > 500 {
                        LabeledContent("Ø Pace", value: "\(Fmt.pace(workout.duration / (distance / 1000))) /km")
                    }
                }
                if let energy = workout.energy {
                    LabeledContent("Aktivkalorien", value: "\(Int(energy.rounded())) kcal")
                }
                if let avg = workout.avgHR { LabeledContent("Ø Puls", value: "\(Int(avg.rounded())) /min") }
                if let max = workout.maxHR { LabeledContent("Max. Puls", value: "\(Int(max.rounded())) /min") }
                LabeledContent("Quelle", value: workout.source)
            }
            if points.count > 5 {
                Section("Puls") {
                    HeartRateChart(points: points, hrMax: hrMax)
                }
            }
            HRZonesSection(summary: summary, hrMax: hrMax)
        }
        .navigationTitle(workout.name)
        .navigationBarTitleDisplayMode(.inline)
        .deleteButton(for: workout)
    }
}

struct HeartRateChart: View {
    let points: [HRPoint]
    let hrMax: Double

    var body: some View {
        Chart {
            ForEach(points.indices, id: \.self) { i in
                LineMark(x: .value("Zeit", points[i].date), y: .value("Puls", points[i].bpm))
                    .foregroundStyle(.red)
                    .interpolationMethod(.monotone)
            }
            RuleMark(y: .value("80 %", hrMax * 0.8))
                .foregroundStyle(.orange.opacity(0.5))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                AxisGridLine()
                AxisValueLabel(format: .dateTime.hour().minute())
            }
        }
        .frame(height: 180)
        .padding(.vertical, 8)
    }
}

/// Time in heart-rate zones and training load of one session.
struct HRZonesSection: View {
    let summary: HRSummary
    let hrMax: Double

    var body: some View {
        if summary.coverage > 0.1 {
            let longest = max(1, summary.zoneMinutes.max() ?? 1)
            Section {
                ForEach((0..<5).reversed(), id: \.self) { z in
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Zone \(z + 1)").font(.subheadline)
                            Text("\(Int(hrMax * (0.5 + Double(z) * 0.1)))+ · \(HRSummary.zoneNames[z])")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                        .frame(width: 110, alignment: .leading)
                        Capsule().fill(zoneColors[z])
                            .frame(width: max(4, 120 * summary.zoneMinutes[z] / longest), height: 10)
                        Spacer()
                        Text("\(Int(summary.zoneMinutes[z].rounded())) min").monospacedDigit()
                    }
                }
                LabeledContent("Belastung", value: "\(Int(summary.load.rounded())) Punkte")
            } header: {
                Text("Pulszonen")
            } footer: {
                Text(
                    summary.isUsable
                        ? "Belastung = Minuten × Zone (TRIMP). Zonen bezogen auf deinen Maximalpuls von \(Int(hrMax)) – einstellbar in der Statistik."
                        : "Nur für einen Teil der Zeit liegen Pulswerte vor – trag die Watch beim Training und starte dort ein Training."
                )
            }
        }
    }
}

// MARK: - Statistics

struct HealthSections: View {
    let runs: [Run]
    @Environment(HealthStore.self) private var health
    @AppStorage(HealthStore.connectedKey) private var connected = false
    @AppStorage("maxHeartRate") private var maxHROverride = 0

    private struct WeekLoad: Identifiable {
        let start: Date
        let group: WorkoutGroup
        let load: Double
        var id: String { "\(start.timeIntervalSince1970)-\(group.rawValue)" }
    }

    var body: some View {
        if !connected {
            Section {
                Button {
                    Task { await health.connect(runs: runs.map(\.interval)) }
                } label: {
                    Label("Mit Apple Health verbinden", systemImage: "heart.text.square")
                }
                .disabled(!health.isAvailable)
            } header: {
                Text("Apple Watch")
            } footer: {
                Text(
                    "Liest deine Watch-Trainings (z. B. Padel), Puls, Ruhepuls und Cardiofitness. Daraus entstehen Wochenbelastung und Fitness-Verlauf. Es wird nichts in Health geschrieben."
                )
            }
        } else {
            fitnessSection
            loadSection
        }
    }

    // MARK: Fitness

    @ViewBuilder private var fitnessSection: some View {
        Section {
            if let vo2 = health.vo2Max.last {
                LabeledContent("Cardiofitness (VO₂max)") {
                    HStack(spacing: 6) {
                        Text(vo2.value.formatted(.number.precision(.fractionLength(1))))
                        if let delta = change(health.vo2Max, days: 42) {
                            trend(delta, higherIsBetter: true, digits: 1)
                        }
                    }
                }
                if let raceTime = VDOT.raceTime(vo2: vo2.value, meters: 21097.5) {
                    LabeledContent("Halbmarathon laut VO₂max", value: Fmt.duration(raceTime))
                }
                if health.vo2Max.count >= 2 {
                    Chart(health.vo2Max) { sample in
                        LineMark(x: .value("Datum", sample.date), y: .value("VO₂max", sample.value))
                            .foregroundStyle(.orange)
                        PointMark(x: .value("Datum", sample.date), y: .value("VO₂max", sample.value))
                            .foregroundStyle(.orange).symbolSize(20)
                    }
                    .chartYScale(domain: .automatic(includesZero: false))
                    .frame(height: 140)
                    .padding(.vertical, 6)
                }
            } else {
                LabeledContent("Cardiofitness (VO₂max)", value: "noch keine Werte")
            }
            if let resting = average(health.restingHR, lastDays: 7) {
                LabeledContent("Ruhepuls (7 Tage)") {
                    HStack(spacing: 6) {
                        Text("\(Int(resting.rounded())) /min")
                        if let before = average(health.restingHR, lastDays: 7, endingDaysAgo: 28) {
                            trend(resting - before, higherIsBetter: false, digits: 0)
                        }
                    }
                }
            }
            if let hrv = average(health.hrv, lastDays: 7) {
                LabeledContent("Herzfrequenzvariabilität (7 Tage)") {
                    HStack(spacing: 6) {
                        Text("\(Int(hrv.rounded())) ms")
                        if let before = average(health.hrv, lastDays: 7, endingDaysAgo: 28) {
                            trend(hrv - before, higherIsBetter: true, digits: 0)
                        }
                    }
                }
            }
            if let err = health.lastError {
                Text(err).font(.caption).foregroundStyle(.red)
            }
        } header: {
            HStack {
                Text("Fitness · Apple Watch")
                if health.isLoading { ProgressView().controlSize(.mini) }
            }
        } footer: {
            Text(
                "VO₂max misst die Watch vor allem bei Läufen und Spaziergängen draußen mit Watch-Training – Padel zählt dafür nicht. Die Halbmarathon-Zeit daraus ist ein grober Richtwert; der 5-km-Test am 31.1. sagt mehr. Sinkender Ruhepuls und steigende HRV über Wochen zeigen, dass du fitter wirst. Pfeile: Vergleich mit vor 4–6 Wochen."
            )
        }
    }

    // MARK: Training load

    @ViewBuilder private var loadSection: some View {
        let hrMax = health.hrMax(override: maxHROverride)
        let entries = loadEntries(hrMax: hrMax)
        let weeks = weekLoads(entries)
        Section {
            Chart(weeks) { week in
                BarMark(x: .value("Woche", week.start, unit: .weekOfYear), y: .value("Belastung", week.load))
                    .foregroundStyle(by: .value("Art", week.group.title))
            }
            .chartForegroundStyleScale(
                domain: WorkoutGroup.allCases.map(\.title),
                range: WorkoutGroup.allCases.map(\.color)
            )
            .frame(height: 180)
            .padding(.vertical, 8)

            if let ramp = rampAssessment(entries) {
                LabeledContent("Letzte 7 Tage vs. 4-Wochen-Schnitt") {
                    Text(ramp.ratio.formatted(.percent.precision(.fractionLength(0)))).foregroundStyle(ramp.color)
                }
                Text(ramp.advice).font(.subheadline).foregroundStyle(ramp.color)
            }

            Stepper(value: Binding(get: { Int(hrMax) }, set: { maxHROverride = $0 }), in: 160...215) {
                LabeledContent("Maximalpuls", value: "\(Int(hrMax)) /min")
            }
            if maxHROverride > 0 {
                Button("Maximalpuls automatisch schätzen") { maxHROverride = 0 }
            }
        } header: {
            Text("Wochenbelastung")
        } footer: {
            Text(
                "Belastung = Minuten × Pulszone, aus Watch-Puls (Training mit der Watch aufzeichnen). Läufe ohne Puls werden aus der Dauer geschätzt. Der Maximalpuls bestimmt die Zonen – automatisch aus deinem höchsten Trainingspuls, mindestens 186 (Schätzung fürs Alter)."
            )
        }
    }

    private func loadEntries(hrMax: Double) -> [LoadEntry] {
        let runIntervals = runs.map(\.interval)
        var entries: [LoadEntry] = runs.map { run in
            let summary = health.summary(for: run.interval, hrMax: hrMax)
            return summary.isUsable
                ? LoadEntry(date: run.date, group: .run, load: summary.load, estimated: false)
                : LoadEntry(
                    date: run.date, group: .run,
                    load: LoadEntry.estimate(minutes: run.duration / 60, group: .run), estimated: true)
        }
        for workout in health.workoutsExcludingOverlaps(with: runIntervals) {
            let summary = health.summary(for: workout.interval, hrMax: hrMax)
            entries.append(
                summary.isUsable
                    ? LoadEntry(date: workout.start, group: workout.group, load: summary.load, estimated: false)
                    : LoadEntry(
                        date: workout.start, group: workout.group,
                        load: LoadEntry.estimate(minutes: workout.duration / 60, group: workout.group),
                        estimated: true))
        }
        return entries
    }

    private func weekLoads(_ entries: [LoadEntry]) -> [WeekLoad] {
        let cal = TrainingPlan.calendar
        guard let thisWeek = cal.dateInterval(of: .weekOfYear, for: Date())?.start else { return [] }
        var result: [WeekLoad] = []
        for i in (0..<10).reversed() {
            guard let start = cal.date(byAdding: .weekOfYear, value: -i, to: thisWeek),
                let end = cal.date(byAdding: .weekOfYear, value: 1, to: start)
            else { continue }
            for group in WorkoutGroup.allCases {
                let sum = entries.filter { $0.group == group && $0.date >= start && $0.date < end }.reduce(0) {
                    $0 + $1.load
                }
                result.append(WeekLoad(start: start, group: group, load: sum))
            }
        }
        return result
    }

    /// How fast the training load is rising, with advice for the user.
    private struct RampAssessment {
        let ratio: Double
        let advice: String
        let color: Color
    }

    /// Acute (7 days) to chronic (28 days / 4) load ratio. Above ~1.5 the injury risk rises,
    /// especially for tendons, which adapt more slowly than aerobic fitness.
    private func rampAssessment(_ entries: [LoadEntry]) -> RampAssessment? {
        let now = Date()
        func sum(_ days: Double) -> Double {
            entries.filter { now.timeIntervalSince($0.date) < days * 86400 }.reduce(0) { $0 + $1.load }
        }
        let chronic = sum(28) / 4
        // Only meaningful with about three weeks of data.
        guard chronic > 40, let first = entries.map(\.date).min(), now.timeIntervalSince(first) > 18 * 86400 else {
            return nil
        }
        let ratio = sum(7) / chronic
        switch ratio {
        case ..<0.8:
            return RampAssessment(
                ratio: ratio,
                advice: "Weniger als zuletzt – passt für eine Entlastungswoche, sonst ruhig wieder einsteigen.",
                color: .blue)
        case ..<1.3:
            return RampAssessment(ratio: ratio, advice: "Im grünen Bereich – gleichmäßig gesteigert.", color: .green)
        case ..<1.5:
            return RampAssessment(
                ratio: ratio, advice: "Belastung steigt spürbar – lockere Läufe wirklich locker halten.", color: .orange
            )
        default:
            return RampAssessment(
                ratio: ratio,
                advice:
                    "Deutlich mehr als in den Wochen davor. Sehnen brauchen länger als die Ausdauer – bei Ziehen in Schienbein, Achillessehne oder Knie ein paar Tage Pause.",
                color: .red)
        }
    }

    // MARK: Helpers

    private func average(_ values: [DatedValue], lastDays: Int, endingDaysAgo: Int = 0) -> Double? {
        let now = Date()
        let end = now.addingTimeInterval(-Double(endingDaysAgo) * 86400)
        let start = end.addingTimeInterval(-Double(lastDays) * 86400)
        let window = values.filter { $0.date > start && $0.date <= end }.map(\.value)
        return window.isEmpty ? nil : window.reduce(0, +) / Double(window.count)
    }

    /// Change of the latest value compared with the last value at least `days` days earlier.
    private func change(_ values: [DatedValue], days: Int) -> Double? {
        guard let last = values.last else { return nil }
        let cutoff = last.date.addingTimeInterval(-Double(days) * 86400)
        guard let before = values.last(where: { $0.date <= cutoff }) else { return nil }
        return last.value - before.value
    }

    private func trend(_ delta: Double, higherIsBetter: Bool, digits: Int) -> some View {
        let threshold = digits == 0 ? 1.0 : 0.3
        let rising = delta > 0
        let good = rising == higherIsBetter
        let flat = abs(delta) < threshold
        let text = (rising ? "+" : "−") + abs(delta).formatted(.number.precision(.fractionLength(digits)))
        return Label(text, systemImage: flat ? "arrow.right" : (rising ? "arrow.up.right" : "arrow.down.right"))
            .labelStyle(.titleAndIcon)
            .font(.caption)
            .foregroundStyle(flat ? Color.secondary : (good ? Color.green : Color.orange))
    }
}

/// Heart rate of a run recorded in the app (if the watch was worn).
struct RunHeartRateSections: View {
    let run: Run
    @Environment(HealthStore.self) private var health
    @AppStorage("maxHeartRate") private var maxHROverride = 0

    var body: some View {
        let hrMax = health.hrMax(override: maxHROverride)
        let points = health.heartRates(in: run.interval)
        if points.count > 5 {
            let summary = HRSummary(points: points, interval: run.interval, hrMax: hrMax)
            Section("Puls (Apple Watch)") {
                if let avg = summary.avg { LabeledContent("Ø Puls", value: "\(Int(avg.rounded())) /min") }
                if let max = summary.max { LabeledContent("Max. Puls", value: "\(Int(max.rounded())) /min") }
                HeartRateChart(points: points, hrMax: hrMax)
            }
            HRZonesSection(summary: summary, hrMax: hrMax)
        }
    }
}
