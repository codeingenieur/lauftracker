// Minimal-Ersatz für die SwiftData-Typen, damit TrainingPlan.swift ohne iOS-SDK kompiliert (macOS/Linux).
// Felder müssen zu Exercise in Models.swift passen.
import Foundation
enum ExerciseCategory: String, CaseIterable { case core, stabi, dehnen, mobility, faszien }
final class Exercise {
    var title: String; var category: ExerciseCategory; var isBuiltIn: Bool; var sortIndex: Int; var createdAt = Date()
    var level: Int; var replacesTitle: String
    init(_ t: String, _ c: ExerciseCategory, _ b: Bool = true, _ s: Int = 0, _ l: Int = 1, _ r: String = "") { title = t; category = c; isBuiltIn = b; sortIndex = s; level = l; replacesTitle = r }
}
