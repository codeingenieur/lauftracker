import Foundation
import UserNotifications

/// Tägliche Erinnerung an die Einheiten aus dem Plan (lokale Mitteilungen, kein Server nötig).
/// Es werden immer die nächsten 30 Tage eingeplant; beim Öffnen der App wird nachgefüllt.
enum Reminders {
    private static let prefix = "plan-"

    static func requestPermission() async -> Bool {
        let center = UNUserNotificationCenter.current()
        return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    @MainActor
    static func refresh() async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        let old = pending.map(\.identifier).filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: old)

        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: "remindersOn") else { return }
        let minutes = defaults.object(forKey: "reminderMinutes") as? Int ?? 18 * 60
        let tennis = defaults.object(forKey: "tennisWeekday") as? Int ?? 2
        let target = defaults.object(forKey: "targetSeconds") as? Double ?? 6900
        let racePace = Fmt.pace(target / 21.0975)

        let calendar = TrainingPlan.calendar
        let today = calendar.startOfDay(for: Date())
        for offset in 0..<30 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            let sessions = TrainingPlan.sessions(on: day, tennisDay: tennis >= 0 ? tennis : nil, racePace: racePace)
                .filter { $0.kind != .stretch && $0.kind != .recovery }
            guard !sessions.isEmpty else { continue }

            var components = calendar.dateComponents([.year, .month, .day], from: day)
            components.hour = minutes / 60
            components.minute = minutes % 60
            guard let fireDate = calendar.date(from: components), fireDate > Date() else { continue }

            let content = UNMutableNotificationContent()
            content.title = sessions.contains { $0.kind == .race } ? "Heute ist Renntag! 🏅" : "Heute im Trainingsplan"
            content.body = sessions.map { "\($0.title) (\($0.minutes) Min.)" }.joined(separator: " · ")
            content.sound = .default

            let request = UNNotificationRequest(
                identifier: prefix + TrainingPlan.dayKey(day),
                content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false))
            try? await center.add(request)
        }
    }
}
