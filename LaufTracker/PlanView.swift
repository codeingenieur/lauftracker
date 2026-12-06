import SwiftData
import SwiftUI

extension SessionKind {
    var tint: Color {
        switch self {
        case .easyRun, .longRun: return .orange
        case .quality, .test: return .red
        case .race: return .yellow
        case .core: return .purple
        case .stretch, .recovery, .mobility: return .teal
        case .tennis: return .green
        }
    }
}

struct PlanView: View {
    @Environment(\.modelContext) private var context
    @Query private var dones: [SessionDone]
    @Query(sort: \Run.date) private var runs: [Run]
    @Environment(HealthStore.self) private var health
    @AppStorage(RacketSport.Key.weekday) private var tennisWeekday = RacketSport.standard.weekday ?? -1
    @AppStorage(RacketSport.Key.everyOtherWeek) private var everyOtherWeek = RacketSport.standard.everyOtherWeek
    @AppStorage(RacketSport.Key.parity) private var weekParity = RacketSport.standard.parity
    @AppStorage(RacketSport.Key.name) private var sportName = RacketSport.standard.name
    @AppStorage("targetSeconds") private var targetSeconds = 6900.0
    @State private var showSettings = false
    @State private var showPast = false

    private var sport: RacketSport {
        RacketSport(
            weekday: tennisWeekday >= 0 ? tennisWeekday : nil,
            everyOtherWeek: everyOtherWeek, parity: weekParity, name: sportName)
    }
    private var racePace: String { Fmt.pace(targetSeconds / 21.0975) }
    private var currentWeek: Int? { TrainingPlan.weekIndex(for: Date()) }

    var body: some View {
        let weeks = TrainingPlan.weeks(sport: sport, racePace: racePace)
        let doneKeys = Set(dones.map(\.key))
        let runDays = Set(runs.map { TrainingPlan.dayKey($0.date) })
        let firstVisible = showPast ? 0 : (currentWeek ?? 0)

        NavigationStack {
            List {
                todaySection(weeks: weeks, doneKeys: doneKeys, runDays: runDays)

                if firstVisible > 0 {
                    Button("Vergangene Wochen anzeigen") { showPast = true }
                }

                ForEach(weeks.filter { $0.index >= firstVisible }) { week in
                    Section {
                        ForEach(week.days) { day in
                            DayRow(
                                day: day, showsDay: true,
                                isDone: { isDone($0, doneKeys, runDays) }, onToggle: toggle)
                        }
                    } header: {
                        WeekHeader(week: week, isCurrent: week.index == currentWeek)
                    }
                }
            }
            .navigationTitle("Plan")
            .navigationDestination(for: PlanSession.self) { session in
                SessionDetailView(
                    session: session,
                    extras: weeks.flatMap(\.days).first { $0.main?.id == session.id }?.extras ?? [],
                    isDone: { isDone($0, doneKeys, runDays) },
                    onToggle: toggle)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Plan-Einstellungen")
                }
            }
            .sheet(isPresented: $showSettings) { PlanSettingsView() }
        }
    }

    @ViewBuilder
    private func todaySection(weeks: [PlanWeek], doneKeys: Set<String>, runDays: Set<String>) -> some View {
        let todayKey = TrainingPlan.dayKey(Date())
        let today = weeks.flatMap(\.days).first { $0.id == todayKey }
        Section {
            if Date() < TrainingPlan.start {
                Label(
                    "Der Plan startet am Montag, 7. Dezember. Bis dahin: locker bleiben und die Übungen ausprobieren.",
                    systemImage: "calendar.badge.clock")
            } else if let today, today.main != nil {
                DayRow(day: today, showsDay: false, isDone: { isDone($0, doneKeys, runDays) }, onToggle: toggle)
            } else {
                Label("Ruhetag – Erholung gehört zum Training.", systemImage: "bed.double")
            }
        } header: {
            Text("Heute")
        } footer: {
            Text("Noch \(TrainingPlan.daysUntilRace) Tage bis „Landshut läuft“ · Ziel-Pace \(racePace) /km")
        }
    }

    private func isDone(_ session: PlanSession, _ doneKeys: Set<String>, _ runDays: Set<String>) -> Bool {
        if doneKeys.contains(session.id) { return true }
        let day = TrainingPlan.dayKey(session.date)
        if session.kind.isRun && runDays.contains(day) { return true }
        // Watch workouts from Apple Health tick sessions off automatically.
        let watch = health.doneDayKeys
        switch session.kind {
        case let kind where kind.isRun: return watch.contains("\(day)-run")
        case .tennis: return watch.contains("\(day)-racket") || watch.contains("\(day)-other")
        case .core: return watch.contains("\(day)-strength")
        default: return false
        }
    }

    private func toggle(_ session: PlanSession) {
        if let existing = dones.first(where: { $0.key == session.id }) {
            context.delete(existing)
        } else {
            context.insert(SessionDone(key: session.id))
        }
        try? context.save()
    }
}

struct WeekHeader: View {
    let week: PlanWeek
    let isCurrent: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text("Woche \(week.index + 1) · \(week.phase)")
                if isCurrent {
                    Text("aktuell")
                        .font(.caption2.bold())
                        .padding(.horizontal, 6).padding(.vertical, 1)
                        .background(Color.orange, in: Capsule())
                        .foregroundStyle(.white)
                }
            }
            Text(
                "\(week.start.formatted(.dateTime.day().month(.abbreviated))) – \(week.end.formatted(.dateTime.day().month(.abbreviated))) · \(week.focus)"
            )
            .textCase(nil)
            .font(.caption)
        }
    }
}

