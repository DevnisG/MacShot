import AppKit
import Combine

enum EditorTool: String, CaseIterable {
    case select, arrow, text, crop
    var title: String {
        switch self {
        case .select: L10n.text("Seleccionar")
        case .arrow: L10n.text("Flecha")
        case .text: L10n.text("Texto")
        case .crop: L10n.text("Recortar")
        }
    }
    var icon: String {
        switch self {
        case .select: "cursorarrow"
        case .arrow: "arrow.up.right"
        case .text: "textformat"
        case .crop: "crop"
        }
    }
}

struct TextStyle: Equatable {
    var bold = false
    var shadow = false

    func font(_ size: CGFloat) -> NSFont {
        NSFont.systemFont(ofSize: size, weight: bold ? .bold : .regular)
    }
}

struct Annotation: Identifiable {
    enum Kind {
        case arrow(start: CGPoint, end: CGPoint)
        case text(origin: CGPoint, value: String)
        case photo(origin: CGPoint, image: CGImage)
    }
    let id: UUID
    var kind: Kind
    var color: NSColor
    var size: CGFloat
    var style: TextStyle

    init(id: UUID = UUID(), kind: Kind, color: NSColor, size: CGFloat, style: TextStyle = TextStyle()) {
        self.id = id
        self.kind = kind
        self.color = color
        self.size = size
        self.style = style
    }

    var textAttributes: [NSAttributedString.Key: Any] {
        var attributes: [NSAttributedString.Key: Any] = [.font: style.font(size), .foregroundColor: color]
        if style.shadow {
            let shadow = NSShadow()
            shadow.shadowBlurRadius = max(1, size / 12)
            shadow.shadowOffset = CGSize(width: 0, height: -size / 20)
            shadow.shadowColor = NSColor.black.withAlphaComponent(0.65)
            attributes[.shadow] = shadow
        }
        return attributes
    }

    var isPhoto: Bool {
        if case .photo = kind { return true }
        return false
    }

    var bounds: CGRect {
        switch kind {
        case .arrow(let start, let end):
            return CGRect(
                x: min(start.x, end.x), y: min(start.y, end.y),
                width: abs(end.x - start.x), height: abs(end.y - start.y)
            )
            .insetBy(dx: -size * 3, dy: -size * 3)
        case .photo(let origin, let image):
            return CGRect(
                origin: origin, size: CGSize(width: size, height: size * CGFloat(image.height) / CGFloat(image.width)))
        case .text(let origin, let value):
            return CGRect(origin: origin, size: (value as NSString).size(withAttributes: textAttributes))
        }
    }

    func contains(_ point: CGPoint, tolerance: CGFloat) -> Bool {
        switch kind {
        case .arrow(let start, let end):
            let dx = end.x - start.x
            let dy = end.y - start.y
            let lengthSquared = dx * dx + dy * dy
            let t =
                lengthSquared > 0
                ? max(0, min(1, ((point.x - start.x) * dx + (point.y - start.y) * dy) / lengthSquared)) : 0
            let closest = CGPoint(x: start.x + t * dx, y: start.y + t * dy)
            return hypot(point.x - closest.x, point.y - closest.y) <= max(tolerance, size * 2.8)
        case .text, .photo:
            return bounds.insetBy(dx: -tolerance, dy: -tolerance).contains(point)
        }
    }

