import SwiftUI

/// Plan settings: racket sport day and rhythm, reminders.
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
