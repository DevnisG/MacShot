import AppKit
import SwiftUI

@MainActor
final class MenuBar {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var regionItem = NSMenuItem()
    private var screenItem = NSMenuItem()
    private var timerItem = NSMenuItem()
    private let icon = NSImage(named: "MenuBarIcon")
    private var remaining: Int?

    init(target: AppCore) {
        icon?.accessibilityDescription = "MacShot"
        item.button?.image = icon
        item.button?.toolTip = "MacShot"
        rebuild(target: target)
    }

    func rebuild(target: AppCore) {
        let menu = NSMenu()
        let header = NSMenuItem()
        let brand = BrandLabel(compact: true, subtitle: AppIdentity.version)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12).padding(.vertical, 7)
        let host = NSHostingView(rootView: brand)
        host.frame.size = host.fittingSize
        host.autoresizingMask = [.width]
        header.view = host
        menu.addItem(header)
        menu.addItem(.separator())
        regionItem = NSMenuItem(
            title: L10n.text("Capturar región"), action: #selector(AppCore.captureRegion), keyEquivalent: "")
        screenItem = NSMenuItem(
            title: L10n.text("Capturar pantalla completa"), action: #selector(AppCore.captureFullScreen),
            keyEquivalent: "")
        timerItem = NSMenuItem(title: "", action: #selector(AppCore.captureWithTimer), keyEquivalent: "")
        for entry in [regionItem, screenItem, timerItem] {
            entry.target = target
            menu.addItem(entry)
        }
        regionItem.image = NSImage(systemSymbolName: CaptureAction.region.icon, accessibilityDescription: nil)
        screenItem.image = NSImage(systemSymbolName: CaptureAction.fullScreen.icon, accessibilityDescription: nil)
        timerItem.image = NSImage(systemSymbolName: CaptureAction.timed.icon, accessibilityDescription: nil)
        menu.addItem(.separator())
        let folder = NSMenuItem(
            title: L10n.text("Abrir carpeta de capturas"), action: #selector(AppCore.openFolder), keyEquivalent: "")
        folder.image = NSImage(systemSymbolName: "folder", accessibilityDescription: nil)
        folder.target = target
        menu.addItem(folder)
        let preferences = NSMenuItem(
            title: L10n.text("Preferencias…"), action: #selector(AppCore.openSettings), keyEquivalent: ",")
        preferences.image = NSImage(systemSymbolName: "slider.horizontal.3", accessibilityDescription: nil)
        preferences.target = target
        menu.addItem(preferences)
        let about = NSMenuItem(
            title: L10n.text("Acerca de MacShot"), action: #selector(AppCore.openAbout), keyEquivalent: "")
        about.image = NSImage(systemSymbolName: "info.circle", accessibilityDescription: nil)
        about.target = target
        menu.addItem(about)
        menu.addItem(.separator())
        let quit = NSMenuItem(
            title: L10n.text("Salir de MacShot"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.image = NSImage(systemSymbolName: "power", accessibilityDescription: nil)
        quit.target = NSApp
        menu.addItem(quit)
        item.menu = menu
        updateShortcuts(target.settings)
    }

    func showCountdown(_ seconds: Int?, settings: SettingsStore) {
        remaining = seconds
        if let seconds {
            let label = String(format: L10n.text("Captura en %d s"), seconds)
            item.button?.image = NSImage(systemSymbolName: "\(seconds).circle.fill", accessibilityDescription: label)
            item.button?.toolTip = label
        } else {
            item.button?.image = icon
            item.button?.toolTip = "MacShot"
        }
        updateShortcuts(settings)
    }

    func updateShortcuts(_ settings: SettingsStore) {
        for (action, entry) in [(CaptureAction.region, regionItem), (.fullScreen, screenItem), (.timed, timerItem)] {
            let shortcut = settings.shortcut(for: action)
            let label = shortcut.keyLabel.lowercased()
            let useEquivalent = label.count == 1 && (label.first?.isLetter == true || label.first?.isNumber == true)
            let title = action == .timed && remaining != nil ? L10n.text("Cancelar temporizador") : action.title
            entry.title = useEquivalent ? title : title + "   " + shortcut.display
            entry.keyEquivalent = useEquivalent ? label : ""
            entry.keyEquivalentModifierMask = shortcut.eventFlags
        }
    }
}
