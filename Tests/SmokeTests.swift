import AppKit
import ImageIO

@main
struct SmokeTests {
    @MainActor static func main() async throws {
        var checks = 0
        func check(_ condition: @autoclosure () -> Bool, _ message: String) {
            guard condition() else { fatalError("FAILED: " + message) }
            checks += 1
            print("PASS: " + message)
        }
        let width = 160
        let height = 120
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
        var pixels = [UInt8](repeating: 255, count: width * height * 4)
        for y in 0..<height {
            for x in 0..<width {
                let i = (y * width + x) * 4
                pixels[i] = y < height / 2 ? 10 : 100
                pixels[i + 1] = x < width / 2 ? 20 : 150
                pixels[i + 2] = 210
            }
        }
        let source = CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
            bytesPerRow: width * 4, space: colorSpace,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: CGDataProvider(data: Data(pixels) as CFData)!,
            decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
        let model = EditorModel(image: source)
        check(model.imageSize == CGSize(width: width, height: height), "native image dimensions")
        let unchanged = try AnnotationRenderer.render(source, annotations: [])
        check(unchanged === source, "unmodified export reuses the original CGImage")
        let red = NSColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)
        let green = NSColor(srgbRed: 0, green: 1, blue: 0, alpha: 1)
        let arrow = Annotation(
            kind: .arrow(start: CGPoint(x: 18, y: 18), end: CGPoint(x: 105, y: 18)), color: red, size: 5)
        let text = Annotation(kind: .text(origin: CGPoint(x: 18, y: 65), value: "ABC"), color: green, size: 28)
        model.add(arrow)
        model.add(text)
        check(model.annotations.count == 2 && model.canUndo, "add editable arrow and text")
        check(arrow.contains(CGPoint(x: 60, y: 18), tolerance: 2), "arrow hit testing")
        check(!arrow.contains(CGPoint(x: 60, y: 90), tolerance: 2), "arrow rejects distant point")
        check(text.contains(CGPoint(x: 22, y: 70), tolerance: 2), "text hit testing")
        model.select(arrow.id)
        model.replace(arrow.moved(dx: 7, dy: 12))
        if case .arrow(let start, let end) = model.annotations[0].kind {
            check(start == CGPoint(x: 25, y: 30) && end == CGPoint(x: 112, y: 30), "move annotation in image pixels")
        } else {
            fatalError("arrow changed type")
        }
        model.undo()
        check(model.canRedo && model.annotations[0].id == arrow.id, "undo movement")
        model.redo()
        model.undo()
        model.deleteSelected()
        check(model.annotations.count == 1, "delete selected annotation")
        model.undo()
        check(model.annotations.count == 2, "undo deletion")
        model.setColor(.white)
        model.undo()

