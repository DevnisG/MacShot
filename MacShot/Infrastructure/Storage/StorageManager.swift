import AppKit
import ImageIO
import UniformTypeIdentifiers

enum ImageExportError: LocalizedError {
    case encoding, clipboard, rendering
    var errorDescription: String? {
        switch self {
        case .encoding: return L10n.text("No se pudo generar el PNG.")
        case .clipboard: return L10n.text("No se pudo copiar la captura al portapapeles.")
        case .rendering: return L10n.text("No se pudo renderizar la captura anotada.")
        }
    }
}

enum StorageManager {
    static var defaultDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Desktop/shortcuts", isDirectory: true)
    }
    static func ensureDirectory(_ url: URL) throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }
    static func png(_ image: CGImage) throws -> Data {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else {
            throw ImageExportError.encoding
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw ImageExportError.encoding }
        return data as Data
    }
    static func save(_ image: CGImage, to directory: URL) throws -> URL {
        try ensureDirectory(directory)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss-SSS"
        let filename = "MacShot-\(formatter.string(from: Date()))"
        let data = try png(image)
        for index in 0..<1000 {
            let suffix = index == 0 ? "" : "-\(index)"
            let url = directory.appendingPathComponent(filename + suffix + ".png")
            do {
                try data.write(to: url, options: .withoutOverwriting)
                return url
            } catch let error as NSError
                where error.domain == NSCocoaErrorDomain && error.code == NSFileWriteFileExistsError
            {
                continue
            }
        }
        let url = directory.appendingPathComponent(filename + "-" + UUID().uuidString + ".png")
        try data.write(to: url, options: .withoutOverwriting)
        return url
    }
}
