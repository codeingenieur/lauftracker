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
    /// Text read from shared screenshots. Optional so shares buffered by an older version still decode.
    var recognizedText: String?
}

enum SharedStore {
    static let groupID = "group.de.tobias.lauftracker"
    private static let key = "pendingShares"

    /// Categories as (raw value, display name) – must match `ExerciseCategory` in the app.
    static let categories: [(id: String, title: String)] = [
        ("core", "Core"), ("stabi", "Stabilität"), ("dehnen", "Dehnen"), ("mobility", "Mobilität"),
        ("faszien", "Faszienrolle"),
    ]

    /// A first guess of the category (raw value) from a title or caption.
    static func guessCategory(from text: String) -> String {
        let lowered = text.lowercased()
        if ["faszie", "foam", "roller", "rolle", "ausroll"].contains(where: { lowered.contains($0) }) {
            return "faszien"
        }
        if ["dehn", "stretch"].contains(where: { lowered.contains($0) }) { return "dehnen" }
        if ["mobil", "yoga", "flexib"].contains(where: { lowered.contains($0) }) { return "mobility" }
        let legsAndBalance = [
            "balance", "stabi", "einbein", "single leg", "squat", "lunge", "knie", "fuß", "hüfte", "hip",
            "wandsitz", "wall sit", "step", "kreuzheben", "deadlift", "wade", "calf", "ausfallschritt",
        ]
        if legsAndBalance.contains(where: { lowered.contains($0) }) {
            return "stabi"
        }
        return "core"
    }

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
