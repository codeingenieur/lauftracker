import SwiftData
import SwiftUI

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
    /// Shared posts with screenshot text, reviewed one after another.
    @State private var reviewQueue: [ImportSource] = []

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
        .sheet(item: reviewBinding) { source in
            ImportReviewView(source: source)
        }
        .task {
            ExerciseLibrary.seedIfNeeded(context)
            importShares()
            await Reminders.refresh()
            await health.refresh(runs: runs.map(\.interval))
            await health.syncRuns(runs, context: context)
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            importShares()
            Task {
                await Reminders.refresh()
                await health.refresh(runs: runs.map(\.interval))
                // Catches a run whose write was skipped because a sync was already running.
                await health.syncRuns(runs, context: context)
            }
        }
        .onChange(of: runs.count) { _, _ in
            Task { await health.refresh(runs: runs.map(\.interval)) }
        }
    }

    /// Imports exercises saved via the share button and switches to the exercises tab.
    private func importShares() {
        let result = ShareImporter.importPending(into: context)
        reviewQueue += result.toReview
        if result.imported > 0 || !result.toReview.isEmpty {
            tab = 2
        }
    }

    /// The first queued review; dismissing it moves on to the next.
    private var reviewBinding: Binding<ImportSource?> {
        Binding(
            get: { reviewQueue.first },
            set: { newValue in
                if newValue == nil, !reviewQueue.isEmpty { reviewQueue.removeFirst() }
            })
    }
}
