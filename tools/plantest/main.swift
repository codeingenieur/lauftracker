// Druckt den kompletten Plan und die Übungsauswahl – zum Prüfen von Änderungen an TrainingPlan.swift.
import Foundation

let tennis: Int? = CommandLine.arguments.count > 1 ? Int(CommandLine.arguments[1]) : 2
let formatter = DateFormatter()
formatter.dateFormat = "EE dd.MM."
formatter.locale = Locale(identifier: "de_DE")

var library: [Exercise] = []
for (i, c) in ["Unterarmstütz", "Seitstütz", "Dead Bug"].enumerated() { library.append(Exercise(c, .core, true, i)) }
for (i, c) in ["Beckenheben", "Ausfallschritt", "Wadenheben"].enumerated() { library.append(Exercise(c, .stabi, true, 10 + i)) }
library.append(Exercise("Einbeiniges Beckenheben", .stabi, true, 100, 2, "Beckenheben"))
library.append(Exercise("Bulgarische Kniebeuge", .stabi, true, 101, 2, "Ausfallschritt"))
for (i, c) in ["Wade dehnen", "Beinrückseite dehnen", "Hüftbeuger dehnen"].enumerated() { library.append(Exercise(c, .dehnen, true, 20 + i)) }
for (i, c) in ["Waden ausrollen", "Gesäß ausrollen"].enumerated() { library.append(Exercise(c, .faszien, true, 110 + i)) }
library.append(Exercise("Eigene Insta-Übung", .core, false, 1000))

print("Tennistag:", tennis.map { TrainingPlan.weekdayNames[$0] } ?? "keiner")
for week in TrainingPlan.weeks(tennisDay: tennis, racePace: "5:27") {
    print("\nWoche \(week.index + 1) · \(week.phase) – \(week.focus)")
    for s in week.sessions {
        let names = TrainingPlan.exercises(for: s, from: library).map(\.title).joined(separator: ", ")
        print("  \(formatter.string(from: s.date))  \(s.title) [\(s.minutes)′]\(names.isEmpty ? "" : " → " + names)")
    }
}
