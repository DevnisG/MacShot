import AppKit
import Carbon

enum CaptureAction: UInt32, CaseIterable, Identifiable {
    case region = 1
    case fullScreen = 2
    case timed = 3
    var id: UInt32 { rawValue }
    var icon: String {
        switch self {
        case .region: "rectangle.dashed"
        case .fullScreen: "display"
        case .timed: "timer"
        }
    }
    var initial: Hotkey {
        switch self {
        case .region: .region
        case .fullScreen: .fullScreen
        case .timed: .timed
        }
    }
    var title: String {
        switch self {
        case .region: L10n.text("Capturar región")
        case .fullScreen: L10n.text("Capturar pantalla completa")
        case .timed: L10n.text("Capturar con temporizador")
        }
    }
    var preferenceKey: String {
        switch self {
        case .region: "regionHotkey"
        case .fullScreen: "fullHotkey"
        case .timed: "timedHotkey"
        }
    }
}

struct Hotkey: Codable, Equatable {
    var keyCode: UInt32
    var modifiers: UInt32
    var keyLabel: String
    static let region = Hotkey(keyCode: UInt32(kVK_ANSI_4), modifiers: UInt32(controlKey | shiftKey), keyLabel: "4")
    static let fullScreen = Hotkey(keyCode: UInt32(kVK_ANSI_3), modifiers: UInt32(controlKey | shiftKey), keyLabel: "3")
    static let timed = Hotkey(keyCode: UInt32(kVK_ANSI_S), modifiers: UInt32(controlKey | shiftKey), keyLabel: "S")

    enum Modifier: UInt32, CaseIterable {
        case control = 4096
        case option = 2048
        case shift = 512
        case command = 256
        var glyph: String {
            switch self {
            case .control: "⌃"
            case .option: "⌥"
            case .shift: "⇧"
            case .command: "⌘"
            }
        }
        var name: String {
            switch self {
            case .control: "Control"
            case .option: L10n.text("Opción")
            case .shift: L10n.text("Mayúsculas")
            case .command: L10n.text("Comando")
            }
        }
        var mask: NSEvent.ModifierFlags {
            switch self {
            case .control: .control
            case .option: .option
            case .shift: .shift
            case .command: .command
            }
        }
    }

    var activeModifiers: [Modifier] { Modifier.allCases.filter { modifiers & $0.rawValue != 0 } }
    var display: String { activeModifiers.map(\.glyph).joined() + keyLabel }
    var eventFlags: NSEvent.ModifierFlags { activeModifiers.reduce([]) { $0.union($1.mask) } }
    var matchesSave: Bool { eventFlags == .command && keyLabel.lowercased() == "s" }
    var isValid: Bool {
        modifiers & UInt32(cmdKey | optionKey | controlKey) != 0 && !keyLabel.isEmpty
    }

    func sameCombination(as other: Hotkey) -> Bool {
        keyCode == other.keyCode && modifiers == other.modifiers
    }

    static func from(_ event: NSEvent, fallback: UInt32) -> Hotkey? {
        let key = event.characters(byApplyingModifiers: []) ?? event.charactersIgnoringModifiers ?? ""
        return recorded(keyCode: event.keyCode, key: key, flags: event.modifierFlags, fallback: fallback)
    }

    static func recorded(keyCode: UInt16, key: String, flags: NSEvent.ModifierFlags, fallback: UInt32) -> Hotkey? {
        guard keyCode != kVK_Escape else { return nil }
        let held = Modifier.allCases.filter { flags.contains($0.mask) }.reduce(UInt32(0)) { $0 | $1.rawValue }

        let mods = held & UInt32(cmdKey | controlKey | optionKey) == 0 ? fallback : held
        let special: [UInt16: String] = [
            36: "↩", 48: "⇥", 49: "Space", 51: "⌫", 117: "⌦", 123: "←", 124: "→", 125: "↓", 126: "↑", 122: "F1",
            120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11",
            111: "F12",
        ]
        let label =
            special[keyCode]
            ?? {

                let raw = key.uppercased()
                return raw.unicodeScalars.allSatisfy { !CharacterSet.controlCharacters.contains($0) } ? raw : ""
            }()
        guard !label.isEmpty else { return nil }
        let result = Hotkey(keyCode: UInt32(keyCode), modifiers: mods, keyLabel: label)
        return result.isValid ? result : nil
    }
}

enum HotkeyError: LocalizedError {
    case unavailable(OSStatus)
    case duplicate, invalid
    var errorDescription: String? {
        switch self {
        case .unavailable(let status):
            String(format: L10n.text("No se pudo registrar el atajo (%d). Puede estar en uso."), status)
        case .invalid: L10n.text("Incluye Control, Opción o Comando en el atajo.")
        case .duplicate: L10n.text("Elige un atajo distinto para cada captura.")
        }
    }
}

@MainActor
final class HotkeyManager {
    private var refs: [CaptureAction: EventHotKeyRef] = [:]
    private var registered: [CaptureAction: Hotkey] = [:]
    private var eventHandler: EventHandlerRef?
    private var identifiers: [UInt32: CaptureAction] = [:]
    private var actionIDs: [CaptureAction: UInt32] = [:]
    private var nextID: UInt32 = 1
    private let signature: OSType = 0x4D53_4854
    var onCapture: ((CaptureAction) -> Void)?

    init() {
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, userData in
                guard let event, let userData else { return OSStatus(eventNotHandledErr) }
                var hotkeyID = EventHotKeyID()
                let result = GetEventParameter(
                    event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                    MemoryLayout<EventHotKeyID>.size, nil, &hotkeyID)
                guard result == noErr, hotkeyID.signature == 0x4D53_4854 else { return OSStatus(eventNotHandledErr) }
                let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()
                let identifier = hotkeyID.id
                DispatchQueue.main.async {
                    if let action = manager.identifiers[identifier] { manager.onCapture?(action) }
                }
                return noErr
            }, 1, &event, Unmanaged.passUnretained(self).toOpaque(), &eventHandler)
    }

    func install(_ hotkey: Hotkey, for action: CaptureAction) throws {
        guard hotkey.isValid else { throw HotkeyError.invalid }
        if let current = registered[action], current.sameCombination(as: hotkey) { return }
        if registered.contains(where: { $0.key != action && $0.value.sameCombination(as: hotkey) }) {
            throw HotkeyError.duplicate
        }
        var newRef: EventHotKeyRef?
        let identifier = nextID
        nextID &+= 1
        let id = EventHotKeyID(signature: signature, id: identifier)
        let status = RegisterEventHotKey(hotkey.keyCode, hotkey.modifiers, id, GetApplicationEventTarget(), 0, &newRef)
        guard status == noErr, let newRef else { throw HotkeyError.unavailable(status) }
        if let oldRef = refs[action] { UnregisterEventHotKey(oldRef) }
        if let oldID = actionIDs[action] { identifiers.removeValue(forKey: oldID) }
        identifiers[identifier] = action
        actionIDs[action] = identifier
        refs[action] = newRef
        registered[action] = hotkey
    }
    func shutdown() {
        refs.values.forEach { UnregisterEventHotKey($0) }
        refs.removeAll()
        registered.removeAll()
        identifiers.removeAll()
        actionIDs.removeAll()
        if let eventHandler {
            RemoveEventHandler(eventHandler)
            self.eventHandler = nil
        }
    }
}