    func moved(dx: CGFloat, dy: CGFloat) -> Annotation {
        var result = self
        func offset(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x + dx, y: p.y + dy) }
        switch kind {
        case .arrow(let start, let end): result.kind = .arrow(start: offset(start), end: offset(end))
        case .photo(let origin, let image): result.kind = .photo(origin: offset(origin), image: image)
        case .text(let origin, let value): result.kind = .text(origin: offset(origin), value: value)
        }
        return result
    }

    enum Handle {
        case start, end, corner
    }

    var handles: [(Handle, CGPoint)] {
        switch kind {
        case .arrow(let start, let end): return [(.start, start), (.end, end)]
        case .text, .photo: return [(.corner, CGPoint(x: bounds.maxX, y: bounds.maxY))]
        }
    }

    func resized(_ handle: Handle, dx: CGFloat, dy: CGFloat, within canvas: CGSize) -> Annotation {
        var result = self
        func adjusted(_ point: CGPoint) -> CGPoint {
            CGPoint(x: min(canvas.width, max(0, point.x + dx)), y: min(canvas.height, max(0, point.y + dy)))
        }
        switch kind {
        case .arrow(let start, let end):
            let a = handle == .start ? adjusted(start) : start
            let b = handle == .end ? adjusted(end) : end
            guard hypot(b.x - a.x, b.y - a.y) >= 3 else { return self }
            result.kind = .arrow(start: a, end: b)
        case .photo, .text:
            let frame = bounds
            let w = frame.width
            let h = frame.height
            guard handle == .corner, w > 0, h > 0 else { return self }
            let factor = 1 + (dx * w + dy * h) / (w * w + h * h)
            let maximum = size * min((canvas.width - frame.minX) / w, (canvas.height - frame.minY) / h)
            if isPhoto {
                result.size = min(maximum, max(min(8, size), size * factor))
            } else {
                result.size = max(12, min(120, (size * factor).rounded(), max(size, maximum.rounded(.down))))
            }
        }
        return result
    }

    func confined(to size: CGSize) -> Annotation {
        let frame: CGRect
        switch kind {
        case .arrow(let start, let end):
            frame = CGRect(
                x: min(start.x, end.x), y: min(start.y, end.y),
                width: abs(end.x - start.x), height: abs(end.y - start.y))
        case .text, .photo:
            frame = bounds
        }
        let x = max(0, min(frame.minX, size.width - frame.width))
        let y = max(0, min(frame.minY, size.height - frame.height))
        return moved(dx: x - frame.minX, dy: y - frame.minY)
    }

    func draw(in context: CGContext) {
        switch kind {
        case .arrow(let start, let end):
            let length = hypot(end.x - start.x, end.y - start.y)
            guard length > 0.1 else { return }
            let ux = (end.x - start.x) / length
            let uy = (end.y - start.y) / length
            let head = min(max(size * 3.7, 10), length * 0.75)
            let halfWidth = head * 0.47
            let base = CGPoint(x: end.x - ux * head, y: end.y - uy * head)
            let left = CGPoint(x: base.x - uy * halfWidth, y: base.y + ux * halfWidth)
            let right = CGPoint(x: base.x + uy * halfWidth, y: base.y - ux * halfWidth)
            context.saveGState()
            context.setStrokeColor(color.cgColor)
            context.setFillColor(color.cgColor)
            context.setLineWidth(size)
            context.setLineCap(.round)
            context.move(to: start)
            context.addLine(to: base)
            context.strokePath()
            context.move(to: end)
            context.addLine(to: left)
            context.addLine(to: right)
            context.closePath()
            context.fillPath()
            context.restoreGState()
        case .photo(_, let image):
            context.saveGState()
            context.interpolationQuality = .high
            AnnotationRenderer.drawImage(image, in: context, rect: bounds)
            context.restoreGState()
        case .text(let origin, let value):
            (value as NSString).draw(at: origin, withAttributes: textAttributes)
        }
    }
}

@MainActor
final class EditorModel: ObservableObject {
    private struct Snapshot {
        let image: CGImage
        let annotations: [Annotation]
    }
    private var snapshot: Snapshot { Snapshot(image: image, annotations: annotations) }
    @Published private(set) var image: CGImage
    @Published private(set) var textStyle = TextStyle()
    @Published private(set) var annotations: [Annotation] = []
    @Published var selectedID: UUID?
    @Published var tool: EditorTool = .select
    @Published var color: NSColor = .systemRed
    @Published var arrowSize: CGFloat = 6
    @Published var textSize: CGFloat = 32
    @Published private(set) var canUndo = false
    @Published private(set) var canRedo = false
    @Published var isEditingText = false
    private var adjustingSize = false
    private var sizeChangeID: UUID?
    @Published var savedFilename: String?
    private var undoStack: [Snapshot] = []
    private var redoStack: [Snapshot] = []
    private let historyLimit = 100

    init(image: CGImage) { self.image = image }
    var imageSize: CGSize { CGSize(width: image.width, height: image.height) }
    var selected: Annotation? { annotations.first { $0.id == selectedID } }
    var sizeIsText: Bool {
        if let selected, case .text = selected.kind { return true }
        return selected == nil && tool == .text
    }

    func choose(_ tool: EditorTool) {
        selectedID = nil
        self.tool = tool
    }
    func select(_ id: UUID?) {
        selectedID = id
        guard let selected, !selected.isPhoto else { return }
        color = selected.color
        if case .text = selected.kind {
            textSize = selected.size
            textStyle = selected.style
        } else {
            arrowSize = selected.size
        }
    }
    func toggleStyle(_ key: WritableKeyPath<TextStyle, Bool>) {
        textStyle[keyPath: key].toggle()
        guard var selected, case .text = selected.kind else { return }
        selected.style = textStyle
        replace(selected.confined(to: imageSize))
    }

    func crop(to region: CGRect) {
        let full = CGRect(origin: .zero, size: imageSize)
        let rect = region.standardized.integral.intersection(full)
        guard rect.width >= 2, rect.height >= 2, rect != full,
            let cropped = image.cropping(to: rect)
        else { return }
        let retained = annotations.filter { $0.bounds.intersects(rect) }
            .map { $0.moved(dx: -rect.minX, dy: -rect.minY) }
        commit(retained, newImage: cropped)
        choose(.select)
    }

