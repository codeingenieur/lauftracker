import LinkPresentation
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Share extension: Instagram, YouTube & co. → Share → LaufTracker.
/// Stores link, title, category and note in the app group; the app imports them on its next launch.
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
                note: model.note))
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
    @Published var loading = true

    func load(from items: [NSExtensionItem]) async {
        var sharedText = ""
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
            }
        }

        // Shared text is often just the link itself – don't use it as a note then.
        let cleaned = sharedText.replacingOccurrences(of: url, with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleaned.isEmpty { note = cleaned }

        title = await fetchTitle() ?? fallbackTitle()
        category = Self.guessCategory(from: title + " " + note)
        loading = false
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
        return "Neue Übung"
    }

    private static func firstLink(in text: String) -> String? {
        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        let range = NSRange(text.startIndex..., in: text)
        return detector?.firstMatch(in: text, options: [], range: range)?.url?.absoluteString
    }

    private static func guessCategory(from text: String) -> String {
        let lowered = text.lowercased()
        if ["faszie", "foam", "roller", "rolle", "ausroll"].contains(where: { lowered.contains($0) }) {
            return "faszien"
        }
        if ["dehn", "stretch"].contains(where: { lowered.contains($0) }) { return "dehnen" }
        if ["mobil", "yoga", "flexib"].contains(where: { lowered.contains($0) }) { return "mobility" }
        if ["balance", "stabi", "einbein", "single leg", "squat", "lunge", "knie", "fuß", "hüfte", "hip"].contains(
            where: { lowered.contains($0) })
        {
            return "stabi"
        }
        return "core"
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
                Section("Link") {
                    if model.loading && model.url.isEmpty {
                        ProgressView()
                    } else if model.url.isEmpty {
                        Text("Kein Link gefunden – bitte direkt aus der App teilen.")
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
                        .disabled(model.url.isEmpty || model.loading)
                }
            }
            .tint(.orange)
        }
    }
}
