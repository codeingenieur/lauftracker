import Foundation

#if canImport(FoundationModels)
    import FoundationModels
#endif

// MARK: - Import source and candidates

/// Text to pull exercises from, plus where it came from: a shared post (link, caption, screenshots)
/// or screenshots picked in the app.
struct ImportSource: Identifiable {
    let id = UUID()
    /// OCR text and/or caption.
    var text: String
    var url: String = ""
    /// Title of the post (or a fallback) – used when only the link is saved.
    var title: String = "Neue Übung"
    var category: ExerciseCategory = .core
    var note: String = ""

    /// A shared post is worth analyzing if it brought screenshot text or a real caption, not just a link.
    init?(share: PendingShare) {
        let caption = share.note.trimmingCharacters(in: .whitespacesAndNewlines)
        let looksLikeCaption = caption.contains("\n") || caption.count >= 80
        let screenshotText = share.recognizedText ?? ""
        guard !screenshotText.isEmpty || looksLikeCaption else { return nil }
        text = [screenshotText, looksLikeCaption ? caption : ""].filter { !$0.isEmpty }.joined(separator: "\n\n")
        url = share.url
        title = share.title
        category = ExerciseCategory(rawValue: share.category) ?? .core
        note = share.note
    }

    init(text: String) {
        self.text = text
    }
}

/// One exercise found in the text, before the user accepts it.
struct ExerciseCandidate: Identifiable {
    let id = UUID()
    var title: String
    var category: ExerciseCategory
    var dosage: String = ""
    var details: String = ""
    /// Why it doesn't fit the user's setup (weights, jumps …); such candidates start unticked.
    var conflict: String?
    var isSelected = true
}

/// The candidates plus how they were found, so the UI can be honest about the quality.
struct ExtractionResult {
    var candidates: [ExerciseCandidate]
    var usedAppleIntelligence: Bool
    /// Why the simple keyword fallback was used, if it was.
    var fallbackReason: String?
}

// MARK: - Extraction

/// Turns free text from a fitness post into individual exercises.
/// Prefers Apple's on-device language model (no server, no cost); without Apple Intelligence it falls back
/// to a line-based heuristic that catches lists like "1. Plank 3 × 30 s".
enum ExerciseExtractor {
    /// The on-device model has a 4k-token context; this leaves room for instructions and the answer.
    private static let maxInputCharacters = 3500

