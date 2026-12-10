import Foundation
import UIKit

/// Хранение файлов пользователя (фото чеков, документы) в директории приложения.
/// Все пути в моделях — относительные от корня вложений (`Documents/Attachments/`).
enum AttachmentsStore {

    enum Folder: String {
        case receipts = "Receipts"
        case documents = "Documents"
    }

    // MARK: - Расположение

    private static var fileManager: FileManager { .default }

    static func rootURL() throws -> URL {
        let documentsURL = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let root = documentsURL.appendingPathComponent("Attachments", isDirectory: true)
        try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
        return root
    }

    static func folderURL(_ folder: Folder) throws -> URL {
        let url = try rootURL().appendingPathComponent(folder.rawValue, isDirectory: true)
        try fileManager.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// Абсолютный URL по относительному пути из модели.
    static func absoluteURL(for relativePath: String) -> URL? {
        guard let root = try? rootURL() else { return nil }
        return root.appendingPathComponent(relativePath)
    }

    // MARK: - Сохранение

    /// Сохранить фото чека: сжатие до ~1 МБ без потери читаемости. Возвращает относительный путь.
    static func saveReceipt(imageData: Data) throws -> String {
        guard let image = UIImage(data: imageData) else {
            throw CocoaError(.coderInvalidValue)
        }
        let compressed = compress(image: image, maxBytes: 1_000_000)
        let relativePath = try uniquePath(in: .receipts, extension: "jpg")
        let url = try folderURL(.receipts).appendingPathComponent(lastComponent(of: relativePath))
        try compressed.write(to: url)
        return relativePath
    }

    /// Скопировать импортируемый файл во вложения. Возвращает относительный путь.
    static func copyDocument(from sourceURL: URL) throws -> String {
        let ext = sourceURL.pathExtension
        let relativePath = try uniquePath(in: .documents, extension: ext.isEmpty ? nil : ext)
        let destination = try folderURL(.documents).appendingPathComponent(lastComponent(of: relativePath))
        try fileManager.copyItem(at: sourceURL, to: destination)
        return relativePath
    }

    static func fileSize(for relativePath: String) -> Int {
        guard let url = absoluteURL(for: relativePath),
              let attributes = try? fileManager.attributesOfItem(atPath: url.path),
              let size = attributes[.size] as? NSNumber else { return 0 }
        return size.intValue
    }

    // MARK: - Удаление

    static func delete(relativePath: String) {
        guard let url = absoluteURL(for: relativePath) else { return }
        try? fileManager.removeItem(at: url)
    }

    // MARK: - Внутренние helpers

    private static func uniquePath(in folder: Folder, extension ext: String?) throws -> String {
        let name = UUID().uuidString.replacingOccurrences(of: "-", with: "")
        let fileName = ext.map { "\(name).\($0)" } ?? name
        return "\(folder.rawValue)/\(fileName)"
    }

    private static func lastComponent(of relativePath: String) -> String {
        (relativePath as NSString).lastPathComponent
    }

    /// Подгонка изображения под лимит: сначала масштаб, затем качество JPEG.
    private static func compress(image: UIImage, maxBytes: Int) -> Data {
        let maxSide: CGFloat = 1600
        let scaled: UIImage
        let side = max(image.size.width, image.size.height)
        if side > maxSide {
            let factor = maxSide / side
            let newSize = CGSize(width: image.size.width * factor, height: image.size.height * factor)
            let renderer = UIGraphicsImageRenderer(size: newSize)
            scaled = renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: newSize)) }
        } else {
            scaled = image
        }
        var quality: CGFloat = 0.9
        var data = scaled.jpegData(compressionQuality: quality) ?? Data()
        while data.count > maxBytes && quality > 0.3 {
            quality -= 0.15
            if let reduced = scaled.jpegData(compressionQuality: quality) {
                data = reduced
            }
        }
        return data
    }
}
