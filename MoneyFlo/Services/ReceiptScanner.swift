import Foundation
import UIKit
import Vision

struct ReceiptScanResult {
    var text: String
    var merchant: String?
    var totalMinor: Int?
    var date: Date?
}

/// On-device receipt OCR. Text never leaves the phone.
enum ReceiptScanner {
    static func scan(imageData: Data) async -> ReceiptScanResult {
        guard let image = UIImage(data: imageData),
              let cgImage = image.cgImage else {
            return ReceiptScanResult(text: "", merchant: nil, totalMinor: nil, date: nil)
        }

        return await withCheckedContinuation { continuation in
            let request = VNRecognizeTextRequest { request, _ in
                let lines = (request.results as? [VNRecognizedTextObservation])?
                    .compactMap { $0.topCandidates(1).first?.string } ?? []
                continuation.resume(returning: result(from: lines))
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true

            let handler = VNImageRequestHandler(
                cgImage: cgImage,
                orientation: CGImagePropertyOrientation(image.imageOrientation)
            )
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    try handler.perform([request])
                } catch {
                    continuation.resume(
                        returning: ReceiptScanResult(text: "", merchant: nil, totalMinor: nil, date: nil)
                    )
                }
            }
        }
    }

    private static func result(from lines: [String]) -> ReceiptScanResult {
        let text = lines.joined(separator: "\n")
        let merchant = lines.first { line in
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.count >= 3
                && trimmed.rangeOfCharacter(from: .letters) != nil
                && !trimmed.lowercased().contains("receipt")
                && !trimmed.lowercased().contains("invoice")
        }
        return ReceiptScanResult(
            text: text,
            merchant: merchant?.trimmingCharacters(in: .whitespacesAndNewlines),
            totalMinor: total(from: lines),
            date: date(from: text)
        )
    }

    private static func total(from lines: [String]) -> Int? {
        let totalWords = ["grand total", "amount due", "balance due", "total"]
        for (index, line) in lines.enumerated() {
            let lower = line.lowercased()
            guard totalWords.contains(where: { lower.contains($0) }) else { continue }
            if let amount = MoneyChatParser.amountMinor(in: line) {
                return amount
            }
            if index + 1 < lines.count,
               let amount = MoneyChatParser.amountMinor(in: lines[index + 1]) {
                return amount
            }
        }
        return nil
    }

    private static func date(from text: String) -> Date? {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) else {
            return nil
        }
        let range = NSRange(location: 0, length: (text as NSString).length)
        let cutoff = Date().addingTimeInterval(-60 * 60 * 24 * 366)
        return detector.matches(in: text, options: [], range: range)
            .compactMap(\.date)
            .first { $0 > cutoff && $0 <= Date().addingTimeInterval(60 * 60 * 24) }
    }
}

private extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .down: self = .down
        case .left: self = .left
        case .right: self = .right
        case .upMirrored: self = .upMirrored
        case .downMirrored: self = .downMirrored
        case .leftMirrored: self = .leftMirrored
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}
