import SwiftUI

// MARK: - Home

/// Today's main task, start buttons and the next days.
struct WatchHomeView: View {
    @Environment(WorkoutManager.self) private var workout
    @Environment(WatchSessionLink.self) private var link

    var body: some View {
        List {
            Section {
                if let today = link.today {
                    TodayCard(day: today)
                } else {
                    Text("Noch kein Plan – öffne LaufTracker einmal auf dem iPhone.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            Section("Lauf starten") {
                if let intervals = link.today?.intervals {
                    Button {
                        Task { await workout.start(intervals: intervals) }
                    } label: {
                        Label("Intervalle: \(intervals.rounds) × \(intervals.runSeconds / 60)/\(intervals.walkSeconds / 60)",
                            systemImage: "figure.run.circle")
                    }
                    .tint(.orange)
                }
                Button {
                    Task { await workout.start(intervals: nil) }
                } label: {
                    Label("Freier Lauf", systemImage: "figure.run")
                }
                Button {
                    link.send(.start)
                } label: {
                    Label("Auf dem iPhone starten", systemImage: "iphone")
                }
            }
            if let note = link.note ?? workout.errorText {
                Text(note).font(.footnote).foregroundStyle(.orange)
            }
            if !link.upcoming.isEmpty {
                Section("Nächste Tage") {
                    ForEach(link.upcoming) { day in
                        VStack(alignment: .leading) {
                            Text(day.date, format: .dateTime.weekday(.abbreviated).day())
                                .font(.caption2).foregroundStyle(.secondary)
                            Text(day.title).font(.footnote)
                        }
                    }
                }
            }
        }
        .navigationTitle("LaufTracker")
    }
}

private struct TodayCard: View {
    let day: WatchPlanDay

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Heute").font(.caption2).foregroundStyle(.orange)
            Text(day.title).font(.headline)
            if !day.detail.isEmpty {
                Text(day.detail).font(.caption2).foregroundStyle(.secondary)
            }
            if !day.extras.isEmpty {
                Text("+ " + day.extras.joined(separator: ", ")).font(.caption2).foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Workout on the watch

/// Live screen of a run recorded on the watch; swipe left for the controls.
struct WatchWorkoutView: View {
    @Environment(WorkoutManager.self) private var workout
    @State private var page = 1

    var body: some View {
        TabView(selection: $page) {
            WorkoutControls().tag(0)
            WorkoutMetrics().tag(1)
        }
        .tabViewStyle(.page)
    }
}

private struct WorkoutMetrics: View {
    @Environment(WorkoutManager.self) private var workout

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let position = workout.intervalPosition {
                Text(position.isRunning ? "LAUFEN" : "GEHEN")
                    .font(.headline).foregroundStyle(position.isRunning ? .orange : .green)
                Text("noch \(WatchLink.durationText(position.remaining)) · Runde \(position.round)")
                    .font(.caption2)
            } else if workout.intervals != nil {
                Text("Intervalle geschafft 🎉").font(.caption).foregroundStyle(.green)
            }
            Text(WatchLink.durationText(workout.elapsed))
                .font(.system(.title, design: .rounded).monospacedDigit()).foregroundStyle(.yellow)
            Text(WatchLink.distanceText(workout.distance)).font(.title3.monospacedDigit())
            Text("\(WatchLink.paceText(workout.averagePace)) /km Ø").font(.body.monospacedDigit())
            if let heartRate = workout.heartRate {
                Label("\(Int(heartRate))", systemImage: "heart.fill")
                    .font(.body.monospacedDigit()).foregroundStyle(.red)
            }
            if workout.phase == .paused {
                Text("Pausiert").font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal)
    }
}

private struct WorkoutControls: View {
    @Environment(WorkoutManager.self) private var workout
    @State private var confirmDiscard = false

    var body: some View {
        VStack(spacing: 10) {
            if workout.phase == .paused {
                Button("Weiter", systemImage: "play.fill") { workout.resume() }.tint(.green)
            } else {
                Button("Pause", systemImage: "pause.fill") { workout.pause() }.tint(.yellow)
            }
            Button("Beenden", systemImage: "stop.fill", role: .destructive) { workout.end() }
                .disabled(workout.phase == .ending || workout.phase == .starting)
            Button("Verwerfen", systemImage: "trash") { confirmDiscard = true }
                .disabled(workout.phase == .ending)
        }
        .padding(.horizontal)
        .confirmationDialog("Lauf verwerfen?", isPresented: $confirmDiscard) {
            Button("Verwerfen", role: .destructive) { workout.discard() }
            Button("Weiterlaufen", role: .cancel) {}
        } message: {
            Text("Nichts wird gespeichert.")
        }
    }
}

// MARK: - Summary

struct WatchSummaryView: View {
    @Environment(WorkoutManager.self) private var workout
    @State private var confirmDelete = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                Text("Geschafft! 💪").font(.headline)
                if let summary = workout.summary {
                    LabeledContent("Zeit", value: WatchLink.durationText(summary.duration))
                    LabeledContent("Strecke", value: WatchLink.distanceText(summary.distance))
                    if summary.distance > 50 {
                        LabeledContent(
                            "Pace", value: WatchLink.paceText(summary.duration / (summary.distance / 1000)) + " /km")
                    }
                    if let heartRate = summary.averageHeartRate {
                        LabeledContent("Puls Ø", value: "\(Int(heartRate))")
                    }
                    LabeledContent("Energie", value: "\(Int(summary.energy)) kcal")
                }
                ForEach(Array(workout.kilometerTimes.enumerated()), id: \.offset) { index, seconds in
                    LabeledContent("km \(index + 1)", value: WatchLink.paceText(seconds))
                        .font(.caption)
                }
                Text("In Health gespeichert – die iPhone-App zeigt den Lauf im Verlauf.")
                    .font(.caption2).foregroundStyle(.secondary)
                Button("Fertig") { workout.dismissSummary() }.tint(.orange)
                Button("Lauf löschen", systemImage: "trash", role: .destructive) { confirmDelete = true }
                if let error = workout.errorText {
                    Text(error).font(.caption2).foregroundStyle(.orange)
                }
            }
        }
        .confirmationDialog("Lauf löschen?", isPresented: $confirmDelete) {
            Button("Löschen", role: .destructive) { Task { await workout.deleteSavedRun() } }
            Button("Behalten", role: .cancel) {}
        } message: {
            Text("Er wird auch aus Health entfernt.")
        }
    }
}

