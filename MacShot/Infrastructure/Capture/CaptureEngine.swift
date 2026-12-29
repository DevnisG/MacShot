import AppKit
import Carbon
import ScreenCaptureKit

enum CaptureDelay {
    static let choices = 1...10

    static func seconds(keyCode: UInt16) -> Int? {
        switch Int(keyCode) {
        case kVK_ANSI_1, kVK_ANSI_Keypad1: 1
        case kVK_ANSI_2, kVK_ANSI_Keypad2: 2
        case kVK_ANSI_3, kVK_ANSI_Keypad3: 3
        case kVK_ANSI_4, kVK_ANSI_Keypad4: 4
        case kVK_ANSI_5, kVK_ANSI_Keypad5: 5
        case kVK_ANSI_6, kVK_ANSI_Keypad6: 6
        case kVK_ANSI_7, kVK_ANSI_Keypad7: 7
        case kVK_ANSI_8, kVK_ANSI_Keypad8: 8
        case kVK_ANSI_9, kVK_ANSI_Keypad9: 9
        case kVK_ANSI_0, kVK_ANSI_Keypad0: 10
        default: nil
        }
    }

    @MainActor
    static func wait(seconds: Int, update: (Int?) -> Void) async throws {
        guard choices.contains(seconds) else { throw CancellationError() }
        let clock = ContinuousClock()
        let deadline = clock.now + .seconds(seconds)
        do {
            for remaining in (1...seconds).reversed() {
                try Task.checkCancellation()
                update(remaining)
                let next = deadline - .seconds(remaining - 1)
                try await clock.sleep(until: remaining == 1 ? next - .milliseconds(120) : next)
            }
        } catch {
            update(nil)
            throw error
        }
        update(nil)
        try await clock.sleep(until: deadline)
        try Task.checkCancellation()
    }
}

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
