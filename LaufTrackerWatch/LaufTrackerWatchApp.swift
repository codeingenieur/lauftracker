import SwiftUI

/// Watch app: today's plan session, runs recorded on the watch alone (GPS, heart rate, run-walk intervals)
/// and a remote control for runs recorded on the iPhone.
@main
struct LaufTrackerWatchApp: App {
    @State private var workout = WorkoutManager()
    @State private var link = WatchSessionLink()

    var body: some Scene {
        WindowGroup {
            WatchRootView()
                .environment(workout)
                .environment(link)
                .task { link.activate() }
        }
    }
}

/// Picks the screen: a running watch workout wins, then a run on the iPhone, otherwise the plan.
struct WatchRootView: View {
    @Environment(WorkoutManager.self) private var workout
    @Environment(WatchSessionLink.self) private var link

    var body: some View {
        switch workout.phase {
        case .finished:
            WatchSummaryView()
        case .starting, .running, .paused, .ending:
            WatchWorkoutView()
        case .idle:
            if link.phoneRunActive {
                PhoneRemoteView()
            } else {
                NavigationStack { WatchHomeView() }
            }
        }
    }
}
