import Foundation

/// Gemeinsamer Speicher von App und Teilen-Erweiterung (App Group).
/// Die Erweiterung legt geteilte Übungen hier ab, die App übernimmt sie beim nächsten Öffnen.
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

    /// Kategorien als (Rohwert, Anzeigename) – identisch zu ExerciseCategory in der App.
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
