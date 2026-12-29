import AppKit
import SwiftUI

@main
struct MacShotApp: App {
    @NSApplicationDelegateAdaptor(AppCore.self) private var core

    var body: some Scene {
        Settings { SettingsView(store: core.settings) }
            .commandsRemoved()
    }
}

@MainActor
final class AppCore: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    private static weak var liveInstance: AppCore?
    override init() {
        super.init()
        Self.liveInstance = self
    }

    let settings = SettingsStore()
    private let hotkeys = HotkeyManager()
    private let overlay = CaptureOverlay()
    private var menuBar: MenuBar?
    private var editors: [EditorWindowController] = []
    private var preferences: NSWindowController?
    private var capturing = false
    private var timerPanel: DelayPanel?
    private var timerTask: Task<Void, Never>?

    func applicationDidFinishLaunching(_ notification: Notification) {
        installMainMenu()
        MacShotShortcuts.updateAppShortcutParameters()
        menuBar = MenuBar(target: self)
        settings.languageChanged = { [weak self] in
            guard let self else { return }
            self.installMainMenu()
            self.menuBar?.rebuild(target: self)
            self.preferences?.window?.title = L10n.text("Preferencias de MacShot")
            for editor in self.editors { editor.updateLanguage() }
        }
        hotkeys.onCapture = { [weak self] action in
            guard let self else { return }
            if self.settings.recording != nil {
                self.settings.draft = self.settings.shortcut(for: action)
                self.settings.applyRecording()
            } else if self.settings.shortcut(for: action).matchesSave, let editor = self.activeEditor {
                editor.save()
            } else {
                self.startCapture(action, fromMenu: false)
            }
        }
        for action in CaptureAction.allCases {
            do { try hotkeys.install(settings.shortcut(for: action), for: action) } catch {
                settings.shortcutErrors[action] = error.localizedDescription
            }
        }
        settings.updateHotkey = { [weak self] action, hotkey in
            guard let self else { return }
            try self.hotkeys.install(hotkey, for: action)
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.menuBar?.updateShortcuts(self.settings)
            }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        guard !flag, !capturing else { return true }
        openSettings()
        return false
    }

    @objc func captureRegion() { startCapture(.region, fromMenu: true) }
    @objc func captureFullScreen() { startCapture(.fullScreen, fromMenu: true) }
    @objc func captureWithTimer() { startCapture(.timed, fromMenu: true) }

    private enum RequestError: LocalizedError {
        case unavailable, busy, denied
        var errorDescription: String? {
            switch self {
            case .unavailable: L10n.text("Abre MacShot y vuelve a intentarlo.")
            case .busy: L10n.text("Hay una captura en curso. Termínala antes de iniciar otra.")
            case .denied: L10n.text("Autoriza la grabación de pantalla de MacShot en Ajustes del Sistema.")
            }
        }
    }

    @MainActor
    static func runShortcut(_ action: CaptureAction) async throws {
        guard let core = liveInstance else { throw RequestError.unavailable }
        try await core.capture(action, delay: .milliseconds(350))
    }

    private func startCapture(_ action: CaptureAction, fromMenu: Bool, seconds: Int? = nil) {
        if timerTask != nil, action == .timed || action == .region {
            cancelTimer()
            return
        }
        guard !capturing else { return }
        let task = Task { @MainActor in
            defer { if action == .timed { timerTask = nil } }
            do {
                try await capture(action, delay: fromMenu ? .milliseconds(100) : .zero, seconds: seconds)
            } catch RequestError.denied {
                PermissionsManager.explainDenied()
            } catch RequestError.busy { return } catch is CancellationError { return } catch { showError(error) }
        }
        if action == .timed { timerTask = task }
    }

    private func cancelTimer() {
        timerTask?.cancel()
        timerPanel?.finish(nil)
    }

    private func chooseDelay() async throws -> Int {
        guard let screen = CaptureEngine.screenAtPointer() else { throw CaptureFailure.noDisplay }
        let panel = DelayPanel()
        timerPanel = panel
        defer { timerPanel = nil }
        return try await panel.choose(on: screen)
    }

    private func capture(_ action: CaptureAction, delay: Duration, seconds: Int? = nil) async throws {
        guard !capturing else { throw RequestError.busy }
        capturing = true
        do {
            guard PermissionsManager.request() else {
                NSApp.activate(ignoringOtherApps: true)
                throw RequestError.denied
            }
            if delay > .zero { try await Task.sleep(for: delay) }
            try Task.checkCancellation()
            switch action {
            case .region:
                overlay.begin { [weak self] selection in
                    guard let self else { return }
                    switch selection {
                    case nil:
                        self.capturing = false
                    case .timed(let seconds):
                        self.capturing = false
                        self.startCapture(.timed, fromMenu: false, seconds: seconds)
                    case .region(let rect):
                        Task { @MainActor in
                            defer { self.capturing = false }
                            do {
                                try await Task.sleep(for: .milliseconds(130))
                                let image = try await CaptureEngine.capture(region: rect)
                                self.showEditor(image)
                            } catch { self.showError(error) }
                        }
                    }
                }
            case .fullScreen, .timed:
                if action == .timed {
                    let interval: Int
                    if let seconds { interval = seconds } else { interval = try await chooseDelay() }
                    try await CaptureDelay.wait(seconds: interval) { menuBar?.showCountdown($0, settings: settings) }
                }
                try Task.checkCancellation()
                guard let screen = CaptureEngine.screenAtPointer() else { throw CaptureFailure.noDisplay }
                let image = try await CaptureEngine.capture(region: screen.frame)
                try Task.checkCancellation()
                showEditor(image)
                capturing = false
            }
        } catch {
            capturing = false
            throw error
        }
    }

    private func showEditor(_ image: CGImage) {
        settings.playCaptureSound()
        let controller = EditorWindowController(image: image, settings: settings)
        controller.didClose = { [weak self, weak controller] in
            guard let self, let controller else { return }
            self.editors.removeAll { $0 === controller }
        }
        editors.append(controller)
        NSApp.activate(ignoringOtherApps: true)
        controller.showWindow(nil)
        controller.window?.makeKeyAndOrderFront(nil)
    }

    @objc func openFolder() {
        do {
            try StorageManager.ensureDirectory(settings.directory)
            NSWorkspace.shared.open(settings.directory)
        } catch { showError(error) }
    }

    @objc func openAbout() {
        settings.cancelRecording()
        settings.pane = .about
        openSettings()
    }

    @objc func openSettings() {
        settings.refreshLoginStatus()
        settings.screenAccess = PermissionsManager.authorized
        if preferences == nil {
            let host = NSHostingController(rootView: SettingsView(store: settings))
            let window = NSWindow(contentViewController: host)
            window.title = L10n.text("Preferencias de MacShot")
            window.styleMask = [.titled, .closable, .fullSizeContentView]
            window.titleVisibility = .hidden
            window.isMovableByWindowBackground = true
            window.titlebarAppearsTransparent = true
            window.titlebarSeparatorStyle = .none
            window.setContentSize(host.view.fittingSize)
            window.isReleasedWhenClosed = false
            window.center()
            preferences = NSWindowController(window: window)
        }
        NSApp.activate(ignoringOtherApps: true)
        preferences?.showWindow(nil)
        preferences?.window?.makeKeyAndOrderFront(nil)
    }

    private var activeEditor: EditorWindowController? {
        editors.first { $0.window === NSApp.keyWindow && $0.window?.attachedSheet == nil }
    }
    @objc private func pasteContent() {
        if let text = NSApp.keyWindow?.firstResponder as? NSTextView {
            text.paste(nil)
        } else {
            activeEditor?.pastePhoto()
        }
    }
    @objc private func saveEditor() { activeEditor?.save() }
    @objc private func undoEditor() {
        if let text = NSApp.keyWindow?.firstResponder as? NSTextView {
            text.undoManager?.undo()
        } else {
            activeEditor?.model.undo()
        }
    }
    @objc private func redoEditor() {
        if let text = NSApp.keyWindow?.firstResponder as? NSTextView {
            text.undoManager?.redo()
        } else {
            activeEditor?.model.redo()
        }
    }
    @objc private func deleteAnnotation() { activeEditor?.model.deleteSelected() }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case #selector(pasteContent): return activeEditor != nil || NSApp.keyWindow?.firstResponder is NSTextView
        case #selector(saveEditor): return activeEditor != nil
        case #selector(undoEditor):
            return (NSApp.keyWindow?.firstResponder as? NSTextView)?.undoManager?.canUndo ?? activeEditor?.model.canUndo
                ?? false
        case #selector(redoEditor):
            return (NSApp.keyWindow?.firstResponder as? NSTextView)?.undoManager?.canRedo ?? activeEditor?.model.canRedo
                ?? false
        case #selector(deleteAnnotation): return activeEditor?.model.selectedID != nil
        default: return true
        }
    }

    private func installMainMenu() {
        let main = NSMenu()
        func submenu(_ title: String) -> NSMenu {
            let item = NSMenuItem()
            let menu = NSMenu(title: title)
            item.submenu = menu
            main.addItem(item)
            return menu
        }
        func command(
            _ menu: NSMenu, _ title: String, _ action: Selector, _ key: String, _ target: AnyObject? = nil,
            modifiers: NSEvent.ModifierFlags = [.command]
        ) {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
            item.keyEquivalentModifierMask = modifiers
            item.target = target
            menu.addItem(item)
        }
        let app = submenu("MacShot")
        command(app, L10n.text("Acerca de MacShot"), #selector(openAbout), "", self)
        command(app, L10n.text("Preferencias…"), #selector(openSettings), ",", self)
        app.addItem(.separator())
        command(app, L10n.text("Salir de MacShot"), #selector(NSApplication.terminate(_:)), "q", NSApp)
        let file = submenu(L10n.text("Archivo"))
        command(file, L10n.text("Guardar"), #selector(saveEditor), "s", self)
        command(file, L10n.text("Cerrar"), #selector(NSWindow.performClose(_:)), "w")
        let edit = submenu(L10n.text("Edición"))
        command(edit, L10n.text("Deshacer"), #selector(undoEditor), "z", self)
        command(edit, L10n.text("Rehacer"), #selector(redoEditor), "z", self, modifiers: [.command, .shift])
        edit.addItem(.separator())
        command(edit, L10n.text("Cortar"), #selector(NSText.cut(_:)), "x")
        command(edit, L10n.text("Copiar"), #selector(NSText.copy(_:)), "c")
        command(edit, L10n.text("Pegar"), #selector(pasteContent), "v", self)
        command(edit, L10n.text("Seleccionar todo"), #selector(NSText.selectAll(_:)), "a")
        command(edit, L10n.text("Eliminar anotación"), #selector(deleteAnnotation), "", self)
        NSApp.mainMenu = main
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        cancelTimer()
        overlay.cancel()

        let active = activeEditor
        let sorted = editors.filter { $0 !== active } + (active.map { [$0] } ?? [])
        for controller in sorted {
            guard let window = controller.window, controller.windowShouldClose(window) else { return .terminateCancel }
            window.close()
        }
        return .terminateNow
    }
    func applicationWillTerminate(_ notification: Notification) { hotkeys.shutdown() }
    private func showError(_ error: Error) {
        NSApp.activate(ignoringOtherApps: true)
        NSAlert(error: error).runModal()
    }
}
