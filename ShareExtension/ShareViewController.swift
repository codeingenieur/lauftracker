import LinkPresentation
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Share extension: Instagram, YouTube & co. → Share → LaufTracker.
/// Accepts links, captions and screenshots. Screenshots are read with on-device OCR right here so only text
/// goes into the app group; the app turns that text into individual exercises on its next launch.
final class ShareViewController: UIViewController {
    private let model = ShareModel()

    override func viewDidLoad() {
        super.viewDidLoad()
        let form = ShareFormView(
            model: model,
            onSave: { [weak self] in self?.save() },
            onCancel: { [weak self] in self?.cancel() })
        let host = UIHostingController(rootView: form)
        addChild(host)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        host.didMove(toParent: self)

        let items = extensionContext?.inputItems as? [NSExtensionItem] ?? []
        Task { await model.load(from: items) }
    }

    private func save() {
        SharedStore.append(
            PendingShare(
                url: model.url,
                title: model.title.trimmingCharacters(in: .whitespacesAndNewlines),
                category: model.category,
                note: model.note,
                recognizedText: model.recognizedText.isEmpty ? nil : model.recognizedText))
        extensionContext?.completeRequest(returningItems: nil)
    }

    private func cancel() {
        extensionContext?.cancelRequest(withError: NSError(domain: "de.tobias.lauftracker.share", code: 0))
    }
}

@MainActor
final class ShareModel: ObservableObject {
    @Published var url = ""
    @Published var title = ""
    @Published var category = "core"
    @Published var note = ""
    /// OCR text of shared screenshots.
    @Published var recognizedText = ""
    @Published var imageCount = 0
    @Published var loading = true

    var canSave: Bool { !loading && !(url.isEmpty && recognizedText.isEmpty && note.isEmpty) }

    func load(from items: [NSExtensionItem]) async {
        var sharedText = ""
        var images: [Data] = []
        for item in items {
            if let text = item.attributedContentText?.string, !text.isEmpty, sharedText.isEmpty {
                sharedText = text
            }
            for provider in item.attachments ?? [] {
                if url.isEmpty, provider.hasItemConformingToTypeIdentifier(UTType.url.identifier),
                    let loaded = try? await provider.loadItem(forTypeIdentifier: UTType.url.identifier),
                    let link = loaded as? URL
                {
                    url = link.absoluteString
                }
                if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier),
                    let loaded = try? await provider.loadItem(forTypeIdentifier: UTType.plainText.identifier),
                    let text = loaded as? String
                {
                    if url.isEmpty, let found = Self.firstLink(in: text) { url = found }
                    if sharedText.isEmpty { sharedText = text }
                }
                if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier),
                    let data = await Self.imageData(from: provider)
                {
                    images.append(data)
                }
            }
        }
        imageCount = images.count
        recognizedText = await TextRecognizer.text(inImageData: images)

        // Shared text is often just the link itself – don't use it as a note then.
        let cleaned = sharedText.replacingOccurrences(of: url, with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleaned.isEmpty { note = cleaned }

        title = await fetchTitle() ?? fallbackTitle()
        category = SharedStore.guessCategory(from: title + " " + note + " " + recognizedText)
        loading = false
    }

    /// Photos hands over a file URL, the screenshot editor a UIImage, some apps raw data.
    private static func imageData(from provider: NSItemProvider) async -> Data? {
        guard let item = try? await provider.loadItem(forTypeIdentifier: UTType.image.identifier) else { return nil }
        switch item {
        case let data as Data: return data
        case let fileURL as URL: return try? Data(contentsOf: fileURL)
        case let image as UIImage: return image.pngData()
        default: return nil
        }
    }

    private func fetchTitle() async -> String? {
        guard let link = URL(string: url) else { return nil }
        let provider = LPMetadataProvider()
        provider.timeout = 6
        guard let metadata = try? await provider.startFetchingMetadata(for: link),
            let title = metadata.title?.trimmingCharacters(in: .whitespacesAndNewlines),
            !title.isEmpty
        else { return nil }
        // Instagram often only provides "Instagram" or "… on Instagram: …" – shorten it in that case.
        if title.lowercased() == "instagram" { return nil }
        if let range = title.range(of: " on Instagram: ") {
            return String(title[range.upperBound...]).trimmingCharacters(in: CharacterSet(charactersIn: "\"“” "))
        }
        return title.replacingOccurrences(of: " - YouTube", with: "")
    }

    private func fallbackTitle() -> String {
        let host = URL(string: url)?.host?.lowercased() ?? ""
        if host.contains("instagram") { return "Übung von Instagram" }
        if host.contains("youtu") { return "Übung von YouTube" }
        if host.contains("tiktok") { return "Übung von TikTok" }
        if !recognizedText.isEmpty { return "Übungen aus Screenshot" }
        return "Neue Übung"
    }

    private static func firstLink(in text: String) -> String? {
        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        let range = NSRange(text.startIndex..., in: text)
        return detector?.firstMatch(in: text, options: [], range: range)?.url?.absoluteString
    }
}

struct ShareFormView: View {
    @ObservedObject var model: ShareModel
    let onSave: () -> Void
    let onCancel: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("Übung") {
                    TextField("Titel", text: $model.title)
                    Picker("Kategorie", selection: $model.category) {
                        ForEach(SharedStore.categories, id: \.id) { category in
                            Text(category.title).tag(category.id)
                        }
                    }
                }
                Section {
                    TextField("Umfang, Hinweise …", text: $model.note, axis: .vertical)
                        .lineLimit(2...6)
                } header: {
                    Text("Notiz")
                } footer: {
                    Text("Skizze und Beschreibung kannst du später in der App ergänzen.")
                }
                if model.imageCount > 0 {
                    Section {
                        if model.recognizedText.isEmpty {
                            Text("Im Bild war kein Text zu erkennen.")
                                .foregroundStyle(.secondary)
                        } else {
                            Text(model.recognizedText)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .lineLimit(8)
                        }
                    } header: {
                        Text("Text aus \(model.imageCount == 1 ? "dem Screenshot" : "den Screenshots")")
                    } footer: {
                        Text("Die App liest daraus die einzelnen Übungen aus – du wählst dann, welche du übernimmst.")
                    }
                }
                Section("Link") {
                    if model.loading && model.url.isEmpty {
                        ProgressView()
                    } else if model.url.isEmpty {
                        Text(
                            model.imageCount > 0
                                ? "Kein Link – die Übungen werden ohne Quelle gespeichert."
                                : "Kein Link gefunden – bitte direkt aus der App teilen."
                        )
                        .foregroundStyle(.secondary)
                    } else {
                        Text(model.url)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
            }
            .navigationTitle("In LaufTracker sichern")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen", action: onCancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern", action: onSave)
                        .disabled(!model.canSave)
                }
            }
            .tint(.orange)
        }
    }
}