        let direct = EditorModel(image: source)
        direct.choose(.arrow)
        direct.add(arrow)
        check(direct.tool == .select && direct.selectedID == arrow.id, "new arrow is ready for direct editing")
        let rotated = arrow.resized(.end, dx: 100, dy: 40, within: direct.imageSize)
        if case .arrow(let a, let b) = rotated.kind {
            check(
                a == CGPoint(x: 18, y: 18) && b == CGPoint(x: 160, y: 58),
                "end handle keeps the start fixed and stays on canvas")
        }
        let reverse = rotated.resized(.start, dx: -22, dy: 25, within: direct.imageSize)
        if case .arrow(let a, let b) = reverse.kind {
            check(a == CGPoint(x: 0, y: 43) && b == CGPoint(x: 160, y: 58), "start handle keeps the end fixed")
        }
        direct.replace(reverse)
        direct.undo()
        check(direct.selected?.bounds == arrow.bounds, "undo arrow handle drag")
        direct.redo()
        check(direct.selected?.bounds == reverse.bounds, "redo arrow handle drag")
        direct.choose(.text)
        direct.add(text)
        let resized = text.resized(.corner, dx: 14, dy: 10, within: direct.imageSize)
        direct.replace(resized)
        check(
            direct.tool == .select && direct.textSize > text.size && resized.bounds.origin == text.bounds.origin,
            "corner resizes text from its origin")
        direct.undo()
        check(direct.textSize == text.size && direct.selectedID == text.id, "undo text resize with selection")
        direct.redo()
        check(direct.textSize == resized.size, "redo text resize synchronizes slider")
        let sizing = EditorModel(image: source)
        sizing.add(arrow)
        sizing.adjustSize(true)
        sizing.setSize(7)
        sizing.setSize(9)
        sizing.setSize(11)
        sizing.adjustSize(false)
        sizing.undo()
        check(sizing.selected?.size == arrow.size && sizing.arrowSize == arrow.size, "one undo restores a slider drag")
        sizing.redo()
        check(sizing.selected?.size == 11, "one redo restores the final slider value")
        sizing.add(text)
        sizing.setSize(34)
        sizing.undo()
        check(sizing.selected?.size == text.size && sizing.arrowSize == 11, "text and arrow sizes remain independent")
        let clamped = text.moved(dx: 200, dy: 500).confined(to: sizing.imageSize)
        check(
            clamped.bounds.maxX <= sizing.imageSize.width && clamped.bounds.maxY <= sizing.imageSize.height,
            "text near the lower right stays visible")
        let shifted = arrow.moved(dx: -500, dy: -500).confined(to: sizing.imageSize)
        if case .arrow(let start, let end) = shifted.kind {
            check(start == .zero && end == CGPoint(x: 87, y: 0), "moving to the edge preserves arrow length")
        } else {
            fatalError("arrow changed type")
        }