    func addPhoto(_ photo: CGImage) {
        let ratio = min(imageSize.width / CGFloat(photo.width), imageSize.height / CGFloat(photo.height))
        let factor = min(1, ratio * 0.55)
        let width = CGFloat(photo.width) * factor
        let height = CGFloat(photo.height) * factor
        let origin = CGPoint(x: (imageSize.width - width) / 2, y: (imageSize.height - height) / 2)
        choose(.select)
        add(Annotation(kind: .photo(origin: origin, image: photo), color: .clear, size: width))
    }

    var maxPhotoWidth: CGFloat {
        guard let selected, selected.isPhoto else { return imageSize.width }
        let rect = selected.bounds
        return min(imageSize.width, imageSize.height * rect.width / rect.height)
    }

    func add(_ annotation: Annotation) {
        tool = .select
        commit(annotations + [annotation])
        select(annotation.id)
    }
    func replace(_ annotation: Annotation) {
        guard let index = annotations.firstIndex(where: { $0.id == annotation.id }) else { return }
        var updated = annotations
        updated[index] = annotation
        commit(updated)
        if selectedID == annotation.id { select(annotation.id) }
    }
    func deleteSelected() {
        guard let id = selectedID else { return }
        commit(annotations.filter { $0.id != id })
        selectedID = nil
    }
    func setColor(_ value: NSColor) {
        guard selected?.isPhoto != true else { return }
        color = value
        guard var selected, selected.color != value else { return }
        selected.color = value
        replace(selected)
    }
    func adjustSize(_ active: Bool) {
        adjustingSize = active
        sizeChangeID = nil
    }
    func setSize(_ value: CGFloat) {
        if sizeIsText { textSize = value } else if selected?.isPhoto != true { arrowSize = value }
        guard var selected, selected.size != value else { return }
        selected.size = value
        selected = selected.confined(to: imageSize)
        if adjustingSize, sizeChangeID == selected.id,
            let index = annotations.firstIndex(where: { $0.id == selected.id })
        {
            annotations[index] = selected
            savedFilename = nil
        } else {
            replace(selected)
            if adjustingSize { sizeChangeID = selected.id }
        }
    }
    private func commit(_ next: [Annotation], newImage: CGImage? = nil) {
        sizeChangeID = nil
        undoStack.append(snapshot)
        if undoStack.count > historyLimit { undoStack.removeFirst() }
        redoStack.removeAll()
        if let newImage { image = newImage }
        annotations = next
        savedFilename = nil
        syncHistory()
    }
    func undo() {
        adjustSize(false)
        guard let previous = undoStack.popLast() else { return }
        redoStack.append(snapshot)
        image = previous.image
        annotations = previous.annotations
        savedFilename = nil
        if selected == nil { selectedID = nil } else { select(selectedID) }
        syncHistory()
    }
    func redo() {
        adjustSize(false)
        guard let next = redoStack.popLast() else { return }
        undoStack.append(snapshot)
        image = next.image
        annotations = next.annotations
        savedFilename = nil
        if selected == nil { selectedID = nil } else { select(selectedID) }
        syncHistory()
    }
    private func syncHistory() {
        canUndo = !undoStack.isEmpty
        canRedo = !redoStack.isEmpty
    }
}

@MainActor
enum AnnotationRenderer {
    nonisolated static func drawImage(_ image: CGImage, in context: CGContext, rect: CGRect) {
        context.saveGState()
        context.translateBy(x: rect.minX, y: rect.maxY)
        context.scaleBy(x: 1, y: -1)
        context.draw(image, in: CGRect(origin: .zero, size: rect.size))
        context.restoreGState()
    }

    static func render(_ image: CGImage, annotations: [Annotation]) throws -> CGImage {
        guard !annotations.isEmpty else { return image }
        let width = image.width
        let height = image.height
        let info = CGImageAlphaInfo.premultipliedLast.rawValue
        let fallback = CGColorSpace(name: CGColorSpace.sRGB)!
        let space = image.colorSpace?.model == .rgb ? image.colorSpace! : fallback
        guard
            let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: 0, space: space, bitmapInfo: info)
                ?? CGContext(
                    data: nil, width: width, height: height, bitsPerComponent: 8,
                    bytesPerRow: 0, space: fallback, bitmapInfo: info)
        else {
            throw ImageExportError.rendering
        }
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: 1, y: -1)
        drawImage(image, in: context, rect: CGRect(x: 0, y: 0, width: width, height: height))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        for annotation in annotations { annotation.draw(in: context) }
        NSGraphicsContext.restoreGraphicsState()
        guard let result = context.makeImage() else { throw ImageExportError.rendering }
        return result
    }
}
