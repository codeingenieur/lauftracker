import CoreLocation
import Foundation
import SwiftData

/// One GPS point of the route. `seg` increments when the run resumes after a pause,
/// so the map does not draw a line across the pause.
struct RoutePoint: Codable {
    var lat: Double
    var lon: Double
    var alt: Double
    var time: Date
    var seg: Int
}

@Model
final class Run {
    var date: Date = Date()
    /// Meters.
    var distance: Double = 0
    /// Seconds in motion (excluding pauses).
    var duration: Double = 0
    /// Seconds per full kilometer.
    var splits: [Double] = []
    @Attribute(.externalStorage) var routeData: Data = Data()

    init(date: Date, distance: Double, duration: Double, route: [RoutePoint], splits: [Double]) {
        self.date = date
        self.distance = distance
        self.duration = duration
        self.splits = splits
        self.routeData = (try? JSONEncoder().encode(route)) ?? Data()
    }

    var route: [RoutePoint] {
        (try? JSONDecoder().decode([RoutePoint].self, from: routeData)) ?? []
    }

    /// Seconds per kilometer.
    var pace: Double {
        distance > 0 ? duration / (distance / 1000) : 0
    }
}

// MARK: - Exercises

enum ExerciseCategory: String, Codable, CaseIterable, Identifiable {
    case core, stabi, dehnen, mobility, faszien

    var id: String { rawValue }

    var title: String {
        switch self {
        case .core: return "Core"
        case .stabi: return "Stabilität"
        case .dehnen: return "Dehnen"
        case .mobility: return "Mobilität"
        case .faszien: return "Faszienrolle"
        }
    }

    var icon: String {
        switch self {
        case .core: return "figure.core.training"
        case .stabi: return "figure.strengthtraining.functional"
        case .dehnen: return "figure.cooldown"
        case .mobility: return "figure.flexibility"
        case .faszien: return "capsule"
        }
    }
}

@Model
final class Exercise {
    var title: String = ""
    var categoryRaw: String = ExerciseCategory.core.rawValue
    /// E.g. "3 × 30 s" or "3 × 12 je Seite" (shown in the UI, so German).
    var dosage: String = ""
    /// How to perform the exercise.
    var details: String = ""
    var sketchRaw: String = ""
    /// Link to the original (Instagram, YouTube …).
    var sourceURLString: String = ""
    var isBuiltIn: Bool = false
    /// Freshly imported via the share button and not viewed yet.
    var isNew: Bool = false
    var sortIndex: Int = 1000
    var createdAt: Date = Date()
    /// 1 = basic, 2 = harder variant (enters the plan in the base phase).
    var level: Int = 1
    /// Title of the easier exercise this variant replaces in the plan from level 2 on.
    var replacesTitle: String = ""

    init(
        title: String, category: ExerciseCategory, dosage: String = "", details: String = "",
        sketch: SketchKind? = nil, sourceURL: String = "", isBuiltIn: Bool = false,
        isNew: Bool = false, sortIndex: Int = 1000, level: Int = 1, replacesTitle: String = ""
    ) {
        self.title = title
        self.categoryRaw = category.rawValue
        self.dosage = dosage
        self.details = details
        self.sketchRaw = sketch?.rawValue ?? ""
        self.sourceURLString = sourceURL
        self.isBuiltIn = isBuiltIn
        self.isNew = isNew
        self.sortIndex = sortIndex
        self.createdAt = Date()
        self.level = level
        self.replacesTitle = replacesTitle
    }

    var category: ExerciseCategory {
        get { ExerciseCategory(rawValue: categoryRaw) ?? .core }
        set { categoryRaw = newValue.rawValue }
    }

    var sketch: SketchKind? {
        get { SketchKind(rawValue: sketchRaw) }
        set { sketchRaw = newValue?.rawValue ?? "" }
    }

    var sourceURL: URL? {
        sourceURLString.isEmpty ? nil : URL(string: sourceURLString)
    }

    var sourceName: String? {
        guard let host = sourceURL?.host?.lowercased() else { return nil }
        if host.contains("instagram") { return "Instagram" }
        if host.contains("youtu") { return "YouTube" }
        if host.contains("tiktok") { return "TikTok" }
        if host.contains("facebook") || host.contains("fb.") { return "Facebook" }
        if host.contains("pinterest") || host.contains("pin.it") { return "Pinterest" }
        return host.replacingOccurrences(of: "www.", with: "")
    }
}

/// Remembers which plan session was ticked off (key = `PlanSession.id`).
@Model
final class SessionDone {
    var key: String = ""
    var date: Date = Date()

    init(key: String) {
        self.key = key
        self.date = Date()
    }
}

/// Splits the route into separate lines at pauses.
func segments(of points: [RoutePoint]) -> [[CLLocationCoordinate2D]] {
    var result: [[CLLocationCoordinate2D]] = []
    var current: [CLLocationCoordinate2D] = []
    var seg = points.first?.seg ?? 0
    for p in points {
        if p.seg != seg {
            if current.count > 1 { result.append(current) }
            current = []
            seg = p.seg
        }
        current.append(CLLocationCoordinate2D(latitude: p.lat, longitude: p.lon))
    }
    if current.count > 1 { result.append(current) }
    return result
}

enum Fmt {
    static func duration(_ t: TimeInterval) -> String {
        let s = max(0, Int(t.rounded()))
        let h = s / 3600
        let m = (s % 3600) / 60
        let sec = s % 60
        return h > 0
            ? String(format: "%d:%02d:%02d", h, m, sec)
            : String(format: "%02d:%02d", m, sec)
    }

    static func pace(_ p: Double?) -> String {
        guard let p, p.isFinite, p > 0, p < 1800 else { return "–:––" }
        let s = Int(p.rounded())
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    static func km(_ meters: Double) -> String {
        (meters / 1000).formatted(.number.precision(.fractionLength(2)))
    }

    static func spoken(_ t: TimeInterval) -> String {
        let s = max(0, Int(t.rounded()))
        let h = s / 3600
        let m = (s % 3600) / 60
        let sec = s % 60
        var parts: [String] = []
        if h > 0 { parts.append(h == 1 ? "1 Stunde" : "\(h) Stunden") }
        parts.append(m == 1 ? "1 Minute" : "\(m) Minuten")
        parts.append("\(sec) Sekunden")
        return parts.joined(separator: " ")
    }

    static func spokenPace(_ p: Double) -> String {
        let s = max(0, Int(p.rounded()))
        return "\(s / 60) Minuten \(s % 60)"
    }
}
