import PhotosUI
import SwiftData
import SwiftUI

struct ExercisesView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: [SortDescriptor(\Exercise.sortIndex), SortDescriptor(\Exercise.createdAt)])
    private var exercises: [Exercise]
    @State private var adding = false
    @State private var pickedScreenshots: [PhotosPickerItem] = []
    @State private var readingScreenshots = false
    @State private var screenshotImport: ImportSource?

    var body: some View {
        NavigationStack {
            List {
                if !exercises.contains(where: { !$0.isBuiltIn }) {
                    Section { ShareHint() }
                }
                ForEach(ExerciseCategory.allCases) { category in
                    let items = exercises.filter { $0.category == category }
                    if !items.isEmpty {
                        Section(category.title) {
                            ForEach(items) { exercise in
                                NavigationLink {
                                    ExerciseDetailView(exercise: exercise)
                                } label: {
                                    ExerciseRow(exercise: exercise)
                                }
                            }
                            .onDelete { offsets in
                                for index in offsets { context.delete(items[index]) }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Übungen")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            adding = true
                        } label: {
                            Label("Neue Übung", systemImage: "square.and.pencil")
                        }
                        PhotosPicker(selection: $pickedScreenshots, maxSelectionCount: 5, matching: .images) {
                            Label("Aus Screenshots auslesen", systemImage: "text.viewfinder")
                        }
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Übung hinzufügen")
                }
            }
            .overlay {
                if readingScreenshots {
                    ProgressView("Lese Screenshots …")
                        .padding()
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                }
            }
            .sheet(isPresented: $adding) {
                ExerciseEditView(exercise: nil)
            }
            .sheet(item: $screenshotImport) { source in
                ImportReviewView(source: source)
            }
            .onChange(of: pickedScreenshots) { _, items in
                guard !items.isEmpty else { return }
                Task { await readScreenshots(items) }
            }
        }
    }

    /// OCR on the picked screenshots, then the review sheet.
    private func readScreenshots(_ items: [PhotosPickerItem]) async {
        readingScreenshots = true
        var images: [Data] = []
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self) { images.append(data) }
        }
        let text = await TextRecognizer.text(inImageData: images)
        readingScreenshots = false
        pickedScreenshots = []
        screenshotImport = ImportSource(text: text)
    }
}

struct ShareHint: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Übungen aus Instagram & YouTube übernehmen", systemImage: "square.and.arrow.down")
                .font(.headline)
            Text(
                "1. Beim Beitrag oder Video auf **Teilen** tippen.\n2. **LaufTracker** wählen – beim ersten Mal ganz rechts unter „Mehr“ aktivieren.\n3. **Sichern** – die Übung erscheint hier mit Link zum Original.\n\n**Einzelne Übungen auslesen:** Mach einen Screenshot, auf dem die Übungsnamen zu sehen sind (Reel oder Beschreibung), und teile ihn an LaufTracker – oder tippe oben auf **+** → „Aus Screenshots auslesen“. Die App erkennt die Übungen und du hakst an, welche du übernimmst."
            )
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}

struct ExerciseRow: View {
    let exercise: Exercise

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let sketch = exercise.sketch {
                    ExerciseSketchView(kind: sketch, showsEnd: false)
                } else {
                    Image(systemName: exercise.category.icon)
                        .font(.title2)
                        .foregroundStyle(.orange)
                }
            }
            .frame(width: 56, height: 40)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(exercise.title).font(.body)
                    if exercise.isNew {
                        Text("Neu")
                            .font(.caption2.bold())
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Color.orange, in: Capsule())
                            .foregroundStyle(.white)
                    }
                }
                HStack(spacing: 6) {
                    if !exercise.dosage.isEmpty { Text(exercise.dosage) }
                    if let source = exercise.sourceName {
                        Label(source, systemImage: "link").labelStyle(.titleAndIcon)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
    }
}

struct ExerciseDetailView: View {
    let exercise: Exercise
    @State private var editing = false

