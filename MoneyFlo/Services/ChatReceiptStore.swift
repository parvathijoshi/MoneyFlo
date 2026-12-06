import UIKit

/// Receipt images are intentionally local-only. They never sync to the partner
/// or to another device; the chat message carries only the filename.
enum ChatReceiptStore {
    static func save(imageData: Data, uid: String, messageID: String) -> String? {
        guard let image = UIImage(data: imageData) else { return nil }
        let scaled = image.scaled(maxDimension: 1600)
        guard let jpeg = scaled.jpegData(compressionQuality: 0.72) else { return nil }
        let directory = directory(for: uid)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let filename = "\(messageID).jpg"
            try jpeg.write(to: directory.appendingPathComponent(filename), options: .atomic)
            return filename
        } catch {
            return nil
        }
    }

    static func image(named filename: String?, uid: String) -> UIImage? {
        guard let filename, !filename.isEmpty else { return nil }
        return UIImage(contentsOfFile: directory(for: uid).appendingPathComponent(filename).path)
    }

    static func delete(filename: String?, uid: String) {
        guard let filename, !filename.isEmpty else { return }
        try? FileManager.default.removeItem(
            at: directory(for: uid).appendingPathComponent(filename)
        )
    }

    static func deleteAll(uid: String) {
        try? FileManager.default.removeItem(at: directory(for: uid))
    }

    private static func directory(for uid: String) -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ChatReceipts", isDirectory: true)
            .appendingPathComponent(uid, isDirectory: true)
    }
}

private extension UIImage {
    func scaled(maxDimension: CGFloat) -> UIImage {
        let largest = max(size.width, size.height)
        guard largest > maxDimension else { return self }
        let scale = maxDimension / largest
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: target)
        return renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }
    }
}
