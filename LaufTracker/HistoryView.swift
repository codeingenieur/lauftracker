import MapKit
import SwiftData
import SwiftUI

struct HistoryView: View {
    @Query(sort: \Run.date, order: .reverse) private var runs: [Run]
    @Environment(\.modelContext) private var context
    @Environment(HealthStore.self) private var health
    @State private var deleteFailed = false

    private enum Entry: Identifiable {
        case run(Run)
        case workout(HealthWorkout)
        var date: Date {
            switch self {
            case .run(let run): return run.date
            case .workout(let workout): return workout.start
            }
        }
        var id: AnyHashable {
            switch self {
            case .run(let run): return run.persistentModelID
            case .workout(let workout): return workout.id
            }
        }
    }

    /// App runs and watch workouts combined; a watch run recorded at the same time as an app run appears once.
    private var entries: [Entry] {
        let watch = health.workoutsExcludingOverlaps(with: runs.map(\.interval))
        return (runs.map(Entry.run) + watch.map(Entry.workout)).sorted { $0.date > $1.date }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(entries) { entry in
                    switch entry {
                    case .run(let run):
                        NavigationLink {
                            RunDetailView(run: run)
                        } label: {
                            RunRow(run: run)
                        }
                        .swipeActions {
                            Button(role: .destructive) {
                                delete(run)
                            } label: {
                                Label("Löschen", systemImage: "trash")
                            }
                        }
                    case .workout(let workout):
                        NavigationLink {
                            WorkoutDetailView(workout: workout)
                        } label: {
                            WorkoutRow(workout: workout)
                        }
                        .swipeActions {
                            if health.canDelete(workout) {
                                Button(role: .destructive) {
                                    Task { deleteFailed = !(await health.deleteWorkout(id: workout.id)) }
                                } label: {
                                    Label("Löschen", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .refreshable { await health.refresh(runs: runs.map(\.interval)) }
            .overlay {
                if entries.isEmpty {
                    ContentUnavailableView(
                        "Noch keine Läufe",
                        systemImage: "figure.run",
                        description: Text("Starte deinen ersten Lauf im Tab „Laufen“."))
                }
            }
            .navigationTitle("Verlauf")
            .alert("Nicht gelöscht", isPresented: $deleteFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(
                    "Health erlaubt das hier nicht. Lösch das Training in der Fitness-App: Training antippen → Löschen."
                )
            }
        }
    }

    /// Deletes an app run here and, if it was written there, in Health too.
    private func delete(_ run: Run) {
        let healthID = UUID(uuidString: run.healthWorkoutID)
        context.delete(run)
        try? context.save()
        if let healthID {
            Task { await health.deleteWorkout(id: healthID) }
        }
    }
}

struct RunRow: View {
    let run: Run

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(Fmt.km(run.distance)) km")
                    .font(.headline)
                Text(run.date.formatted(.dateTime.weekday(.wide).day().month().hour().minute()))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(Fmt.duration(run.duration))
                    .monospacedDigit()
                Text("\(Fmt.pace(run.pace)) /km")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
    }
}

struct RunDetailView: View {
    let run: Run

    var body: some View {
        let segs = segments(of: run.route)
        let fastest = run.splits.min() ?? 1

        List {
            if !segs.isEmpty {
                Section {
                    Map(initialPosition: .automatic) {
                        ForEach(segs.indices, id: \.self) { i in
                            MapPolyline(coordinates: segs[i])
                                .stroke(.orange, lineWidth: 4)
                        }
                    }
                    .frame(height: 260)
                    .listRowInsets(EdgeInsets())
                }
            }

            Section("Übersicht") {
                LabeledContent("Distanz", value: "\(Fmt.km(run.distance)) km")
                LabeledContent("Zeit", value: Fmt.duration(run.duration))
                LabeledContent("Ø Pace", value: "\(Fmt.pace(run.pace)) /km")
            }

            RunHeartRateSections(run: run)

            if !run.splits.isEmpty {
                Section("Kilometer") {
                    ForEach(run.splits.indices, id: \.self) { i in
                        let split = run.splits[i]
                        HStack(spacing: 10) {
                            Text("km \(i + 1)")
                                .frame(width: 52, alignment: .leading)
                                .foregroundStyle(.secondary)
                            Capsule()
                                .fill(split == fastest ? Color.orange : Color.orange.opacity(0.45))
                                .frame(width: max(12, 140 * fastest / split), height: 10)
                            Spacer()
                            Text(Fmt.pace(split))
                                .monospacedDigit()
                        }
                    }
                }
            }
        }
        .navigationTitle(run.date.formatted(date: .abbreviated, time: .shortened))
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Deleting watch workouts

extension View {
    /// Toolbar trash button for a workout this app or its watch app wrote (others can't be deleted from here).
    func deleteButton(for workout: HealthWorkout) -> some View {
        modifier(WorkoutDeletion(workout: workout))
    }
}

private struct WorkoutDeletion: ViewModifier {
    let workout: HealthWorkout
    @Environment(HealthStore.self) private var health
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false
    @State private var deleteFailed = false

    func body(content: Content) -> some View {
        content
            .toolbar {
                if health.canDelete(workout) {
                    Button("Löschen", systemImage: "trash", role: .destructive) { confirmDelete = true }
                }
            }
            .confirmationDialog("Training löschen?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Löschen", role: .destructive) {
                    Task {
                        if await health.deleteWorkout(id: workout.id) { dismiss() } else { deleteFailed = true }
                    }
                }
            } message: {
                Text("Es wird auch aus Apple Health entfernt.")
            }
            .alert("Nicht gelöscht", isPresented: $deleteFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Health erlaubt das hier nicht. Lösch das Training in der Fitness-App.")
            }
    }
}
