import AppIntents
import AppKit

struct CaptureScreenIntent: AppIntent {
    static let title: LocalizedStringResource = "Capturar pantalla completa"
    static let description = IntentDescription("Captura el monitor bajo el puntero y abre el editor de MacShot.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresLocalDeviceAuthentication

    @available(macOS 26.0, *)
    static var supportedModes: IntentModes { .background }

    @MainActor
    func perform() async throws -> some IntentResult {
        try await AppCore.runShortcut(.fullScreen)
        return .result()
    }
}

struct CaptureRegionIntent: AppIntent {
    static let title: LocalizedStringResource = "Capturar una región"
    static let description = IntentDescription(
        "Abre el selector de región. Arrastra para capturar o pulsa Escape para cancelar.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresLocalDeviceAuthentication

    @available(macOS 26.0, *)
    static var supportedModes: IntentModes { .background }

    @MainActor
    func perform() async throws -> some IntentResult {
        try await AppCore.runShortcut(.region)
        return .result()
    }
}

struct MacShotShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: CaptureScreenIntent(),
            phrases: [
                "Captura la pantalla con \(.applicationName)",
                "Haz una captura de pantalla con \(.applicationName)",
                "Captura la pantalla completa con \(.applicationName)",
            ],
            shortTitle: "Capturar pantalla completa",
            systemImageName: "display"
        )
        AppShortcut(
            intent: CaptureRegionIntent(),
            phrases: [
                "Captura una región con \(.applicationName)",
                "Selecciona un área con \(.applicationName)",
                "Captura parte de la pantalla con \(.applicationName)",
            ],
            shortTitle: "Capturar una región",
            systemImageName: "rectangle.dashed"
        )
    }
}
