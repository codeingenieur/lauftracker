// Prints the complete plan and exercise selection – for checking changes to TrainingPlan.swift.
import Foundation

// No arguments: app defaults. Otherwise: weekday (0 = Mon … 6 = Sun, -1 = none) [biweekly: parity 0/1]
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
for (i, title) in ["Unterarmstütz", "Seitstütz", "Dead Bug"].enumerated() {
    library.append(Exercise(title, .core, true, i))
}
for (i, title) in ["Beckenheben", "Ausfallschritt", "Wadenheben"].enumerated() {
    library.append(Exercise(title, .stabi, true, 10 + i))
}
library.append(Exercise("Einbeiniges Beckenheben", .stabi, true, 100, 2, "Beckenheben"))
library.append(Exercise("Bulgarische Kniebeuge", .stabi, true, 101, 2, "Ausfallschritt"))
for (i, title) in ["Wade dehnen", "Beinrückseite dehnen", "Hüftbeuger dehnen"].enumerated() {
    library.append(Exercise(title, .dehnen, true, 20 + i))
}
for (i, title) in ["Waden ausrollen", "Gesäß ausrollen"].enumerated() {
    library.append(Exercise(title, .faszien, true, 110 + i))
}
library.append(Exercise("Eigene Insta-Übung", .core, false, 1000))

print(
    "\(sport.name):", sport.weekday.map { TrainingPlan.weekdayNames[$0] } ?? "none",
    sport.everyOtherWeek ? "(every other week, from week \(sport.parity + 1))" : "(every week)")
for week in TrainingPlan.weeks(sport: sport, racePace: "5:27") {
    print("\nWeek \(week.index + 1) · \(week.phase) – \(week.focus)")
    for session in week.sessions {
        let names = TrainingPlan.exercises(for: session, from: library).map(\.title).joined(separator: ", ")
        let picks = names.isEmpty ? "" : " → " + names
        print("  \(formatter.string(from: session.date))  \(session.title) [\(session.minutes)′]\(picks)")
    }
}
