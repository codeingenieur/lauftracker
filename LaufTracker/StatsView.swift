import Charts
import SwiftData
import SwiftUI

struct StatsView: View {
    @Query(sort: \Run.date) private var runs: [Run]
    @AppStorage("targetSeconds") private var targetSeconds = 6900.0  // 1:55:00

    private static let halfMarathon = 21097.5
    private static let raceDate = Calendar.current.date(
        from: DateComponents(year: 2027, month: 4, day: 4, hour: 10))!

    private struct Week {
        let start: Date
        let km: Double
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Landshut läuft · 4. April 2027") {
                    LabeledContent("Noch", value: "\(daysLeft) Tage")
                    Stepper(value: $targetSeconds, in: 5400...9000, step: 60) {
                        LabeledContent("Zielzeit", value: Fmt.duration(targetSeconds))
                    }
                    LabeledContent("Ziel-Pace", value: "\(Fmt.pace(targetSeconds / 21.0975)) /km")
                }

                HealthSections(runs: runs)

                Section("Wochenkilometer") {
                    Chart(weeks, id: \.start) { w in
                        BarMark(
                            x: .value("Woche", w.start, unit: .weekOfYear),
                            y: .value("km", w.km)
                        )
                        .foregroundStyle(.orange)
                    }
                    .frame(height: 180)
                    .padding(.vertical, 8)
                }

                Section {
                    LabeledContent("Läufe", value: "\(runs.count)")
                    LabeledContent("Kilometer", value: Fmt.km(totalDistance))
                    LabeledContent("Längster Lauf", value: "\(Fmt.km(longest)) km")
                    if let best = bestPace {
                        LabeledContent("Schnellste Ø-Pace ab 5 km", value: "\(Fmt.pace(best)) /km")
                    }
                    if let pred = prediction {
                        LabeledContent("Hochrechnung Halbmarathon", value: Fmt.duration(pred))
                    }
                } header: {
                    Text("Gesamt")
                } footer: {
                    Text(
                        "Hochrechnung nach der Riegel-Formel aus deinem besten Lauf ab 5 km – nur ein grober Richtwert."
                    )
                }
            }
            .navigationTitle("Statistik")
        }
    }

    // MARK: Calculations

    private var daysLeft: Int {
        let cal = Calendar.current
        let days =
            cal.dateComponents(
                [.day],
                from: cal.startOfDay(for: Date()),
                to: cal.startOfDay(for: Self.raceDate)
            ).day ?? 0
        return max(0, days)
    }

    private var weeks: [Week] {
        var cal = Calendar(identifier: .iso8601)
        cal.timeZone = .current
        guard let thisWeek = cal.dateInterval(of: .weekOfYear, for: Date())?.start else { return [] }
        return (0..<10).reversed().compactMap { i in
            guard let start = cal.date(byAdding: .weekOfYear, value: -i, to: thisWeek),
                let end = cal.date(byAdding: .weekOfYear, value: 1, to: start)
            else { return nil }
            let meters =
                runs
                .filter { $0.date >= start && $0.date < end }
                .reduce(0) { $0 + $1.distance }
            return Week(start: start, km: meters / 1000)
        }
    }

    private var totalDistance: Double { runs.reduce(0) { $0 + $1.distance } }

    private var longest: Double { runs.map(\.distance).max() ?? 0 }

    private var bestPace: Double? {
        runs.filter { $0.distance >= 5000 }.map(\.pace).min()
    }

    /// Riegel: T2 = T1 · (D2 / D1)^1.06
    private var prediction: Double? {
        runs.filter { $0.distance >= 5000 }
            .map { $0.duration * pow(Self.halfMarathon / $0.distance, 1.06) }
            .min()
    }
}
