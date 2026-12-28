import AppKit
import SwiftUI

struct EditorView: View {
    @ObservedObject var model: EditorModel
    let canvas: CanvasView
    let onSave: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            toolbar.padding(.horizontal, 14).padding(.top, 6)
            EditorCanvas(model: model, canvas: canvas).frame(maxWidth: .infinity, maxHeight: .infinity)
            HStack(spacing: 12) {
                Label("\(model.image.width) × \(model.image.height) px", systemImage: "viewfinder")
                    .monospacedDigit().fixedSize()
                Spacer(minLength: 0)
                if let name = model.savedFilename, model.tool != .crop, !model.isEditingText {
                    Label(name, systemImage: "checkmark.circle.fill")
                        .lineLimit(1).truncationMode(.middle).foregroundStyle(.green)
                } else {
                    Text(hint).lineLimit(1)
                }
                Spacer(minLength: 0)
                Label(L10n.text("Se copia al cerrar"), systemImage: "clipboard").fixedSize()
            }
            .font(.callout).foregroundStyle(.secondary)
            .padding(.horizontal, 20).padding(.bottom, 8)
            AppFooter(compact: true).id(AppLanguage.current)
        }
        .frame(minWidth: 640, minHeight: 260)
        .background(WindowSurface())
    }

    private var hint: String {
        if model.isEditingText { return L10n.text("Intro para aplicar · Esc para cancelar") }
        if let selected = model.selected {
            switch selected.kind {
            case .arrow: return L10n.text("Mové la flecha o arrastrá sus extremos")
            case .text: return L10n.text("Doble clic para editar · Esquina para ajustar")
            case .photo: return L10n.text("Arrastrá la esquina para cambiar el tamaño")
            }
        }
        switch model.tool {
        case .arrow: return L10n.text("Arrastrá para dibujar una flecha")
        case .text: return L10n.text("Hacé clic para escribir")
        case .select: return L10n.text("Doble clic para editar texto · ⌘V pega una foto")
        case .crop: return L10n.text("Arrastrá para recortar · Esc cancela")
        }
    }

    private var toolbar: some View {
        ViewThatFits(in: .horizontal) {
            controls(compact: false).fixedSize()
            controls(compact: true).fixedSize()
            VStack(spacing: 6) {
                HStack(spacing: 10) {
                    tools(true)
                    history
                    saveButton(true).glassAction()
                    doneButton.glassAction(prominent: true)
                }
                options(false)
            }.fixedSize()
        }
        .frame(maxWidth: .infinity)
    }

    private func controls(compact: Bool) -> some View {
        HStack(spacing: compact ? 7 : 12) {
            tools(compact)
            options(compact).frame(minWidth: compact ? 255 : 318)
            history
            saveButton(compact).glassAction()
            doneButton.glassAction(prominent: true)
        }
    }

    private func tools(_ compact: Bool) -> some View {
        HStack(spacing: 2) {
            ForEach(EditorTool.allCases, id: \.self) { tool in
                ToolTab(title: tool.title, icon: tool.icon, active: model.tool == tool, compact: compact) {
                    canvas.chooseTool(tool)
                }
            }
            ToolTab(
                title: L10n.text("Foto"), icon: "photo.badge.plus", active: false,
                compact: compact, action: canvas.choosePhoto)
        }
        .padding(4).glassSurface(13, glow: 0.2)
    }

    private func options(_ compact: Bool) -> some View {
        HStack(spacing: compact ? 5 : 8) {
            if model.tool == .crop {
                Label(L10n.text("Arrastrá el área a conservar"), systemImage: "crop")
                    .foregroundStyle(.secondary).font(.callout)
            } else if let selected = model.selected, selected.isPhoto {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                Slider(
                    value: Binding(
                        get: { min(1, selected.size / model.maxPhotoWidth) },
                        set: { model.setSize(max(0.01, $0) * model.maxPhotoWidth) }
                    ), in: 0...1, onEditingChanged: model.adjustSize
                )
                .frame(width: compact ? 100 : 128)
                .accessibilityLabel(L10n.text("Tamaño de la foto"))
                Text("\(Int(selected.bounds.width.rounded())) × \(Int(selected.bounds.height.rounded()))")
                    .font(.callout.monospacedDigit())
            } else {
                ColorPicker(
                    "Color",
                    selection: Binding(
                        get: { Color(nsColor: model.color) },
                        set: { model.setColor(NSColor($0)) }
                    ), supportsOpacity: false
                ).labelsHidden().help(L10n.text("Color de anotación"))
                if model.sizeIsText {
                    HStack(spacing: 1) {
                        formatButton(L10n.text("Negrita"), "bold", model.textStyle.bold) { model.toggleStyle(\.bold) }
                        formatButton(L10n.text("Sombra"), "shadow", model.textStyle.shadow) {
                            model.toggleStyle(\.shadow)
                        }
                        formatButton("Emojis", "face.smiling", false, canvas.showEmojiPicker)
                    }
                } else {
                    Label(L10n.text("Grosor"), systemImage: "lineweight").foregroundStyle(.secondary).font(.callout)
                }
                Slider(
                    value: Binding(
                        get: { model.sizeIsText ? model.textSize : model.arrowSize },
                        set: { model.setSize($0) }
                    ), in: model.sizeIsText ? 12...120 : 2...30, step: 1, onEditingChanged: model.adjustSize
                )
                .frame(width: compact ? 60 : 96)
                .accessibilityLabel(model.sizeIsText ? L10n.text("Tamaño de texto") : L10n.text("Grosor de flecha"))
                .help(
                    model.sizeIsText
                        ? L10n.text("Tamaño del texto en píxeles") : L10n.text("Grosor de flecha en píxeles"))
                Text("\(Int(model.sizeIsText ? model.textSize : model.arrowSize))")
                    .font(.callout.monospacedDigit()).frame(width: 24)
            }
        }
        .padding(.horizontal, 10).frame(height: 40).glassSurface(13)
    }

    private func formatButton(_ title: String, _ icon: String, _ active: Bool, _ action: @escaping () -> Void)
        -> some View
    {
        Button(action: action) {
            Image(systemName: icon).frame(width: 28, height: 29)
                .background(active ? Color.accentColor.opacity(0.2) : .clear, in: RoundedRectangle(cornerRadius: 8))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).help(title).accessibilityLabel(title)
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private var history: some View {
        HStack(spacing: 0) {
            iconButton(L10n.text("Deshacer (⌘Z)"), "arrow.uturn.backward") {
                canvas.finishEditing()
                model.undo()
            }.disabled(!model.canUndo && !model.isEditingText)
            iconButton(L10n.text("Rehacer (⇧⌘Z)"), "arrow.uturn.forward") {
                canvas.finishEditing()
                model.redo()
            }.disabled(!model.canRedo || model.isEditingText)
            Divider().frame(height: 16)
            iconButton(L10n.text("Eliminar selección"), "trash") {
                canvas.finishEditing(cancel: true)
                model.deleteSelected()
            }.disabled(model.selectedID == nil && !model.isEditingText)
        }
        .padding(.horizontal, 5).frame(height: 40).glassSurface(13)
    }

    private func iconButton(_ title: String, _ symbol: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).frame(width: 32, height: 32).contentShape(Circle())
        }
        .buttonStyle(.borderless).accessibilityLabel(title).help(title)
    }
    private func saveButton(_ compact: Bool) -> some View {
        Button(action: onSave) {
            HStack(spacing: 5) {
                Image(systemName: "square.and.arrow.down")
                if !compact { Text(L10n.text("Guardar")) }
            }.frame(minHeight: 23)
        }
        .controlSize(.large).accessibilityLabel(L10n.text("Guardar PNG")).help(L10n.text("Guardar PNG (⌘S)"))
    }
    private var doneButton: some View {
        Button(action: onClose) {
            Label(L10n.text("Listo"), systemImage: "checkmark").frame(minHeight: 23)
        }.controlSize(.large).help(L10n.text("Cerrar y copiar al portapapeles"))
    }
}

