import Foundation

/// Storage shared by the app and the share extension (app group).
/// The extension drops shared exercises here; the app imports them on its next launch.
struct PendingShare: Codable, Identifiable {
    var id: UUID = UUID()
    var url: String
    var title: String
    var category: String
    var note: String
    var date: Date = Date()
}

enum SharedStore {
    static let groupID = "group.de.tobias.lauftracker"
    private static let key = "pendingShares"

    /// Categories as (raw value, display name) – must match `ExerciseCategory` in the app.
    static let categories: [(id: String, title: String)] = [
        ("core", "Core"), ("stabi", "Stabilität"), ("dehnen", "Dehnen"), ("mobility", "Mobilität"),
        ("faszien", "Faszienrolle"),
    ]

    private static var defaults: UserDefaults? { UserDefaults(suiteName: groupID) }

    static func load() -> [PendingShare] {
        guard let data = defaults?.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([PendingShare].self, from: data)) ?? []
    }

    static func append(_ share: PendingShare) {
        var all = load()
        all.append(share)
        save(all)
    }

    static func takeAll() -> [PendingShare] {
        let all = load()
        if !all.isEmpty { save([]) }
        return all
    }

    private static func save(_ shares: [PendingShare]) {
        defaults?.set(try? JSONEncoder().encode(shares), forKey: key)
    }
}
