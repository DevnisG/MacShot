import AppKit
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

struct EditorCanvas: NSViewRepresentable {
    @ObservedObject var model: EditorModel
    let canvas: CanvasView
    func makeNSView(context: Context) -> CanvasView { canvas }
    func updateNSView(_ view: CanvasView, context: Context) {
        view.needsDisplay = true
        view.needsLayout = true
        view.window?.invalidateCursorRects(for: view)
    }
}

final class CanvasView: NSView, NSTextFieldDelegate {
    private let model: EditorModel
    private var start: CGPoint?
    private var moving: Annotation?
    private var preview: Annotation?
    private var cropRect: CGRect?
    private var activeHandle: Annotation.Handle?
    private var input: NSTextField?
    private var textOrigin: CGPoint = .zero
    private var editingID: UUID?
    private var didMove = false
    init(model: EditorModel) {
        self.model = model
        super.init(frame: .zero)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is unsupported") }
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private var scale: CGFloat {
        max(
            0.001,
            min(
                (bounds.width - 32) / model.imageSize.width,
                (bounds.height - 32) / model.imageSize.height, 1))
    }
    private var imageRect: CGRect {
        let size = CGSize(width: model.imageSize.width * scale, height: model.imageSize.height * scale)
        return CGRect(
            x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2, width: size.width,
            height: size.height)
    }
    private func point(_ event: NSEvent, clamp: Bool = false) -> CGPoint {
        let raw = convert(event.locationInWindow, from: nil)
        let rect = imageRect
        var p = CGPoint(x: (raw.x - rect.minX) / scale, y: (raw.y - rect.minY) / scale)
        if clamp {
            p.x = min(max(p.x, 0), model.imageSize.width)
            p.y = min(max(p.y, 0), model.imageSize.height)
        }
        return p
    }
    override func resetCursorRects() {
        let cursor: NSCursor =
            model.tool == .arrow || model.tool == .crop ? .crosshair : model.tool == .text ? .iBeam : .arrow
        addCursorRect(imageRect, cursor: cursor)
        if let selected = model.selected, model.tool == .select, input == nil {
            for (_, point) in selected.handles {
                let x = imageRect.minX + point.x * scale
                let y = imageRect.minY + point.y * scale
                addCursorRect(CGRect(x: x - 8, y: y - 8, width: 16, height: 16), cursor: .crosshair)
            }
        }
    }
    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.clear(dirtyRect)
        let rect = imageRect
        context.saveGState()
        context.setShadow(
            offset: CGSize(width: 0, height: 2), blur: 9, color: NSColor.black.withAlphaComponent(0.22).cgColor)
        context.setFillColor(NSColor.white.cgColor)
        context.fill(rect)
        context.restoreGState()
        context.saveGState()
        context.clip(to: rect)
        context.translateBy(x: rect.minX, y: rect.minY)
        context.scaleBy(x: scale, y: scale)
        context.interpolationQuality = .high
        AnnotationRenderer.drawImage(model.image, in: context, rect: CGRect(origin: .zero, size: model.imageSize))
        for item in model.annotations {
            if item.id == editingID || (moving?.id == item.id && preview != nil) { continue }
            item.draw(in: context)
        }
        preview?.draw(in: context)
        if input == nil, let selected = moving != nil ? preview ?? model.selected : model.selected,
            preview == nil || moving != nil
        {
            context.restoreGState()
            context.saveGState()
            context.translateBy(x: rect.minX, y: rect.minY)
            context.scaleBy(x: scale, y: scale)
            context.setLineWidth(1.5 / scale)
            let handles = selected.handles
            if handles.count == 1 {
                let outline = selected.bounds.insetBy(dx: -3 / scale, dy: -3 / scale)
                context.setStrokeColor(NSColor.white.withAlphaComponent(0.85).cgColor)
                context.stroke(outline)
                context.setStrokeColor(NSColor.controlAccentColor.cgColor)
                context.setLineDash(phase: 0, lengths: [4 / scale, 3 / scale])
                context.stroke(outline)
                context.setLineDash(phase: 0, lengths: [])
            }
            for (_, p) in handles {
                let handle = CGRect(
                    x: p.x - 5 / scale, y: p.y - 5 / scale,
                    width: 10 / scale, height: 10 / scale)
                context.setFillColor(NSColor.controlAccentColor.cgColor)
                context.fillEllipse(in: handle)
                context.setStrokeColor(NSColor.white.cgColor)
                context.strokeEllipse(in: handle)
            }
        }
        if let cropRect {
            context.addRect(CGRect(origin: .zero, size: model.imageSize))
            context.addRect(cropRect)
            context.setFillColor(NSColor.black.withAlphaComponent(0.52).cgColor)
            context.drawPath(using: .eoFill)
            context.setStrokeColor(NSColor.white.cgColor)
            context.setLineWidth(1.5 / scale)
            context.stroke(cropRect)
            context.restoreGState()
            let size = cropRect.integral.size
            let label = "\(Int(size.width)) × \(Int(size.height)) px" as NSString
            let attributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium), .foregroundColor: NSColor.white,
            ]
            let measure = label.size(withAttributes: attributes)
            let box = CGRect(
                x: max(
                    4, min(rect.minX + cropRect.midX * scale - measure.width / 2 - 8, bounds.width - measure.width - 20)
                ),
                y: max(2, rect.minY + cropRect.minY * scale - 29), width: measure.width + 16, height: 23)
            NSColor.black.withAlphaComponent(0.8).setFill()
            NSBezierPath(roundedRect: box, xRadius: 8, yRadius: 8).fill()
            label.draw(at: CGPoint(x: box.minX + 8, y: box.minY + 4), withAttributes: attributes)
            return
        }
        context.restoreGState()
    }

    override func mouseDown(with event: NSEvent) {
        finishEditing()
        window?.makeFirstResponder(self)
        let local = convert(event.locationInWindow, from: nil)
        let p = point(event)
        if model.tool == .select, let item = model.selected {
            func distance(_ point: CGPoint) -> CGFloat { hypot(point.x - p.x, point.y - p.y) }
            if let (handle, location) = item.handles.min(by: { distance($0.1) < distance($1.1) }),
                distance(location) <= 9 / scale
            {
                moving = item
                activeHandle = handle
                start = p
                return
            }
        }
        guard imageRect.contains(local) else {
            model.select(nil)
            return
        }
        start = p
        didMove = false
        moving = nil
        preview = nil
        switch model.tool {
        case .crop:
            cropRect = nil
        case .select:
            let hit = model.annotations.reversed().first { $0.contains(p, tolerance: 7 / scale) }
            model.select(hit?.id)
            if event.clickCount == 2, let hit, case .text = hit.kind {
                editText(at: p, existing: hit)
                start = nil
            } else {
                moving = hit
            }
        case .arrow:
            model.select(nil)
        case .text:
            model.select(nil)
            editText(at: p, existing: nil)
            start = nil
        }
        needsDisplay = true
    }
    override func mouseDragged(with event: NSEvent) {
        guard let start else { return }
        let p = point(event, clamp: true)
        didMove = hypot(p.x - start.x, p.y - start.y) > 2 / scale
        if model.tool == .crop {
            cropRect = CGRect(x: start.x, y: start.y, width: p.x - start.x, height: p.y - start.y).standardized
        } else if model.tool == .arrow {
            preview = Annotation(kind: .arrow(start: start, end: p), color: model.color, size: model.arrowSize)
        } else if let item = moving, let activeHandle {
            preview = item.resized(activeHandle, dx: p.x - start.x, dy: p.y - start.y, within: model.imageSize)
        } else if let moving {
            preview = moving.moved(dx: p.x - start.x, dy: p.y - start.y).confined(to: model.imageSize)
        }
        needsDisplay = true
    }
    override func mouseUp(with event: NSEvent) {
        guard start != nil else { return }
        mouseDragged(with: event)
        if let cropRect, cropRect.width * scale >= 3, cropRect.height * scale >= 3 {
            model.crop(to: cropRect)
        } else if didMove, let preview {
            if moving != nil { model.replace(preview) } else if model.tool == .arrow { model.add(preview) }
        }
        resetGesture()
    }

    private func resetGesture() {
        cropRect = nil
        activeHandle = nil
        start = nil
        moving = nil
        preview = nil
        didMove = false
        needsDisplay = true
    }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 51 || event.keyCode == 117 {
            model.deleteSelected()
        } else if event.keyCode == 53 {
            let dragging = start != nil
            resetGesture()
            if !dragging { model.choose(.select) }
        } else {
            super.keyDown(with: event)
        }
    }

    func updateLanguage() {
        input?.setAccessibilityLabel(L10n.text("Texto de la anotación"))
        input?.placeholderString = L10n.text("Texto")
    }

    func chooseTool(_ tool: EditorTool) {
        finishEditing()
        resetGesture()
        model.choose(tool)
        window?.makeFirstResponder(self)
    }

    func showEmojiPicker() {
        if input == nil {
            if let selected = model.selected, case .text(let origin, _) = selected.kind {
                editText(at: origin, existing: selected)
                if let editor = input?.currentEditor() {
                    editor.selectedRange = NSRange(location: (editor.string as NSString).length, length: 0)
                }
            } else {
                let size = model.imageSize
                editText(
                    at: CGPoint(
                        x: max(0, (size.width - model.textSize) / 2),
                        y: max(0, (size.height - model.textSize) / 2)), existing: nil)
            }
        }
        DispatchQueue.main.async { [weak self] in
            guard let self, let input = self.input else { return }
            if input.currentEditor() == nil { self.window?.makeFirstResponder(input) }
            NSApp.orderFrontCharacterPalette(nil)
        }
    }

    func choosePhoto() {
        guard let window else { return }
        finishEditing()
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.prompt = L10n.text("Añadir foto")
        panel.beginSheetModal(for: window) { [weak self] response in
            guard let self, response == .OK, let url = panel.url else { return }
            guard let photo = self.photo(at: url) else {
                let alert = NSAlert()
                alert.messageText = L10n.text("No se pudo abrir la imagen.")
                alert.beginSheetModal(for: window)
                return
            }
            self.insertPhoto(photo)
        }
    }

    private func photo(at url: URL) -> CGImage? {
        guard url.isFileURL, let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: max(model.image.width, model.image.height),
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    func pastePhoto(from board: NSPasteboard) {
        if let urls = board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
            let url = urls.first, let photo = photo(at: url)
        {
            insertPhoto(photo)
        } else if let image = NSImage(pasteboard: board),
            let photo = image.cgImage(forProposedRect: nil, context: nil, hints: nil)
        {
            insertPhoto(photo)
        } else {
            NSSound.beep()
        }
    }

    private func insertPhoto(_ photo: CGImage) {
        finishEditing()
        resetGesture()
        model.addPhoto(photo)
        window?.makeFirstResponder(self)
    }

    private func editText(at point: CGPoint, existing: Annotation?) {
        guard let window else { return }
        let field = NSTextField()
        field.isBezeled = false
        field.drawsBackground = true
        field.backgroundColor = .textBackgroundColor
        field.focusRingType = .none
        field.usesSingleLineMode = true
        field.cell?.isScrollable = true
        field.placeholderString = L10n.text("Texto")
        field.setAccessibilityLabel(L10n.text("Texto de la anotación"))
        field.wantsLayer = true
        field.layer?.cornerRadius = 4
        field.layer?.borderWidth = 1
        field.layer?.borderColor = NSColor.controlAccentColor.cgColor
        if let existing, case .text(let origin, let value) = existing.kind {
            textOrigin = origin
            field.stringValue = value
        } else {
            textOrigin = point
        }
        editingID = existing?.id
        input = field
        field.delegate = self
        addSubview(field)
        model.isEditingText = true
        layoutInput()
        window.makeFirstResponder(field)
        field.currentEditor()?.selectAll(nil)
    }

    override func layout() {
        super.layout()
        layoutInput()
    }

    private func layoutInput() {
        guard let input else { return }
        let font = model.textStyle.font(max(13, model.textSize * scale))
        if input.font != font { input.font = font }
        if input.textColor != model.color {
            input.textColor = model.color
            let brightness = model.color.usingColorSpace(.genericGray)?.whiteComponent ?? 0
            let dark = brightness > 0.55
            input.backgroundColor = dark ? .black : .white
            input.placeholderAttributedString = NSAttributedString(
                string: L10n.text("Texto"),
                attributes: [
                    .foregroundColor: dark ? NSColor.lightGray : NSColor.darkGray
                ])
        }
        let text = input.currentEditor()?.string ?? input.stringValue
        let width = (text as NSString).size(withAttributes: [.font: font]).width
        let size = CGSize(
            width: min(bounds.width, max(90, ceil(width) + 22)),
            height: ceil(input.intrinsicContentSize.height) + 2)
        let x = imageRect.minX + textOrigin.x * scale - 3
        let y = imageRect.minY + textOrigin.y * scale - 1
        input.frame = CGRect(
            x: max(0, min(x, bounds.maxX - size.width)),
            y: max(0, min(y, bounds.maxY - size.height)),
            width: size.width, height: size.height)
    }

    func controlTextDidChange(_ notification: Notification) { layoutInput() }

    func controlTextDidEndEditing(_ notification: Notification) {
        finishEditing()
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        let cancel = commandSelector == #selector(NSResponder.cancelOperation(_:))
        guard cancel || commandSelector == #selector(NSResponder.insertNewline(_:)) else { return false }
        finishEditing(cancel: cancel)
        window?.makeFirstResponder(self)
        return true
    }

    func finishEditing(cancel: Bool = false) {
        guard let field = input else { return }
        let text = (field.currentEditor()?.string ?? field.stringValue).trimmingCharacters(in: .whitespacesAndNewlines)
        let id = editingID
        input = nil
        editingID = nil
        field.delegate = nil
        field.abortEditing()
        field.removeFromSuperview()
        model.isEditingText = false
        needsDisplay = true
        guard !cancel, !text.isEmpty else { return }
        let kind = Annotation.Kind.text(origin: textOrigin, value: text)
        if let id {
            guard var item = model.annotations.first(where: { $0.id == id }),
                case .text(_, let old) = item.kind, old != text
            else { return }
            item.kind = kind
            model.replace(item.confined(to: model.imageSize))
        } else {
            let item = Annotation(kind: kind, color: model.color, size: model.textSize, style: model.textStyle)
            model.add(item.confined(to: model.imageSize))
        }
    }
}
