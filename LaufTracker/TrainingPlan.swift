import Foundation

/// Kind of training session in the plan.
enum SessionKind: String, Codable, Hashable {
    case easyRun, quality, longRun, test, race, core, stretch, recovery, mobility, tennis

    var isRun: Bool {
        switch self {
        case .easyRun, .quality, .longRun, .test, .race: return true
        default: return false
        }
    }

    var icon: String {
        switch self {
        case .easyRun, .longRun: return "figure.run"
        case .quality: return "stopwatch"
        case .test: return "flag.checkered"
        case .race: return "medal"
        case .core: return "figure.core.training"
        case .stretch: return "figure.cooldown"
        case .recovery: return "capsule"
        case .mobility: return "figure.flexibility"
        case .tennis: return "figure.tennis"
        }
    }
}

/// A concrete session on a given day.
struct PlanSession: Identifiable, Hashable {
    let date: Date
    let kind: SessionKind
    let title: String
    let detail: String
    let minutes: Int
    let week: Int

    var id: String { "\(TrainingPlan.dayKey(date))-\(kind.rawValue)" }
}

/// One day of the plan as the user thinks of it: the main task (run, racket sport, strength, mobility) plus
/// small add-ons such as stretching after a run. A day without a main task is a rest day.
/// Only a view on `PlanWeek.sessions` – the sessions and their ids (and so the stored ticks) stay the same.
struct PlanDay: Identifiable {
    let date: Date
    let main: PlanSession?
    let extras: [PlanSession]

    var id: String { TrainingPlan.dayKey(date) }
}

extension SessionKind {
    /// Stretching and rolling only ever follow a run on the same day; they are not a day's main task.
    var isAddOn: Bool { self == .stretch || self == .recovery }
}

/// A training week with phase and focus.
struct PlanWeek: Identifiable {
    let index: Int
    let start: Date
    let phase: String
    let focus: String
    let sessions: [PlanSession]

    var id: Int { index }
    var end: Date { Calendar.current.date(byAdding: .day, value: 6, to: start) ?? start }

    /// All seven days, rest days included.
    var days: [PlanDay] {
        (0..<7).compactMap { offset in
            guard let date = Calendar.current.date(byAdding: .day, value: offset, to: start) else { return nil }
            let key = TrainingPlan.dayKey(date)
            let onDay = sessions.filter { TrainingPlan.dayKey($0.date) == key }
            let main = onDay.first { !$0.kind.isAddOn } ?? onDay.first
            return PlanDay(date: date, main: main, extras: onDay.filter { $0.id != main?.id })
        }
    }
}

/// Racket sport (tennis, padel …) weekly or every other week; the plan is arranged around it.
/// Stored under the old keys (`tennisWeekday` …) so existing settings stay valid.
struct RacketSport: Hashable {
    /// 0 = Monday … 6 = Sunday, `nil` = no fixed day.
    var weekday: Int?
    var everyOtherWeek = false
    /// Biweekly: played in plan weeks where `index % 2 == parity`.
    var parity = 0
    var name = "Tennis"

    static let names = ["Tennis", "Padel"]
    /// As of 2026-12-06: padel every other Monday, first session on Dec 7 (plan week 1).
    static let standard = RacketSport(weekday: 0, everyOtherWeek: true, parity: 0, name: "Padel")

    enum Key {
        static let weekday = "tennisWeekday"
        static let everyOtherWeek = "tennisEveryOtherWeek"
        static let parity = "tennisWeekParity"
        static let name = "racketSportName"
    }

    func plays(inWeek week: Int) -> Bool {
        guard let day = weekday, (0...6).contains(day) else { return false }
        return !everyOtherWeek || week % 2 == parity
    }

    static func load(_ defaults: UserDefaults = .standard) -> RacketSport {
        let fallback = standard
        let day = defaults.object(forKey: Key.weekday) as? Int ?? (fallback.weekday ?? -1)
        return RacketSport(
            weekday: day >= 0 ? day : nil,
            everyOtherWeek: defaults.object(forKey: Key.everyOtherWeek) as? Bool ?? fallback.everyOtherWeek,
            parity: defaults.object(forKey: Key.parity) as? Int ?? fallback.parity,
            name: defaults.string(forKey: Key.name) ?? fallback.name)
    }
}

