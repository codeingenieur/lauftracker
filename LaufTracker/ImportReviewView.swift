import SwiftData
import SwiftUI

/// Shows the exercises found in a shared post or screenshot; the user ticks, corrects and saves them.
/// Each saved exercise keeps the link to the original post as its source.
struct ImportReviewView: View {
    let source: ImportSource
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var candidates: [ExerciseCandidate] = []
    @State private var result: ExtractionResult?

    private var selectedCount: Int { candidates.filter(\.isSelected).count }

    var body: some View {
        NavigationStack {
            List {
                if result == nil {
                    Section {
                        HStack(spacing: 12) {
                            ProgressView()
                            Text("Ich lese die Übungen aus …")
                                .foregroundStyle(.secondary)
                        }
                    }
                } else if candidates.isEmpty {
                    ContentUnavailableView(
                        "Keine Übungen erkannt", systemImage: "text.viewfinder",
                        description: Text(
                            source.url.isEmpty
                                ? "Probier einen Screenshot, auf dem die Übungsnamen gut lesbar sind."
                                : "Du kannst den Beitrag trotzdem als Link speichern."))
                } else {
                    candidateSection
                }
                if !source.text.isEmpty {
                    Section {
                        DisclosureGroup("Erkannter Text") {
                            Text(source.text)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                        }
                    }
                }
            }
            .navigationTitle("Übungen übernehmen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Verwerfen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(saveLabel, action: save)
                        .disabled(result == nil || (selectedCount == 0 && source.url.isEmpty))
                }
            }
            .interactiveDismissDisabled()
            .task {
                let extracted = await ExerciseExtractor.extract(from: source.text)
                candidates = extracted.candidates
                result = extracted
            }
        }
        .tint(.orange)
    }

    private var saveLabel: String {
        if selectedCount == 0 { return "Nur Link sichern" }
        return selectedCount == 1 ? "1 übernehmen" : "\(selectedCount) übernehmen"
    }

    private var candidateSection: some View {
        Section {
            ForEach($candidates) { $candidate in
                CandidateRow(candidate: $candidate)
            }
        } header: {
            Text("Gefunden: \(candidates.count)")
        } footer: {
            if let result {
                Text(
                    result.usedAppleIntelligence
                        ? "Ausgelesen mit Apple Intelligence (auf dem iPhone). Bitte kurz prüfen – Namen und Umfang kannst du antippen und ändern."
                        : (result.fallbackReason ?? "Einfache Erkennung") + " Bitte Namen und Umfang prüfen.")
            }
        }
    }

    private func save() {
        let chosen = candidates.filter(\.isSelected)
        if chosen.isEmpty {
            // Nothing usable found: keep the post as a single linked exercise, like a plain share.
            context.insert(
                Exercise(
                    title: source.title, category: source.category, details: source.note,
                    sketch: SketchKind.suggest(for: source.title + " " + source.note),
                    sourceURL: source.url, isNew: true))
        }
        for candidate in chosen {
            let title = candidate.title.trimmingCharacters(in: .whitespacesAndNewlines)
            context.insert(
                Exercise(
                    title: title.isEmpty ? "Neue Übung" : title, category: candidate.category,
                    dosage: candidate.dosage, details: candidate.details,
                    sketch: SketchKind.suggest(for: title + " " + candidate.details),
                    sourceURL: source.url, isNew: true))
        }
        try? context.save()
        dismiss()
    }
}

/// One found exercise: tick box, editable name and dosage, category menu and a warning if it doesn't fit.
private struct CandidateRow: View {
    @Binding var candidate: ExerciseCandidate

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Button {
                candidate.isSelected.toggle()
            } label: {
                Image(systemName: candidate.isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(candidate.isSelected ? Color.orange : Color.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(candidate.isSelected ? "Abwählen" : "Auswählen")

            VStack(alignment: .leading, spacing: 4) {
                TextField("Name", text: $candidate.title)
                    .font(.body.weight(.medium))
                HStack {
                    TextField("Umfang, z. B. 3 × 12", text: $candidate.dosage)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Picker("Kategorie", selection: $candidate.category) {
                        ForEach(ExerciseCategory.allCases) { category in
                            Text(category.title).tag(category)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .fixedSize()
                }
                if !candidate.details.isEmpty {
                    Text(candidate.details)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                }
                if let conflict = candidate.conflict {
                    Label(conflict, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
        .opacity(candidate.isSelected ? 1 : 0.6)
        .padding(.vertical, 2)
    }
}