    var body: some View {
        List {
            Section {
                if let sketch = exercise.sketch {
                    ExerciseSketchView(kind: sketch)
                        .frame(height: 150)
                        .listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))
                } else {
                    ContentUnavailableView(
                        "Keine Skizze", systemImage: exercise.category.icon,
                        description: Text("Unter „Bearbeiten“ kannst du eine passende Skizze auswählen."))
                }
            }
            Section {
                LabeledContent("Kategorie", value: exercise.category.title)
                if !exercise.dosage.isEmpty {
                    LabeledContent("Umfang", value: exercise.dosage)
                }
                if exercise.level >= 2 {
                    LabeledContent(
                        "Stufe",
                        value: exercise.replacesTitle.isEmpty
                            ? "Fortgeschritten (ab Woche 5)"
                            : "Ab Woche 5 statt „\(exercise.replacesTitle)“")
                }
            }
            if !exercise.details.isEmpty {
                Section("Ausführung") {
                    Text(exercise.details)
                }
            }
            if let url = exercise.sourceURL {
                Section("Original") {
                    Link(destination: url) {
                        Label("Auf \(exercise.sourceName ?? "der Website") ansehen", systemImage: "play.rectangle")
                    }
                }
            }
        }
        .navigationTitle(exercise.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("Bearbeiten") { editing = true }
        }
        .sheet(isPresented: $editing) {
            ExerciseEditView(exercise: exercise)
        }
        .onAppear {
            if exercise.isNew { exercise.isNew = false }
        }
    }
}

struct ExerciseEditView: View {
    let exercise: Exercise?
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var title: String
    @State private var category: ExerciseCategory
    @State private var dosage: String
    @State private var details: String
    @State private var sketch: SketchKind?
    @State private var link: String

    init(exercise: Exercise?) {
        self.exercise = exercise
        _title = State(initialValue: exercise?.title ?? "")
        _category = State(initialValue: exercise?.category ?? .core)
        _dosage = State(initialValue: exercise?.dosage ?? "")
        _details = State(initialValue: exercise?.details ?? "")
        _sketch = State(initialValue: exercise?.sketch)
        _link = State(initialValue: exercise?.sourceURLString ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Übung") {
                    TextField("Titel", text: $title)
                    Picker("Kategorie", selection: $category) {
                        ForEach(ExerciseCategory.allCases) { Text($0.title).tag($0) }
                    }
                    TextField("Umfang, z. B. 3 × 30 s", text: $dosage)
                }
                Section("Ausführung") {
                    TextField("Wie geht die Übung? Worauf achten?", text: $details, axis: .vertical)
                        .lineLimit(3...8)
                }
                Section("Skizze") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 10)], spacing: 10) {
                        sketchCell(nil)
                        ForEach(SketchKind.allCases) { kind in
                            sketchCell(kind)
                        }
                    }
                    .padding(.vertical, 4)
                }
                Section("Link zum Original") {
                    TextField("https://…", text: $link)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
            }
            .navigationTitle(exercise == nil ? "Neue Übung" : "Bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") { save() }
                        .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onChange(of: title) { _, newTitle in
                if sketch == nil, exercise == nil { sketch = SketchKind.suggest(for: newTitle) }
            }
        }
    }

    private func sketchCell(_ kind: SketchKind?) -> some View {
        let selected = sketch == kind
        return Button {
            sketch = kind
        } label: {
            VStack(spacing: 4) {
                Group {
                    if let kind {
                        ExerciseSketchView(kind: kind, showsEnd: false)
                    } else {
                        Image(systemName: "nosign")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(height: 44)
                Text(kind?.title ?? "Keine")
                    .font(.caption2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(6)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(selected ? Color.orange : Color.secondary.opacity(0.3), lineWidth: selected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func save() {
        let cleanTitle = title.trimmingCharacters(in: .whitespaces)
        let cleanLink = link.trimmingCharacters(in: .whitespaces)
        if let exercise {
            exercise.title = cleanTitle
            exercise.category = category
            exercise.dosage = dosage
            exercise.details = details
            exercise.sketch = sketch
            exercise.sourceURLString = cleanLink
        } else {
            context.insert(
                Exercise(
                    title: cleanTitle, category: category, dosage: dosage, details: details,
                    sketch: sketch, sourceURL: cleanLink))
        }
        try? context.save()
        dismiss()
    }
}
