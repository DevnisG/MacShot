import AppKit
import ScreenCaptureKit

enum CaptureFailure: LocalizedError {
    case noDisplay, invalidRegion
    var errorDescription: String? {
        switch self {
        case .noDisplay: return L10n.text("El monitor seleccionado ya no está disponible.")
        case .invalidRegion: return L10n.text("Selecciona una región más grande.")
        }
    }
}

@MainActor
enum CaptureEngine {
    static func screenAtPointer() -> NSScreen? {
        NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main ?? NSScreen.screens.first
    }

    static func quartzRect(_ rect: CGRect, primaryTop: CGFloat) -> CGRect {
        CGRect(x: rect.minX, y: primaryTop - rect.maxY, width: rect.width, height: rect.height)
    }

    static func capture(region: CGRect) async throws -> CGImage {
        let screens = NSScreen.screens
        let region = region.standardized
        guard region.width >= 2, region.height >= 2 else { throw CaptureFailure.invalidRegion }
        let intersecting = screens.filter {
            let overlap = $0.frame.intersection(region)
            return !overlap.isNull && overlap.width > 0 && overlap.height > 0
        }
        guard let first = intersecting.first else { throw CaptureFailure.noDisplay }
        if intersecting.count > 1 {

            let primaryTop = screens.first?.frame.maxY ?? 0
            return try await SCScreenshotManager.captureImage(in: quartzRect(region, primaryTop: primaryTop))
        }
        guard let displayID = first.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
        else {
            throw CaptureFailure.noDisplay
        }
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard let display = content.displays.first(where: { $0.displayID == displayID }) else {
            throw CaptureFailure.noDisplay
        }
        let filter = SCContentFilter(display: display, excludingWindows: [])
        let scale = CGFloat(filter.pointPixelScale)
        let selected = region.intersection(first.frame)
        let local = CGRect(
            x: selected.minX - first.frame.minX,
            y: first.frame.maxY - selected.maxY,
            width: selected.width, height: selected.height)

        let x0 = floor(local.minX * scale)
        let y0 = floor(local.minY * scale)
        let x1 = ceil(local.maxX * scale)
        let y1 = ceil(local.maxY * scale)
        let config = SCStreamConfiguration()
        config.sourceRect = CGRect(
            x: x0 / scale, y: y0 / scale,
            width: (x1 - x0) / scale, height: (y1 - y0) / scale)
        config.width = max(1, Int(x1 - x0))
        config.height = max(1, Int(y1 - y0))
        config.showsCursor = false
        config.captureResolution = .best
        return try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
    }
}