    static func extract(from text: String) async -> ExtractionResult {
        var fallbackReason = "Apple Intelligence braucht iOS 26 – einfache Erkennung genutzt."
        #if canImport(FoundationModels)
            if #available(iOS 26.0, *) {
                switch await extractWithLanguageModel(from: text) {
                case .success(let candidates):
                    return ExtractionResult(candidates: candidates, usedAppleIntelligence: true, fallbackReason: nil)
                case .failure(let reason):
                    fallbackReason = reason.message
                }
            }
        #endif
        return ExtractionResult(
            candidates: keywordCandidates(in: text), usedAppleIntelligence: false, fallbackReason: fallbackReason)
    }

    // MARK: Rules of the user's setup

    /// The user has no weights and doesn't want jumps (see docs/TRAINING_KNOWLEDGE.md).
    static func conflict(in text: String) -> String? {
        var lowered = text.lowercased()
        for bodyweight in ["körpergewicht", "eigengewicht", "bodyweight", "body weight"] {
            lowered = lowered.replacingOccurrences(of: bodyweight, with: "")
        }
        let equipment = [
            "hantel", "dumbbell", "kettlebell", "barbell", "gewicht", "weight", "maschine", "machine",
            "widerstandsband", "miniband", "mini band", "resistance band", "theraband", "loop band",
        ]
        if equipment.contains(where: { lowered.contains($0) }) { return "Braucht Gewichte oder Geräte" }
        let jumps = ["jump", "sprung", "spring", "hüpf", "burpee", "skipping", "hops", "seilspring"]
        if jumps.contains(where: { lowered.contains($0) }) { return "Enthält Sprünge" }
        return nil
    }

    /// "3x10" and "3 X 10" become "3 × 10", like the built-in exercises.
    static func normalizedDosage(_ dosage: String) -> String {
        dosage.replacing(#/(\d+)\s*[x×X]\s*(\d+)/#) { match in "\(match.output.1) × \(match.output.2)" }
            .trimmingCharacters(in: .whitespaces)
    }

    // MARK: Keyword fallback

    /// "3 x 12", "3×30s", "2x10 reps" …
    private static let setsPattern =
        #/(?i)\d+\s*[x×]\s*\d+\s*(s|sek|sec|reps?|wdh|min)?\b(\s*(je|pro) seite|\s*(each|per) side)?/#
    /// "45 sek", "10 reps", "2 min" …
    private static let amountPattern = #/(?i)\d+\s*(s|sek|sec|sekunden|seconds|reps?|wdh|wiederholungen|min|minuten)\b/#
    /// Leading list markers: YouTube chapter times "2:10", "1.", "2)", "-", "•", "▪️", "➡️" …
    private static let listMarker = #/^\s*(\d{1,2}:\d{2}(:\d{2})?|\d{1,2}\s*[.):]|[-–•*▪︎▪️➡️👉✅🔹🔸])\s*/#
    /// Chapter titles that are not exercises.
    private static let nonExercises: Set<String> = ["intro", "outro", "einleitung", "warm up", "cool down", "fazit"]

    static func keywordCandidates(in text: String) -> [ExerciseCandidate] {
        var seen = Set<String>()
        var candidates: [ExerciseCandidate] = []
        for rawLine in text.split(whereSeparator: \.isNewline) {
            var line = String(rawLine).trimmingCharacters(in: .whitespaces)
            let hadMarker = line.firstMatch(of: listMarker) != nil
            line = line.replacing(listMarker, with: "")
            let dosageMatch = line.firstMatch(of: setsPattern)?.output.0 ?? line.firstMatch(of: amountPattern)?.output.0
            let dosage = dosageMatch.map(String.init) ?? ""
            guard hadMarker || !dosage.isEmpty else { continue }
            let name = line.replacing(setsPattern, with: "").replacing(amountPattern, with: "")
                .replacing(#/\((\s*(each|per) side|\s*je seite|\s*optional)?\s*\)/#.ignoresCase(), with: "")
                .trimmingCharacters(in: CharacterSet(charactersIn: " -–:|,·").union(.whitespaces))
            let words = name.split(separator: " ").count
            guard (3...50).contains(name.count), (1...6).contains(words),
                name.contains(where: \.isLetter),
                !name.hasPrefix("#"), !name.hasPrefix("@"), !name.lowercased().contains("http"),
                !nonExercises.contains(name.lowercased()),
                seen.insert(name.lowercased()).inserted
            else { continue }
            candidates.append(
                ExerciseCandidate(
                    title: name,
                    category: ExerciseCategory(rawValue: SharedStore.guessCategory(from: name)) ?? .core,
                    dosage: normalizedDosage(dosage),
                    conflict: conflict(in: name)))
            if candidates.count == 15 { break }
        }
        return candidates.map { candidate in
            var candidate = candidate
            candidate.isSelected = candidate.conflict == nil
            return candidate
        }
    }
}

// MARK: - Apple Intelligence

#if canImport(FoundationModels)
    /// Why the language model couldn't be used – shown to the user, so in German.
    struct ExtractionFailure: Error {
        var message: String
    }

    @available(iOS 26.0, *)
    @Generable(description: "The workout exercises named in the text of a fitness post")
    struct GeneratedExerciseList {
        @Guide(
            description: "Every distinct exercise in the order it appears. Empty if the text names no exercise.",
            .maximumCount(15))
        var exercises: [GeneratedExercise]
    }

    @available(iOS 26.0, *)
    @Generable
    struct GeneratedExercise {
        @Guide(description: "The exercise name exactly as written in the text")
        var originalName: String

        @Guide(
            description:
                "Short exercise name in German, e.g. 'Seitstütz' for side plank, 'Beckenheben' for glute "
                + "bridge, 'Vierfüßlerstand' for bird dog. Keep the English name only if German has none, "
                + "e.g. 'Dead Bug'.")
        var name: String

        @Guide(
            description:
                "core = abs and trunk, stabi = leg and hip strength or balance, dehnen = holding a stretch, "
                + "mobility = moving through range of motion, faszien = foam roller",
            .anyOf(["core", "stabi", "dehnen", "mobility", "faszien"]))
        var category: String

        @Guide(
            description:
                "Sets, reps or time as given in the text, written like '3 × 12', '3 × 30 s' or "
                + "'2 × 10 je Seite'. Empty if the text gives none.")
        var dosage: String

        @Guide(
            description:
                "One or two short German sentences on how to do it, using only what the text says. "
                + "Empty if the text says nothing about it.")
        var instructions: String

        @Guide(
            description:
                "true if the exercise needs dumbbells, kettlebells, a barbell, a machine, a resistance band "
                + "or a jump rope, or if it involves jumping")
        var needsEquipmentOrJumps: Bool
    }

    extension ExerciseExtractor {
        @available(iOS 26.0, *)
        fileprivate static func extractWithLanguageModel(
            from text: String
        ) async -> Result<[ExerciseCandidate], ExtractionFailure> {
            let model = SystemLanguageModel.default
            switch model.availability {
            case .available:
                break
            case .unavailable(.deviceNotEligible):
                return .failure(ExtractionFailure(message: "Dieses iPhone kann kein Apple Intelligence."))
            case .unavailable(.appleIntelligenceNotEnabled):
                return .failure(
                    ExtractionFailure(
                        message: "Apple Intelligence ist aus (Einstellungen → Apple Intelligence & Siri)."))
            case .unavailable(.modelNotReady):
                return .failure(ExtractionFailure(message: "Apple Intelligence lädt noch – später nochmal probieren."))
            default:
                return .failure(ExtractionFailure(message: "Apple Intelligence ist gerade nicht verfügbar."))
            }

            let session = LanguageModelSession(
                model: model,
                instructions: """
                    You read text that was recognized in screenshots of Instagram or YouTube fitness posts, \
                    or copied from their captions, and list the exercises it describes.
                    The text is noisy: usernames, like counts, comments, hashtags, buttons and ads are not \
                    exercises – ignore them. Never invent exercises that are not in the text.
                    Always answer in German, even when the text is English: translate the instructions, \
                    and write "je Seite" when an exercise is done per side.
                    """)
            let prompt = "Text from the post:\n\n" + String(text.prefix(maxInputCharacters))
            do {
                let response = try await session.respond(
                    to: prompt, generating: GeneratedExerciseList.self,
                    options: GenerationOptions(samplingMode: .greedy))
                return .success(response.content.exercises.compactMap(candidate(from:)))
            } catch {
                return .failure(
                    ExtractionFailure(message: "Apple Intelligence kam mit dem Text nicht klar – einfache Erkennung."))
            }
        }

        @available(iOS 26.0, *)
        private static func candidate(from generated: GeneratedExercise) -> ExerciseCandidate? {
            let name = generated.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { return nil }
            // The keyword check backs up the model's own flag, which small models sometimes miss.
            // Translations by the small model can drift (hip flexor → "Oberschenkelbeuger"), so keep the original.
            let original = generated.originalName.trimmingCharacters(in: .whitespacesAndNewlines)
            let instructions = generated.instructions.trimmingCharacters(in: .whitespacesAndNewlines)
            let details =
                original.isEmpty || original.lowercased() == name.lowercased()
                ? instructions
                : ([instructions, "Im Original: „\(original)“"].filter { !$0.isEmpty }.joined(separator: "\n"))
            let conflict =
                conflict(in: name + " " + original + " " + instructions)
                ?? (generated.needsEquipmentOrJumps ? "Braucht Geräte oder enthält Sprünge" : nil)
            return ExerciseCandidate(
                title: name,
                category: ExerciseCategory(rawValue: generated.category) ?? .core,
                dosage: normalizedDosage(generated.dosage),
                details: details,
                conflict: conflict,
                isSelected: conflict == nil)
        }
    }
#endif