        let rendered = try AnnotationRenderer.render(source, annotations: [arrow, text])
        check(rendered.width == width && rendered.height == height, "annotated export retains source pixel dimensions")
        let ctx = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(rendered, in: CGRect(x: 0, y: 0, width: width, height: height))
        let bytes = ctx.data!.assumingMemoryBound(to: UInt8.self)
        func rgb(_ x: Int, _ y: Int) -> [UInt8] {
            let i = (y * width + x) * 4
            return [bytes[i], bytes[i + 1], bytes[i + 2]]
        }
        check(
            rgb(1, 1) == [10, 20, 210] && rgb(158, 118) == [100, 150, 210],
            "original orientation and corner colors preserved")
        let arrowPixel = rgb(50, 18)
        check(
            arrowPixel[0] > 220 && arrowPixel[1] < 40 && arrowPixel[2] < 40,
            "arrow rendered at top-left image coordinates")
        var textPixels = 0
        for y in 65..<105 {
            for x in 18..<90 {
                let c = rgb(x, y)
                if c[1] > 220 && c[0] < 45 && c[2] < 45 { textPixels += 1 }
            }
        }
        check(textPixels > 30, "text rendered at expected location")
        let composition = EditorModel(image: source)
        composition.add(text)
        composition.toggleStyle(\.bold)
        composition.toggleStyle(\.shadow)
        check(
            composition.selected?.style == TextStyle(bold: true, shadow: true), "independent bold and shadow settings")
        composition.undo()
        check(composition.textStyle.bold && !composition.textStyle.shadow, "undo restores the previous text style")
        composition.redo()
        let emoji = Annotation(
            kind: .text(origin: .zero, value: "🎯"), color: red, size: 32, style: composition.textStyle)
        let decorated = try AnnotationRenderer.render(source, annotations: [emoji])
        ctx.draw(decorated, in: CGRect(x: 0, y: 0, width: width, height: height))
        check(
            (0..<40).contains { y in (0..<40).contains { x in rgb(x, y)[0] > 200 } }, "emoji pixels in annotated export"
        )
        composition.addPhoto(source)
        let photo = composition.selected!
        check(photo.isPhoto && photo.bounds.midX == 80 && photo.bounds.midY == 60, "photo starts centered")
        composition.setSize(40)
        check(
            composition.selected?.bounds.size == CGSize(width: 40, height: 30), "resizing photo preserves aspect ratio")
        let placed = composition.selected!.moved(
            dx: 5 - composition.selected!.bounds.minX, dy: 5 - composition.selected!.bounds.minY)
        composition.replace(placed)
        let layered = try AnnotationRenderer.render(composition.image, annotations: composition.annotations)
        ctx.draw(layered, in: CGRect(x: 0, y: 0, width: width, height: height))
        check(
            rgb(8, 8) == [10, 20, 210] && rgb(40, 30) == [100, 150, 210],
            "photo orientation, scale and position match the canvas")
        composition.crop(to: CGRect(x: 3, y: 4, width: 60, height: 42))
        check(
            composition.imageSize == CGSize(width: 60, height: 42) && composition.annotations.count == 1,
            "crop excludes items outside the frame")
        check(
            composition.annotations[0].bounds.origin == CGPoint(x: 2, y: 1),
            "crop shifts remaining layers in native pixels")
        let cropped = try AnnotationRenderer.render(composition.image, annotations: composition.annotations)
        check(cropped.width == 60 && cropped.height == 42, "export uses cropped size")
        composition.undo()
        check(
            composition.image === source && composition.annotations.count == 2
                && composition.annotations[0].style.shadow, "undo crop restores original image and editable layers")
        composition.redo()
        check(
            composition.image.width == 60 && composition.annotations[0].id == photo.id,
            "redo crop retains photo identity")
        composition.crop(to: CGRect(x: 100, y: 100, width: 2, height: 2))
        check(composition.image.width == 60, "out-of-bounds crop ignored")
        let png = try StorageManager.png(rendered)
        check(Array(png.prefix(8)) == [137, 80, 78, 71, 13, 10, 26, 10], "valid PNG signature")
        let decoded = CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithData(png as CFData, nil)!, 0, nil)!
        check(decoded.width == width && decoded.height == height, "PNG decodes at original resolution")
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MacShot-test-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let first = try StorageManager.save(rendered, to: folder)
        let second = try StorageManager.save(source, to: folder)
        check(
            first != second && FileManager.default.fileExists(atPath: first.path)
                && FileManager.default.fileExists(atPath: second.path), "storage creates directory and unique names")
        let firstData = try Data(contentsOf: first)
        check(firstData == png, "existing capture remains unchanged")
        let quartz = CaptureEngine.quartzRect(CGRect(x: -400, y: 950, width: 120, height: 200), primaryTop: 900)
        check(
            quartz == CGRect(x: -400, y: -250, width: 120, height: 200),
            "global coordinate conversion for offset displays")
        check(
            Hotkey.region.display == "⌃⇧4" && !Hotkey.region.sameCombination(as: .fullScreen),
            "initial shortcuts distinct")
        let letter = Hotkey.recorded(keyCode: 15, key: "r", flags: [], fallback: Hotkey.region.modifiers)!
        check(letter.display == "⌃⇧R", "single letter keeps selected modifier keys")
        let spanish = Hotkey.recorded(
            keyCode: 41, key: "ñ", flags: [.option, .command], fallback: Hotkey.region.modifiers)!
        check(spanish.display == "⌥⌘Ñ", "Spanish characters and explicit modifiers")
        let save = Hotkey.recorded(keyCode: 1, key: "s", flags: [.command], fallback: Hotkey.region.modifiers)!
        let alternate = Hotkey.recorded(keyCode: 1, key: "s", flags: [.command, .shift], fallback: 0)!
        check(save.matchesSave && !alternate.matchesSave && !letter.matchesSave, "only Command-S matches editor save")
        check(spanish.eventFlags == [.option, .command], "native menu modifier flags")
        check(
            Hotkey.recorded(keyCode: 53, key: "escape", flags: [.command], fallback: 0) == nil,
            "Escape is reserved for cancellation")
        check(
            Hotkey.recorded(keyCode: 0, key: "a", flags: [.shift], fallback: 0) == nil,
            "typing alone cannot trigger a capture")
        check(
            Hotkey.recorded(keyCode: 122, key: "", flags: [.control], fallback: 0)?.display == "⌃F1",
            "function keys still supported")
        let suite = "MacShotTest." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = SettingsStore(defaults: defaults)
        check(store.shortcut(for: .timed).display == "⌃⇧S" && !Hotkey.timed.matchesSave, "timer preserves Command-S")
        let row: [UInt16] = [18, 19, 20, 21, 23, 22, 26, 28, 25, 29]
        let pad: [UInt16] = [83, 84, 85, 86, 87, 88, 89, 91, 92, 82]
        for keys in [row, pad] {
            check(keys.compactMap { CaptureDelay.seconds(keyCode: $0) } == Array(1...10), "timer digits 1–9 and 0")
        }
        check(CaptureDelay.seconds(keyCode: 53) == nil && CaptureDelay.seconds(keyCode: 1) == nil, "non-digit ignored")
        var ticks: [Int?] = []
        let started = ContinuousClock.now
        try await CaptureDelay.wait(seconds: 2) { ticks.append($0) }
        check(ContinuousClock.now - started >= .seconds(2), "timer waits for its deadline")
        check(ticks == [2, 1, nil], "countdown resets the status icon before capture")
        ticks.removeAll()
        let timer = Task { @MainActor in
            try await CaptureDelay.wait(seconds: 10) { remaining in
                ticks.append(remaining)
                if remaining == 10 { withUnsafeCurrentTask { $0?.cancel() } }
            }
        }
        do {
            try await timer.value
            fatalError("cancelled timer completed")
        } catch is CancellationError {
            check(ticks == [10, nil], "cancellation clears countdown without firing")
        }
        do {
            try await CaptureDelay.wait(seconds: 0) { _ in fatalError("invalid interval started") }
            fatalError("invalid interval accepted")
        } catch is CancellationError { check(true, "timer rejects invalid interval") }
        check(
            store.soundEnabled && store.selectedSound == .tink && store.language == .spanish,
            "default sound and language")
        store.soundEnabled = false
        store.selectedSound = .glass
        store.language = .english
        let reloaded = SettingsStore(defaults: defaults)
        check(
            !reloaded.soundEnabled && reloaded.selectedSound == .glass && reloaded.language == .english,
            "language, sound and mute preferences survive relaunch")
        check(
            L10n.text("Abrir Atajos", language: .english) == "Open Shortcuts"
                && L10n.text("Abrir Atajos", language: .spanish) == "Abrir Atajos", "localized action in both languages"
        )
        check(
            CaptureSound.allCases.allSatisfy {
                FileManager.default.fileExists(atPath: "/System/Library/Sounds/" + $0.rawValue + ".aiff")
            }, "all selected native sound files exist")
        var installed: Hotkey?
        store.updateHotkey = { _, key in installed = key }
        try store.setShortcut(letter, action: .region)
        check(installed == letter && store.shortcut(for: .region) == letter, "shortcut registration callback")
        try store.setShortcut(spanish, action: .fullScreen)
        try store.setShortcut(alternate, action: .timed)
        let restored = SettingsStore(defaults: defaults)
        check(
            restored.shortcut(for: .region) == letter && restored.shortcut(for: .fullScreen) == spanish
                && restored.shortcut(for: .timed) == alternate,
            "three keyboard shortcuts restored independently")
        for action in [CaptureAction.region, .fullScreen] {
            do {
                try store.setShortcut(alternate, action: action)
                fatalError("timer conflict accepted")
            } catch HotkeyError.duplicate {
                check(store.shortcut(for: action) == restored.shortcut(for: action), "timer shortcut collision rejected")
            }
        }
        do {
            try store.setShortcut(letter, action: .fullScreen)
            fatalError("duplicate accepted")
        } catch HotkeyError.duplicate { check(store.shortcut(for: .fullScreen) == spanish, "conflict keeps original shortcut") }
        store.updateHotkey = { _, _ in throw HotkeyError.unavailable(-1) }
        do {
            try store.setShortcut(.region, action: .region)
            fatalError("failed registration persisted")
        } catch HotkeyError.unavailable {
            check(
                SettingsStore(defaults: defaults).shortcut(for: .region) == letter,
                "failed registration leaves saved shortcut intact")
        }

        let board = NSPasteboard(name: .init("MacShot.tests." + UUID().uuidString))
        do {
            try ClipboardManager.copy(rendered, to: board)
            check(board.data(forType: .png) == png, "native pasteboard has PNG with annotations")
        } catch {
            print("SKIP: pasteboard unavailable in test process: \(error.localizedDescription)")
        }
        print("Completed \(checks) checks")
    }
}
