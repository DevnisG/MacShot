import AppKit

@MainActor
enum ClipboardManager {
    static func copy(_ image: CGImage, to board: NSPasteboard = .general) throws {
        let data = try StorageManager.png(image)
        board.clearContents()
        guard board.setData(data, forType: .png) else { throw ImageExportError.clipboard }
    }
}
