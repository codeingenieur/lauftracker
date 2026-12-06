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
    init(
        _ title: String, _ category: ExerciseCategory, _ isBuiltIn: Bool = true, _ sortIndex: Int = 0,
        _ level: Int = 1, _ replacesTitle: String = ""
    ) {
        self.title = title
        self.category = category
        self.isBuiltIn = isBuiltIn
        self.sortIndex = sortIndex
        self.level = level
        self.replacesTitle = replacesTitle
    }
}
