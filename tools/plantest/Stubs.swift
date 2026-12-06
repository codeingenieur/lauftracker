// Minimal stand-ins for the SwiftData types so TrainingPlan.swift compiles without the iOS SDK (macOS/Linux).
// Fields must match `Exercise` in Models.swift.
import Foundation

enum ExerciseCategory: String, CaseIterable { case core, stabi, dehnen, mobility, faszien }
final class Exercise {
    var title: String
    var category: ExerciseCategory
    var isBuiltIn: Bool
    var sortIndex: Int
    var createdAt = Date()
    var level: Int
    var replacesTitle: String
    init(_ t: String, _ c: ExerciseCategory, _ b: Bool = true, _ s: Int = 0, _ l: Int = 1, _ r: String = "") {
        title = t
        category = c
        isBuiltIn = b
        sortIndex = s
        level = l
        replacesTitle = r
    }
}
