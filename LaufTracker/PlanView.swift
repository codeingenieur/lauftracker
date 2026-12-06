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
                        ForEach(week.sessions) { session in
                            NavigationLink(value: session) {
                                SessionRow(
                                    session: session,
                                    done: isDone(session, doneKeys, runDays),
                                    showsDay: true,
                                    onToggle: { toggle(session) })
                            }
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
                    done: isDone(session, doneKeys, runDays),
                    onToggle: { toggle(session) })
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
        let today = weeks.flatMap(\.sessions).filter { TrainingPlan.dayKey($0.date) == todayKey }
        Section {
            if Date() < TrainingPlan.start {
                Label(
                    "Der Plan startet am Montag, 7. Dezember. Bis dahin: locker bleiben und die Übungen ausprobieren.",
                    systemImage: "calendar.badge.clock")
            } else if today.isEmpty {
                Label("Ruhetag – Erholung gehört zum Training.", systemImage: "bed.double")
            } else {
                ForEach(today) { session in
                    NavigationLink(value: session) {
                        SessionRow(
                            session: session,
                            done: isDone(session, doneKeys, runDays),
                            showsDay: false,
                            onToggle: { toggle(session) })
                    }
                }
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

struct SessionRow: View {
    let session: PlanSession
    let done: Bool
    let showsDay: Bool
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            if showsDay {
                VStack(spacing: 0) {
                    Text(TrainingPlan.weekdayShort[TrainingPlan.weekdayIndex(session.date)])
                        .font(.caption.bold())
                    Text(session.date.formatted(.dateTime.day()))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .frame(width: 28)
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
    let done: Bool
    let onToggle: () -> Void
    @Query(sort: [SortDescriptor(\Exercise.sortIndex), SortDescriptor(\Exercise.createdAt)])
    private var allExercises: [Exercise]

    var body: some View {
        let exercises = TrainingPlan.exercises(for: session, from: allExercises)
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
                Button(action: onToggle) {
                    Label(
                        done ? "Als offen markieren" : "Als erledigt markieren",
                        systemImage: done ? "arrow.uturn.backward.circle" : "checkmark.circle.fill")
                }
            }
        }
        .navigationTitle(session.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct PlanSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(RacketSport.Key.weekday) private var tennisWeekday = RacketSport.standard.weekday ?? -1
    @AppStorage(RacketSport.Key.everyOtherWeek) private var everyOtherWeek = RacketSport.standard.everyOtherWeek
    @AppStorage(RacketSport.Key.parity) private var weekParity = RacketSport.standard.parity
    @AppStorage(RacketSport.Key.name) private var sportName = RacketSport.standard.name
    @AppStorage("remindersOn") private var remindersOn = false
    @AppStorage("reminderMinutes") private var reminderMinutes = 18 * 60
    @State private var denied = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Sportart", selection: $sportName) {
                        ForEach(RacketSport.names, id: \.self) { Text($0).tag($0) }
                    }
                    Picker("Tag", selection: $tennisWeekday) {
                        Text("Kein \(sportName)").tag(-1)
                        ForEach(0..<7, id: \.self) { day in
                            Text(TrainingPlan.weekdayNames[day]).tag(day)
                        }
                    }
                    if tennisWeekday >= 0 {
                        Picker("Rhythmus", selection: $everyOtherWeek) {
                            Text("Jede Woche").tag(false)
                            Text("Alle 2 Wochen").tag(true)
                        }
                        if everyOtherWeek {
                            Picker("Nächster Termin", selection: $weekParity) {
                                ForEach(nextWeeks, id: \.self) { week in
                                    Text(
                                        TrainingPlan.date(week: week, weekday: tennisWeekday),
                                        format: .dateTime.weekday(.abbreviated).day().month()
                                    )
                                    .tag(week % 2)
                                }
                            }
                        }
                    }
                } header: {
                    Text("Tennis & Padel")
                } footer: {
                    Text("Läufe und Core-Einheiten werden automatisch um deinen \(sportName)-Tag herum gelegt.")
                }

                Section {
                    Toggle("Tägliche Erinnerung", isOn: $remindersOn)
                    if remindersOn {
                        DatePicker("Uhrzeit", selection: reminderTime, displayedComponents: .hourAndMinute)
                    }
                } footer: {
                    if denied {
                        Text(
                            "Mitteilungen sind für LaufTracker ausgeschaltet. Erlaube sie in den iPhone-Einstellungen unter Mitteilungen."
                        )
                    } else {
                        Text("Erinnert dich an Trainingstagen an die Einheiten des Tages.")
                    }
                }
            }
            .navigationTitle("Plan-Einstellungen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }
                }
            }
            .onChange(of: remindersOn) { _, isOn in
                Task {
                    if isOn {
                        let granted = await Reminders.requestPermission()
                        if !granted {
                            remindersOn = false
                            denied = true
                        }
                    }
                    await Reminders.refresh()
                }
            }
            .onChange(of: reminderMinutes) { _, _ in
                Task { await Reminders.refresh() }
            }
            .onChange(of: sport) { _, _ in
                Task { await Reminders.refresh() }
            }
        }
    }

    private var sport: RacketSport {
        RacketSport(
            weekday: tennisWeekday >= 0 ? tennisWeekday : nil,
            everyOtherWeek: everyOtherWeek, parity: weekParity, name: sportName)
    }

    /// The next two plan weeks in which the chosen weekday is still ahead – to pick the biweekly rhythm.
    private var nextWeeks: [Int] {
        let today = TrainingPlan.calendar.startOfDay(for: Date())
        var week = TrainingPlan.weekIndex(for: today) ?? 0
        if TrainingPlan.date(week: week, weekday: max(tennisWeekday, 0)) < today { week += 1 }
        return [week, week + 1]
    }

    private var reminderTime: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(
                    bySettingHour: reminderMinutes / 60, minute: reminderMinutes % 60,
                    second: 0, of: Date()) ?? Date()
            },
            set: { date in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                reminderMinutes = (parts.hour ?? 18) * 60 + (parts.minute ?? 0)
            }
        )
    }
}
