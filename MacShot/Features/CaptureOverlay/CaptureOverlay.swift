import AppKit
import SwiftUI

@MainActor
final class DelayPanel: NSPanel {
    private var selection: CheckedContinuation<Int?, Never>?
    override var canBecomeKey: Bool { true }

    init() {
        super.init(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hidesOnDeactivate = false
        level = .popUpMenu
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        let host = NSHostingView(rootView: DelayPicker { [weak self] seconds in self?.finish(seconds) })
        contentView = host
        setContentSize(host.fittingSize)
    }

    func choose(on screen: NSScreen) async throws -> Int {
        let area = screen.visibleFrame
        setFrameOrigin(NSPoint(x: area.midX - frame.width / 2, y: area.maxY - frame.height - 42))
        let seconds = await withCheckedContinuation { continuation in
            selection = continuation
            makeKeyAndOrderFront(nil)
        }
        guard let seconds else { throw CancellationError() }
        return seconds
    }

    override func sendEvent(_ event: NSEvent) {
        guard event.type == .keyDown else { return super.sendEvent(event) }
        guard !event.isARepeat else { return }
        if let seconds = CaptureDelay.seconds(keyCode: event.keyCode) {
            finish(seconds)
        } else if event.keyCode == 53 {
            finish(nil)
        } else {
            super.sendEvent(event)
        }
    }

    override func resignKey() {
        super.resignKey()
        finish(nil)
    }

    func finish(_ seconds: Int?) {
        guard let selection else { return }
        self.selection = nil
        orderOut(nil)
        selection.resume(returning: seconds)
    }
}

private struct DelayPicker: View {
    let choose: (Int?) -> Void

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Label(L10n.text("Pantalla completa en…"), systemImage: "timer").font(.headline)
                Spacer()
                Button { choose(nil) } label: { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.plain).foregroundStyle(.secondary).accessibilityLabel(L10n.text("Cancelar"))
            }
            HStack(spacing: 6) {
                ForEach(CaptureDelay.choices, id: \.self) { seconds in
                    Button { choose(seconds) } label: {
                        Text("\(seconds)").monospacedDigit().frame(minWidth: 16, minHeight: 22)
                    }
                    .glassAction()
                    .accessibilityLabel(String(format: L10n.text("Captura en %d s"), seconds))
                }
            }
            HStack {
                Text(L10n.text("0 = 10 segundos"))
                Spacer()
                Text(L10n.text("Esc para cancelar"))
            }.font(.callout).foregroundStyle(.secondary)
        }
        .fixedSize()
        .padding(18)
        .glassSurface(20, glow: 0.25)
        .padding(8)
    }
}

@MainActor
final class CaptureOverlay {
    enum Result {
        case region(CGRect)
        case timed(Int)
    }

    private var windows: [OverlayPanel] = []
    private var start: CGPoint?
    private var selection: CGRect?
    private var completion: ((Result?) -> Void)?
    private var originalApp: NSRunningApplication?