/// Training plan for "Landshut läuft" (half marathon, April 4, 2027), starting Monday, December 7, 2026.
/// 17 weeks: run-walk intro, base, build, taper.
/// Weekly frame: Mon core & stability · Tue run · Wed off · Thu run · Fri core & stability ·
/// Sat mobility · Sun long run.
/// Tennis/padel goes on its day; the displaced session moves to Wednesday.
enum TrainingPlan {

    // MARK: Calendar

    static let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        cal.timeZone = .current
        return cal
    }()

    static let start: Date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 7)) ?? Date()
    static let raceDay: Date = calendar.date(from: DateComponents(year: 2027, month: 4, day: 4)) ?? Date()
    static let weekdayNames = ["Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag", "Sonntag"]
    static let weekdayShort = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]

    static func dayKey(_ date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// 0 = Monday … 6 = Sunday.
    static func weekdayIndex(_ date: Date) -> Int {
        (calendar.component(.weekday, from: date) + 5) % 7
    }

    static func weekIndex(for date: Date) -> Int? {
        let days = calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: date)).day ?? -1
        guard days >= 0 else { return nil }
        let week = days / 7
        return week < specs.count ? week : nil
    }

    static var daysUntilRace: Int {
        max(0, calendar.dateComponents([.day], from: calendar.startOfDay(for: Date()), to: raceDay).day ?? 0)
    }

    // MARK: Weekly targets

    private struct Item {
        let kind: SessionKind
        let title: String
        let detail: String
        let minutes: Int
    }

    private struct WeekSpec {
        let phase: String
        let focus: String
        let light: Bool
        let tue: Item
        let thu: Item
        let sun: Item
    }

    private static func walkRun(_ detail: String, _ minutes: Int) -> Item {
        Item(
            kind: .easyRun, title: "Lauf-Geh-Intervalle", detail: detail + " – ganz locker, im Plaudertempo.",
            minutes: minutes)
    }
    private static func easy(_ minutes: Int, _ extra: String = "") -> Item {
        Item(
            kind: .easyRun, title: "Lockerer Lauf",
            detail: "\(minutes) Minuten im Plaudertempo." + (extra.isEmpty ? "" : " " + extra), minutes: minutes)
    }
    private static func long(_ km: Int) -> Item {
        Item(
            kind: .longRun, title: "Langer Lauf",
            detail: "\(km) km ruhig und gleichmäßig. Lieber zu langsam als zu schnell.", minutes: km * 7)
    }
    private static func quality(_ title: String, _ detail: String, _ minutes: Int) -> Item {
        Item(
            kind: .quality, title: title,
            detail: detail + " Davor 10 Minuten einlaufen, danach 10 Minuten auslaufen.", minutes: minutes)
    }

    private static let specs: [WeekSpec] = [
        // Intro
        WeekSpec(
            phase: "Einstieg", focus: "Gewöhnung: Lauf-Geh-Intervalle", light: false,
            tue: walkRun("6 × (3 Min. laufen / 1 Min. gehen)", 25),
            thu: walkRun("6 × (3 Min. laufen / 1 Min. gehen)", 25),
            sun: walkRun("5 × (5 Min. laufen / 1 Min. gehen)", 30)),
        WeekSpec(
            phase: "Einstieg", focus: "Laufabschnitte werden länger", light: false,
            tue: walkRun("5 × (4 Min. laufen / 1 Min. gehen)", 25),
            thu: walkRun("5 × (4 Min. laufen / 1 Min. gehen)", 25),
            sun: walkRun("4 × (7 Min. laufen / 1 Min. gehen)", 32)),
        WeekSpec(
            phase: "Einstieg", focus: "Weihnachtswoche: dranbleiben, nicht übertreiben", light: false,
            tue: walkRun("4 × (6 Min. laufen / 1 Min. gehen)", 28),
            thu: walkRun("4 × (6 Min. laufen / 1 Min. gehen)", 28),
            sun: walkRun("3 × (10 Min. laufen / 1 Min. gehen)", 33)),
        WeekSpec(
            phase: "Einstieg", focus: "Entlastungswoche – Ziel: 30 Minuten am Stück", light: true,
            tue: walkRun("3 × (8 Min. laufen / 1 Min. gehen)", 27),
            thu: easy(25),
            sun: easy(30, "Dein erster Lauf ohne Gehpause!")),
        // Base
        WeekSpec(
            phase: "Grundlage", focus: "Ausdauer aufbauen", light: false,
            tue: easy(30), thu: easy(35), sun: long(6)),
        WeekSpec(
            phase: "Grundlage", focus: "Erste Intervalle", light: false,
            tue: quality("Intervalle", "6 × 400 m zügig (nicht maximal), dazwischen 2 Min. traben.", 40),
            thu: easy(35), sun: long(7)),
        WeekSpec(
            phase: "Grundlage", focus: "Umfang steigt", light: false,
            tue: quality("Intervalle", "8 × 400 m zügig, dazwischen 2 Min. traben.", 45),
            thu: easy(40), sun: long(8)),
        WeekSpec(
            phase: "Grundlage", focus: "Entlastung + 5-km-Test", light: true,
            tue: easy(30),
            thu: easy(30, "Am Ende 4 kurze Steigerungsläufe à 80 m."),
            sun: Item(
                kind: .test, title: "5-km-Test",
                detail:
                    "10 Min. einlaufen, dann 5 km so schnell, wie du gleichmäßig durchhältst. Die Statistik rechnet daraus deine Halbmarathon-Zeit hoch.",
                minutes: 50)),
        WeekSpec(
            phase: "Grundlage", focus: "Längere Intervalle", light: false,
            tue: quality("Intervalle", "4 × 1000 m zügig, dazwischen 3 Min. traben.", 45),
            thu: easy(40), sun: long(10)),
        WeekSpec(
            phase: "Grundlage", focus: "Zweistellig beim langen Lauf", light: false,
            tue: quality("Intervalle", "5 × 1000 m zügig, dazwischen 3 Min. traben.", 50),
            thu: easy(40), sun: long(11)),
        // Build
        WeekSpec(
            phase: "Aufbau", focus: "Tempohärte", light: false,
            tue: quality("Tempodauerlauf", "20 Min. zügig am Stück – anstrengend, aber kontrolliert.", 45),
            thu: easy(45), sun: long(12)),
        WeekSpec(
            phase: "Aufbau", focus: "Entlastungswoche", light: true,
            tue: quality("Intervalle", "4 × 1000 m zügig, dazwischen 3 Min. traben.", 45),
            thu: easy(35), sun: long(10)),
        WeekSpec(
            phase: "Aufbau", focus: "Renntempo + 10-km-Test", light: false,
            tue: quality("Renntempo", "3 × 2 km im Renntempo (RACEPACE /km), dazwischen 3 Min. traben.", 50),
            thu: easy(45),
            sun: Item(
                kind: .test, title: "10-km-Test",
                detail:
                    "10 Min. einlaufen, dann 10 km gleichmäßig schnell – gern bei einem Volkslauf. Danach passen wir das Renntempo an.",
                minutes: 75)),
        WeekSpec(
            phase: "Aufbau", focus: "Längste Renntempo-Einheit", light: false,
            tue: quality("Renntempo", "3 × 3 km im Renntempo (RACEPACE /km), dazwischen 3 Min. traben.", 60),
            thu: easy(45), sun: long(15)),
        WeekSpec(
            phase: "Aufbau", focus: "Höhepunkt: längster Lauf", light: false,
            tue: quality("Tempodauerlauf", "25 Min. zügig am Stück.", 50),
            thu: easy(45), sun: long(17)),
        // Tapering
        WeekSpec(
            phase: "Tapering", focus: "Umfang runter, Frische rauf", light: true,
            tue: quality("Renntempo", "3 × 2 km im Renntempo (RACEPACE /km), dazwischen 3 Min. traben.", 45),
            thu: easy(40), sun: long(13)),
        WeekSpec(
            phase: "Rennwoche", focus: "Landshut läuft!", light: true,
            tue: quality("Renntempo-Erinnerung", "4 × 1 km im Renntempo (RACEPACE /km), dazwischen 2 Min. traben.", 35),
            thu: easy(20, "Am Ende 4 kurze Steigerungsläufe. Danach nur noch ausruhen."),
            sun: Item(
                kind: .race, title: "Landshut läuft – Halbmarathon",
                detail:
                    "Start vor dem Rathaus in der Altstadt. Ziel-Pace RACEPACE /km – die ersten 5 km bewusst ruhig, ab km 15 darfst du zulegen. Viel Erfolg!",
                minutes: 120)),
    ]

    // MARK: Plan generation

    static var weekCount: Int { specs.count }

    static func weeks(sport: RacketSport, racePace: String) -> [PlanWeek] {
        (0..<specs.count).map { week(index: $0, sport: sport, racePace: racePace) }
    }

    static func sessions(on date: Date, sport: RacketSport, racePace: String) -> [PlanSession] {
        guard let index = weekIndex(for: date) else { return [] }
        let key = dayKey(date)
        return week(index: index, sport: sport, racePace: racePace).sessions.filter { dayKey($0.date) == key }
    }

    /// Date of a weekday (0 = Monday) in a plan week.
    static func date(week: Int, weekday: Int) -> Date {
        calendar.date(byAdding: .day, value: 7 * week + weekday, to: start) ?? start
    }

    static func week(index weekIndex: Int, sport: RacketSport, racePace: String) -> PlanWeek {
        let spec = specs[weekIndex]
        let isRaceWeek = weekIndex == specs.count - 1
        let weekStart = calendar.date(byAdding: .day, value: 7 * weekIndex, to: start) ?? start

        var slots: [Item?] = Array(repeating: nil, count: 7)
        slots[0] = coreItem(spec)
        slots[1] = spec.tue
        slots[3] = spec.thu
        slots[4] = isRaceWeek ? nil : coreItem(spec)
        slots[5] =
            isRaceWeek
            ? nil
            : Item(
                kind: .mobility, title: "Mobilität & Faszienrolle",
                detail: "Ganz entspannt: ausrollen und Beweglichkeit für Hüfte, Waden und Rücken.", minutes: 20)
        slots[6] = spec.sun

        if sport.plays(inWeek: weekIndex) {
            placeRacketSport(sport, in: &slots, isRaceWeek: isRaceWeek)
        }

        var sessions: [PlanSession] = []
        for (offset, slot) in slots.enumerated() {
            guard let item = slot, let day = calendar.date(byAdding: .day, value: offset, to: weekStart) else {
                continue
            }
            sessions.append(
                PlanSession(
                    date: day, kind: item.kind, title: item.title,
                    detail: item.detail.replacingOccurrences(of: "RACEPACE", with: racePace),
                    minutes: item.minutes, week: weekIndex))
            if item.kind == .longRun || item.kind == .test {
                sessions.append(
                    PlanSession(
                        date: day, kind: .recovery, title: "Ausrollen & Dehnen",
                        detail: "Nach dem langen Lauf: erst mit der Faszienrolle ausrollen, dann ruhig dehnen.",
                        minutes: 15, week: weekIndex))
            } else if item.kind.isRun && item.kind != .race {
                sessions.append(
                    PlanSession(
                        date: day, kind: .stretch, title: "Dehnen nach dem Lauf",
                        detail: "Direkt nach dem Auslaufen, jede Dehnung ruhig halten, nicht wippen.",
                        minutes: 10, week: weekIndex))
            }
        }
        return PlanWeek(index: weekIndex, start: weekStart, phase: spec.phase, focus: spec.focus, sessions: sessions)
    }

    /// Puts the racket sport on its weekday; the session it displaces moves to Wednesday.
    private static func placeRacketSport(_ sport: RacketSport, in slots: inout [Item?], isRaceWeek: Bool) {
        // Race week: no racket sport from Friday, and not on Monday either (race pace would follow the next day).
        guard let sportDay = sport.weekday, !(isRaceWeek && (sportDay >= 4 || sportDay == 0)) else { return }
        let racket = Item(
            kind: .tennis, title: sport.name,
            detail: "Zählt als intensive Einheit – am Tag danach nur locker.", minutes: 90)
        if sportDay == 6 {
            // Racket sport on Sunday: long run moves to Saturday, mobility to Wednesday.
            if slots[2] == nil { slots[2] = slots[5] }
            slots[5] = slots[6]
            slots[6] = racket
        } else {
            if sportDay != 2, let displaced = slots[sportDay], slots[2] == nil { slots[2] = displaced }
            slots[sportDay] = racket
            // Played on Monday: swap Tuesday's intervals/tempo with Thursday's easy run.
            if sportDay == 0, slots[1]?.kind == .quality, slots[3]?.kind == .easyRun { slots.swapAt(1, 3) }
        }
    }

    private static func coreItem(_ spec: WeekSpec) -> Item {
        let detail: String
        switch spec.phase {
        case "Einstieg": detail = "Grundübungen sauber lernen – langsam und kontrolliert, Bauch fest."
        case "Grundlage":
            detail =
                "Jetzt mit schwereren Varianten auf einem Bein – stärkt Hüfte und Beine, schützt Knie und Schienbeine."
        case "Aufbau":
            detail = "Langsamer werden: 3 Sekunden absenken, kurz halten. Haltezeiten um 10 Sekunden verlängern."
        default: detail = "Nur noch locker, keine neuen Übungen."
        }
        return Item(kind: .core, title: "Core & Stabi", detail: detail, minutes: spec.light ? 15 : 20)
    }

    // MARK: Exercises for a session

    /// Picks the exercises for a core, stretching or mobility session. The user's own exercises come first
    /// and rotate weekly with the built-in ones to keep things varied.
    static func exercises(for session: PlanSession, from all: [Exercise]) -> [Exercise] {
        // From the base phase (week 5) the harder variants replace their easier exercise.
        let maxLevel = session.week >= 4 ? 2 : 1
        func list(_ category: ExerciseCategory) -> [Exercise] {
            var items = all.filter { $0.category == category && $0.level <= maxLevel }
            let replaced = Set(items.filter { $0.level >= 2 }.map(\.replacesTitle).filter { !$0.isEmpty })
            items.removeAll { replaced.contains($0.title) && $0.level < 2 }
            return items.sorted {
                ($0.isBuiltIn ? 1 : 0, $0.sortIndex, $0.createdAt) < ($1.isBuiltIn ? 1 : 0, $1.sortIndex, $1.createdAt)
            }
        }
        /// Up to half of the slots go to the user's own exercises; the rest rotate through the built-in ones.
        func choose(_ category: ExerciseCategory, _ count: Int, _ seed: Int) -> [Exercise] {
            let all = list(category)
            let own = all.filter { !$0.isBuiltIn }
            let builtIn = all.filter { $0.isBuiltIn }
            let ownPart = pick(own, min(own.count, (count + 1) / 2), seed)
            return ownPart + pick(builtIn, count - ownPart.count, seed)
        }
        // Monday and Friday get different exercises.
        let seed = session.week * 2 + (weekdayIndex(session.date) >= 3 ? 1 : 0)
        switch session.kind {
        case .core:
            return choose(.core, 3, seed) + choose(.stabi, 3, seed)
        case .stretch:
            return choose(.dehnen, 4, seed)
        case .recovery:
            // Saturday and Sunday alternate between different body areas for rolling.
            return choose(.faszien, 2, session.week) + choose(.dehnen, 3, session.week)
        case .mobility:
            return list(.mobility) + choose(.faszien, 2, session.week + 1) + choose(.dehnen, 2, session.week)
        default:
            return []
        }
    }

    private static func pick(_ items: [Exercise], _ count: Int, _ seed: Int) -> [Exercise] {
        guard items.count > count else { return items }
        let first = (seed * count) % items.count
        return (0..<count).map { items[(first + $0) % items.count] }
    }
}
