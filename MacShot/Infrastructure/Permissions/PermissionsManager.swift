import AppKit
import CoreGraphics

@MainActor
enum PermissionsManager {
    static var authorized: Bool { CGPreflightScreenCaptureAccess() }
    static func request() -> Bool {
        authorized || CGRequestScreenCaptureAccess()
    }
    static func showScreenRecordingSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }
    static func explainDenied() {
        let alert = NSAlert()
        alert.messageText = L10n.text("Permiso de grabación de pantalla necesario")
        alert.informativeText = L10n.text(
            "Autoriza MacShot en Ajustes del Sistema → Privacidad y seguridad → Grabación de pantalla y audio del sistema, y vuelve a intentarlo. Puede que debas reabrir MacShot."
        )
        alert.addButton(withTitle: L10n.text("Abrir Ajustes del Sistema"))
        alert.addButton(withTitle: L10n.text("Cancelar"))
        if alert.runModal() == .alertFirstButtonReturn { showScreenRecordingSettings() }
    }
}
