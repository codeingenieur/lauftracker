import CoreGraphics
import UIKit
import Vision

/// On-device text recognition (OCR) for screenshots of exercise posts.
/// Used by the share extension (shared screenshots) and the app (screenshots picked from Photos);
/// the image never leaves the phone.
enum TextRecognizer {
    /// The text in an image, one recognized line per line, in Vision's reading order.
    static func text(in image: CGImage) async throws -> String {
        try await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["de-DE", "en-US"]
            request.usesLanguageCorrection = true
            try VNImageRequestHandler(cgImage: image).perform([request])
            let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
            return lines.joined(separator: "\n")
        }.value
    }

    /// The text of several images (e.g. a few screenshots of one post), separated by blank lines.
    /// Images that can't be decoded or read are skipped.
    static func text(inImageData images: [Data]) async -> String {
        var texts: [String] = []
        for data in images {
            guard let image = UIImage(data: data)?.cgImage,
                let text = try? await text(in: image),
                !text.isEmpty
            else { continue }
            texts.append(text)
        }
        return texts.joined(separator: "\n\n")
    }
}