/// One plan day: the main task as a full row, add-ons (stretching after the run) small underneath,
/// or a quiet "Ruhetag" line.
struct DayRow: View {
    let day: PlanDay
    let showsDay: Bool
    let isDone: (PlanSession) -> Bool
    let onToggle: (PlanSession) -> Void

    var body: some View {
        if let main = day.main {
            NavigationLink(value: main) {
                VStack(alignment: .leading, spacing: 6) {
                    SessionRow(session: main, done: isDone(main), showsDay: showsDay, onToggle: { onToggle(main) })
                    ForEach(day.extras) { extra in
                        AddOnRow(session: extra, done: isDone(extra), onToggle: { onToggle(extra) })
                            // Line up with the main title: day column (28) + icon (28) + spacing.
                            .padding(.leading, showsDay ? 80 : 40)
                    }
                }
            }
        } else {
            HStack(spacing: 12) {
                if showsDay {
                    DayLabel(date: day.date)
                }
                Image(systemName: "bed.double")
                    .frame(width: 28)
                Text("Ruhetag")
            }
            .font(.subheadline)
            .foregroundStyle(.tertiary)
        }
    }
}

/// Weekday and day of month, e.g. "Di" over "8".
struct DayLabel: View {
    let date: Date

    var body: some View {
        VStack(spacing: 0) {
            Text(TrainingPlan.weekdayShort[TrainingPlan.weekdayIndex(date)])
                .font(.caption.bold())
            Text(date.formatted(.dateTime.day()))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(width: 28)
    }
}

/// A small extra on top of the day's main task, ticked off separately.
struct AddOnRow: View {
    let session: PlanSession
    let done: Bool
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "plus")
                .font(.caption2.bold())
            Text("\(session.title) · \(session.minutes)′")
                .font(.caption)
                .strikethrough(done, color: .secondary)
            Spacer(minLength: 4)
            Button(action: onToggle) {
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .font(.body)
                    .foregroundStyle(done ? Color.green : Color.secondary)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(
                done ? "\(session.title) als offen markieren" : "\(session.title) als erledigt markieren")
        }
        .foregroundStyle(.secondary)
    }
}

struct SessionRow: View {
    let session: PlanSession
    let done: Bool
    let showsDay: Bool
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            if showsDay {
                DayLabel(date: session.date)
            }
            Image(systemName: session.kind.icon)
                .font(.title3)
                .foregroundStyle(session.kind.tint)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(session.title)
                    .strikethrough(done, color: .secondary)
                Text(session.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 4)
            Text("\(session.minutes)′")
                .font(.caption)
                .foregroundStyle(.secondary)
                .monospacedDigit()
            Button(action: onToggle) {
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(done ? Color.green : Color.secondary)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(done ? "Als offen markieren" : "Als erledigt markieren")
        }
        .opacity(done ? 0.6 : 1)
    }
}

struct SessionDetailView: View {
    let session: PlanSession
    /// Add-ons after the main task, e.g. stretching after the run.
    var extras: [PlanSession] = []
    let isDone: (PlanSession) -> Bool
    let onToggle: (PlanSession) -> Void
    @Query(sort: [SortDescriptor(\Exercise.sortIndex), SortDescriptor(\Exercise.createdAt)])
    private var allExercises: [Exercise]

    var body: some View {
        let exercises = TrainingPlan.exercises(for: session, from: allExercises)
        let done = isDone(session)
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Label(session.title, systemImage: session.kind.icon)
                        .font(.title3.bold())
                        .foregroundStyle(session.kind.tint)
                    Text(
                        session.date.formatted(.dateTime.weekday(.wide).day().month(.wide))
                            + " · \(session.minutes) Minuten"
                    )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    Text(session.detail)
                }
                .padding(.vertical, 4)
            }

            if session.kind.isRun {
                Section {
                    Label(
                        "Starte die Aufzeichnung im Tab „Laufen“. Sobald an diesem Tag ein Lauf gespeichert ist, wird die Einheit automatisch abgehakt.",
                        systemImage: "location.fill"
                    )
                    .font(.subheadline)
                }
            }

            if !exercises.isEmpty {
                Section("Übungen") {
                    ForEach(exercises) { exercise in
                        NavigationLink {
                            ExerciseDetailView(exercise: exercise)
                        } label: {
                            ExerciseRow(exercise: exercise)
                        }
                    }
                }
            } else if [SessionKind.core, .stretch, .recovery, .mobility].contains(session.kind) {
                Section {
                    Text("Noch keine Übungen in dieser Kategorie – füge welche im Tab „Übungen“ hinzu.")
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                Button {
                    onToggle(session)
                } label: {
                    Label(
                        done ? "Als offen markieren" : "Als erledigt markieren",
                        systemImage: done ? "arrow.uturn.backward.circle" : "checkmark.circle.fill")
                }
            }

            ForEach(extras) { extra in
                extraSection(extra)
            }
        }
        .navigationTitle(session.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    /// "Danach: Dehnen nach dem Lauf" with its exercises and its own tick.
    private func extraSection(_ extra: PlanSession) -> some View {
        let extraDone = isDone(extra)
        return Section {
            Text(extra.detail)
                .font(.subheadline)
            ForEach(TrainingPlan.exercises(for: extra, from: allExercises)) { exercise in
                NavigationLink {
                    ExerciseDetailView(exercise: exercise)
                } label: {
                    ExerciseRow(exercise: exercise)
                }
            }
            Button {
                onToggle(extra)
            } label: {
                Label(
                    extraDone ? "\(extra.title) als offen markieren" : "\(extra.title) erledigt",
                    systemImage: extraDone ? "arrow.uturn.backward.circle" : "checkmark.circle.fill")
            }
        } header: {
            Label("Danach: \(extra.title) · \(extra.minutes)′", systemImage: extra.kind.icon)
        }
    }
}