    func begin(completion: @escaping (Result?) -> Void) {
        guard self.completion == nil else { return }
        self.completion = completion
        originalApp = NSWorkspace.shared.frontmostApplication
        let screens = NSScreen.screens
        guard !screens.isEmpty else {
            finish(nil)
            return
        }
        for screen in screens {
            let panel = OverlayPanel(
                contentRect: screen.frame, styleMask: [.borderless],
                backing: .buffered, defer: false, screen: screen)
            panel.setFrame(screen.frame, display: false)
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.level = .screenSaver
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            panel.isReleasedWhenClosed = false
            panel.acceptsMouseMovedEvents = true
            let view = SelectionView(frame: CGRect(origin: .zero, size: screen.frame.size), overlay: self)
            panel.contentView = view
            windows.append(panel)
            panel.orderFrontRegardless()
        }
        NSApp.activate(ignoringOtherApps: true)
        let pointer = NSEvent.mouseLocation
        if let focused = windows.first(where: { $0.frame.contains(pointer) }) ?? windows.first {
            focused.makeKeyAndOrderFront(nil)
            focused.makeFirstResponder(focused.contentView)
        }
        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    @objc private func screensChanged() { finish(nil) }

    func mouseDown(_ p: CGPoint) {
        start = p
        selection = .zero
        redraw()
    }
    func mouseDragged(_ p: CGPoint) {
        guard let start else { return }
        selection = CGRect(
            x: min(p.x, start.x), y: min(p.y, start.y),
            width: abs(p.x - start.x), height: abs(p.y - start.y))
        redraw()
    }
    func mouseUp(_ p: CGPoint) {
        mouseDragged(p)
        guard let selection, selection.width >= 3, selection.height >= 3 else {
            start = nil
            selection = nil
            redraw()
            return
        }
        finish(.region(selection))
    }
    func selectDelay(_ seconds: Int) {
        guard start == nil else { return }
        finish(.timed(seconds))
    }
    func cancel() { finish(nil) }
    func currentSelection() -> CGRect? { selection }
    private func redraw() {
        for window in windows {
            (window.contentView as? SelectionView)?.updateHint(hidden: start != nil)
            window.contentView?.needsDisplay = true
        }
    }
    private func finish(_ result: Result?) {
        guard let completion else { return }
        self.completion = nil
        NotificationCenter.default.removeObserver(self)
        windows.forEach {
            $0.orderOut(nil)
            $0.contentView = nil
            $0.close()
        }
        windows.removeAll()
        start = nil
        selection = nil
        originalApp?.activate(options: [])
        originalApp = nil
        completion(result)
    }
}

private final class OverlayPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

private final class SelectionView: NSView {
    weak var overlay: CaptureOverlay?
    private let hint = NSHostingView(rootView: SelectionHint())
    func updateHint(hidden: Bool) { hint.isHidden = hidden }
    override func hitTest(_ point: NSPoint) -> NSView? {

        bounds.contains(convert(point, from: superview)) ? self : nil
    }
    init(frame: CGRect, overlay: CaptureOverlay) {
        self.overlay = overlay
        super.init(frame: frame)
        hint.translatesAutoresizingMaskIntoConstraints = false
        addSubview(hint)
        NSLayoutConstraint.activate([
            hint.centerXAnchor.constraint(equalTo: centerXAnchor),
            hint.topAnchor.constraint(equalTo: topAnchor, constant: 48),
        ])
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is unsupported") }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .crosshair) }
    override func mouseDown(with event: NSEvent) {
        window?.makeKey()
        window?.makeFirstResponder(self)
        overlay?.mouseDown(NSEvent.mouseLocation)
    }
    override func mouseDragged(with event: NSEvent) { overlay?.mouseDragged(NSEvent.mouseLocation) }
    override func mouseUp(with event: NSEvent) { overlay?.mouseUp(NSEvent.mouseLocation) }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 {
            overlay?.cancel()
        } else if !event.isARepeat, let seconds = CaptureDelay.seconds(keyCode: event.keyCode) {
            overlay?.selectDelay(seconds)
        } else {
            super.keyDown(with: event)
        }
    }
    override func cancelOperation(_ sender: Any?) { overlay?.cancel() }
    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext, let window else { return }
        context.clear(dirtyRect)
        let path = CGMutablePath()
        path.addRect(bounds)
        var local: CGRect?
        if let rect = overlay?.currentSelection(), !rect.isEmpty {
            local = rect.offsetBy(dx: -window.frame.minX, dy: -window.frame.minY)
            path.addRect(local!)
        }
        context.setFillColor(NSColor.black.withAlphaComponent(0.38).cgColor)
        context.addPath(path)
        context.drawPath(using: .eoFill)
        if let rect = local {
            context.setStrokeColor(NSColor.white.cgColor)
            context.setLineWidth(1)
            context.stroke(rect)
            let global = overlay?.currentSelection() ?? .zero
            if rect.maxX >= 0 && rect.maxX <= bounds.maxX && rect.minY >= 0 && rect.minY <= bounds.maxY {
                let label = "\(Int(global.width.rounded())) × \(Int(global.height.rounded())) pt"
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium),
                    .foregroundColor: NSColor.white,
                ]
                let measured = (label as NSString).size(withAttributes: attrs)
                let box = CGRect(
                    x: max(4, min(rect.maxX - measured.width - 14, bounds.maxX - measured.width - 16)),
                    y: max(4, rect.minY - measured.height - 15), width: measured.width + 12, height: measured.height + 6
                )
                NSColor.black.withAlphaComponent(0.85).setFill()
                NSBezierPath(roundedRect: box, xRadius: 5, yRadius: 5).fill()
                (label as NSString).draw(at: CGPoint(x: box.minX + 6, y: box.minY + 3), withAttributes: attrs)
            }
        }
    }
}

private struct SelectionHint: View {
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "rectangle.dashed").foregroundStyle(Color.accentColor)
            Text(L10n.text("Arrastrá para capturar")).fontWeight(.medium)
            Divider().frame(height: 14)
            Label(L10n.text("1–9 o 0 para 10 s"), systemImage: "timer")
            Divider().frame(height: 14)
            Text(L10n.text("Esc para cancelar")).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 18).frame(height: 42)
        .glassSurface(16, glow: 0.35)
        .padding(10)
    }
}
