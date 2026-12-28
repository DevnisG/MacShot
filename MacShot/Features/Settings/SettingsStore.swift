import AppKit
import Combine
import ServiceManagement

enum SettingsPane: String, CaseIterable {
    case general = "General"
    case keyboard = "Atajos"
    case siri = "Siri"
    case about = "Acerca de"
    var icon: String {
        switch self {
        case .general: "gearshape"
        case .keyboard: "keyboard"
        case .siri: "waveform"
        case .about: "info.circle"
        }
    }
}

@MainActor
final class SettingsStore: ObservableObject {
    private let defaults: UserDefaults
    var languageChanged: (() -> Void)?
    @Published var language: AppLanguage {
        didSet {
            defaults.set(language.rawValue, forKey: AppLanguage.preferenceKey)
            languageChanged?()
        }
    }
    @Published var soundEnabled: Bool {
        didSet { defaults.set(soundEnabled, forKey: "captureSoundEnabled") }
    }
    @Published var selectedSound: CaptureSound {
        didSet { defaults.set(selectedSound.rawValue, forKey: "captureSound") }
    }
    private var playingSound: NSSound?

    func playCaptureSound() {
        guard soundEnabled, let sound = NSSound(named: NSSound.Name(selectedSound.rawValue)) else { return }
        playingSound?.stop()
        playingSound = sound
        sound.volume = 0.18
        sound.play()
    }

    @Published private(set) var directory: URL
    @Published private(set) var regionHotkey: Hotkey
    @Published private(set) var fullHotkey: Hotkey
    @Published private(set) var loginStatus: SMAppService.Status = .notRegistered
    @Published var shortcutErrors: [CaptureAction: String] = [:]
    @Published var pane: SettingsPane = .general
    @Published var draft = Hotkey.region
    @Published var recording: CaptureAction?
    @Published var errorMessage: String?
    @Published var screenAccess = PermissionsManager.authorized
    var monitor: Any?
    var updateHotkey: ((CaptureAction, Hotkey) throws -> Void)?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        language = AppLanguage.read(from: defaults)
        soundEnabled = defaults.object(forKey: "captureSoundEnabled") as? Bool ?? true
        selectedSound = CaptureSound(rawValue: defaults.string(forKey: "captureSound") ?? "") ?? .tink
        if let path = defaults.string(forKey: "captureDirectory"), !path.isEmpty {
            directory = URL(fileURLWithPath: path, isDirectory: true)
        } else {
            directory = StorageManager.defaultDirectory
        }
        regionHotkey =
            defaults.data(forKey: "regionHotkey").flatMap { try? JSONDecoder().decode(Hotkey.self, from: $0) }
            ?? .region
        fullHotkey =
            defaults.data(forKey: "fullHotkey").flatMap { try? JSONDecoder().decode(Hotkey.self, from: $0) }
            ?? .fullScreen
        refreshLoginStatus()
    }
    func shortcut(for action: CaptureAction) -> Hotkey { action == .region ? regionHotkey : fullHotkey }
    func setDirectory(_ url: URL) {
        directory = url
        defaults.set(url.path, forKey: "captureDirectory")
    }
    func setShortcut(_ hotkey: Hotkey, action: CaptureAction) throws {
        guard hotkey.isValid else { throw HotkeyError.invalid }
        let other = shortcut(for: action == .region ? .fullScreen : .region)
        guard !hotkey.sameCombination(as: other) else { throw HotkeyError.duplicate }
        try updateHotkey?(action, hotkey)
        let key = action == .region ? "regionHotkey" : "fullHotkey"
        defaults.set(try JSONEncoder().encode(hotkey), forKey: key)
        if action == .region { regionHotkey = hotkey } else { fullHotkey = hotkey }
        shortcutErrors[action] = nil
    }
    func beginRecording(_ action: CaptureAction) {
        cancelRecording()
        recording = action
        draft = shortcut(for: action)
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.recording != nil else { return event }
            guard !event.isARepeat else { return nil }
            if event.keyCode == 53 {
                self.cancelRecording()
                return nil
            }
            if event.keyCode == 36, event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty {
                self.applyRecording()
                return nil
            }
            if let hotkey = Hotkey.from(event, fallback: self.draft.modifiers) {
                self.draft = hotkey
                self.applyRecording()
            } else {
                NSSound.beep()
            }
            return nil
        }
    }
    func applyRecording() {
        guard let recording else { return }
        do { try setShortcut(draft, action: recording) } catch { errorMessage = error.localizedDescription }
        cancelRecording()
    }
    func cancelRecording() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        recording = nil
    }

    func refreshLoginStatus() { loginStatus = SMAppService.mainApp.status }
    func setLogin(_ enabled: Bool) throws {
        defer { refreshLoginStatus() }
        if enabled {
            if loginStatus != .enabled && loginStatus != .requiresApproval { try SMAppService.mainApp.register() }
        } else if loginStatus == .enabled || loginStatus == .requiresApproval {
            try SMAppService.mainApp.unregister()
        }
    }
}