@MainActor
final class EditorWindowController: NSWindowController, NSWindowDelegate {
    let model: EditorModel
    private let canvas: CanvasView
    private let settings: SettingsStore
    var didClose: (() -> Void)?
    private var copied = false

    init(image: CGImage, settings: SettingsStore) {
        model = EditorModel(image: image)
        canvas = CanvasView(model: model)
        self.settings = settings
        let screen = CaptureEngine.screenAtPointer()?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1280, height: 800)
        let maxWidth = max(640, screen.width - 64)
        let maxHeight = max(320, screen.height - 64)
        let ratio = min(1, (maxWidth - 32) / CGFloat(image.width), (maxHeight - 148) / CGFloat(image.height))
        let size = CGSize(
            width: min(maxWidth, max(640, CGFloat(image.width) * ratio + 32)),
            height: min(maxHeight, max(320, CGFloat(image.height) * ratio + 148)))
        let window = NSWindow(
            contentRect: CGRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered, defer: false)
        window.title = "MacShot"
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        window.isReleasedWhenClosed = false
        window.contentMinSize = CGSize(width: 640, height: 260)
        window.setFrameOrigin(CGPoint(x: screen.midX - size.width / 2, y: screen.midY - size.height / 2))
        super.init(window: window)
        window.delegate = self
        window.contentView = NSHostingView(
            rootView: EditorView(
                model: model, canvas: canvas,
                onSave: { [weak self] in
                    self?.save()
                }, onClose: { [weak self] in self?.window?.performClose(nil) }))
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is unsupported") }

    func updateLanguage() {
        model.objectWillChange.send()
        canvas.updateLanguage()
    }

    func pastePhoto() { canvas.pastePhoto(from: .general) }

    func save() {
        canvas.finishEditing()
        do {
            let image = try AnnotationRenderer.render(model.image, annotations: model.annotations)
            let url = try StorageManager.save(image, to: settings.directory)
            model.savedFilename = url.lastPathComponent
        } catch { present(error) }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if copied { return true }
        canvas.finishEditing()
        do {
            let image = try AnnotationRenderer.render(model.image, annotations: model.annotations)
            try ClipboardManager.copy(image)
            copied = true
            return true
        } catch {
            present(error)
            return false
        }
    }
    func windowWillClose(_ notification: Notification) { didClose?() }
    private func present(_ error: Error) {
        let alert = NSAlert(error: error)
        if let window, window.attachedSheet == nil { alert.beginSheetModal(for: window) } else { alert.runModal() }
    }
}
