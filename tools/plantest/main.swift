// Druckt den kompletten Plan und die Übungsauswahl – zum Prüfen von Änderungen an TrainingPlan.swift.
import Foundation

// Ohne Argumente: Standard der App. Sonst: Tag (0 = Mo … 6 = So, -1 = keiner) [14-täglich: Parität 0/1]
let args = CommandLine.arguments
var sport = RacketSport.standard
if args.count > 1 {
    let day = Int(args[1]) ?? -1
    sport.weekday = (0...6).contains(day) ? day : nil
    sport.everyOtherWeek = args.count > 2
    sport.parity = args.count > 2 ? (Int(args[2]) ?? 0) : 0
}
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

print("\(sport.name):", sport.weekday.map { TrainingPlan.weekdayNames[$0] } ?? "keiner",
      sport.everyOtherWeek ? "(alle 2 Wochen, ab Woche \(sport.parity + 1))" : "(jede Woche)")
for week in TrainingPlan.weeks(sport: sport, racePace: "5:27") {
    print("\nWoche \(week.index + 1) · \(week.phase) – \(week.focus)")
    for s in week.sessions {
        let names = TrainingPlan.exercises(for: s, from: library).map(\.title).joined(separator: ", ")
        print("  \(formatter.string(from: s.date))  \(s.title) [\(s.minutes)′]\(names.isEmpty ? "" : " → " + names)")
    }
}