// MARK: - Remote for the iPhone

/// A run is being recorded on the iPhone: live values and pause/stop from the wrist.
struct PhoneRemoteView: View {
    @Environment(WatchSessionLink.self) private var link

    var body: some View {
        let status = link.phoneStatus
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                Label("Lauf auf dem iPhone", systemImage: "iphone").font(.caption2).foregroundStyle(.orange)
                Text(WatchLink.durationText(status?.elapsed ?? 0))
                    .font(.system(.title, design: .rounded).monospacedDigit()).foregroundStyle(.yellow)
                Text(WatchLink.distanceText(status?.distance ?? 0)).font(.title3.monospacedDigit())
                Text("\(WatchLink.paceText(status?.currentPace)) /km").font(.body.monospacedDigit())
                HStack {
                    if status?.phase == "paused" {
                        Button("Weiter", systemImage: "play.fill") { link.send(.resume) }.tint(.green)
                    } else {
                        Button("Pause", systemImage: "pause.fill") { link.send(.pause) }.tint(.yellow)
                    }
                    Button("Stopp", systemImage: "stop.fill", role: .destructive) { link.send(.stop) }
                }
                .labelStyle(.iconOnly)
                if let note = link.note {
                    Text(note).font(.caption2).foregroundStyle(.orange)
                }
            }
        }
    }
}
