import SwiftUI
import SwiftData

@main
struct LaufTrackerApp: App {
    @State private var tracker = RunTracker()
    @State private var health = HealthStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(tracker)
                .environment(health)
        }
        .modelContainer(for: [Run.self, Exercise.self, SessionDone.self])
    }
}

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<Exercise> { $0.isNew == true }) private var newExercises: [Exercise]
    @Query(sort: \Run.date) private var runs: [Run]
    @Environment(HealthStore.self) private var health
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            PlanView()
                .tabItem { Label("Plan", systemImage: "calendar") }
                .tag(0)
            RecordView()
                .tabItem { Label("Laufen", systemImage: "figure.run") }
                .tag(1)
            ExercisesView()
                .tabItem { Label("Übungen", systemImage: "figure.core.training") }
                .badge(newExercises.count)
                .tag(2)
            HistoryView()
                .tabItem { Label("Verlauf", systemImage: "list.bullet") }
                .tag(3)
            StatsView()
                .tabItem { Label("Statistik", systemImage: "chart.bar.fill") }
                .tag(4)
        }
        .tint(.orange)
        .task {
            ExerciseLibrary.seedIfNeeded(context)
            importShares()
            await Reminders.refresh()
            await health.refresh(runs: runs.map(\.interval))
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            importShares()
            Task {
                await Reminders.refresh()
                await health.refresh(runs: runs.map(\.interval))
            }
        }
        .onChange(of: runs.count) { _, _ in
            Task { await health.refresh(runs: runs.map(\.interval)) }
        }
    }

    /// Übungen, die über den Teilen-Button gespeichert wurden, übernehmen und den Übungen-Tab zeigen.
    private func importShares() {
        if ShareImporter.importPending(into: context) > 0 {
            tab = 2
        }
    }
}
