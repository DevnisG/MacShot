import AppKit
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @ObservedObject var store: SettingsStore

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                BrandLabel(compact: false, subtitle: L10n.text("Preferencias"))
                Spacer()
                HStack(spacing: 3) {
                    ForEach(SettingsPane.allCases, id: \.self) { pane in
                        ToolTab(title: L10n.text(pane.rawValue), icon: pane.icon, active: store.pane == pane) {
                            store.cancelRecording()
                            store.pane = pane
                        }
                    }
                }
                .padding(4)
                .glassSurface(13)
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .glassSurface(22, glow: 0.16)
            .padding(.horizontal, 28)
            Group {
                switch store.pane {
                case .general: general
                case .keyboard: keyboard
                case .siri: siri
                case .about: about
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.horizontal, 28)
            AppFooter().id(store.language)
        }
        .padding(.top, 18)
        .frame(width: 720, height: 540)
        .environment(\.locale, Locale(identifier: store.language.rawValue))
        .background(WindowSurface())
        .onAppear { refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refresh()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in
            if store.recording != nil { store.cancelRecording() }
        }
        .onDisappear { store.cancelRecording() }
        .alert(
            "MacShot",
            isPresented: Binding(get: { store.errorMessage != nil }, set: { if !$0 { store.errorMessage = nil } })
        ) {
            Button(L10n.text("Aceptar"), role: .cancel) { store.errorMessage = nil }
        } message: {
            Text(store.errorMessage ?? "")
        }
    }

    private func sectionTitle(_ title: String, _ icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.headline).foregroundStyle(.secondary)
            .padding(.horizontal, 4).accessibilityAddTraits(.isHeader)
    }

    private func rowTitle(_ title: String, _ icon: String, _ tint: Color, detail: String? = nil) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(tint.gradient, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.body.weight(.medium))
                if let detail {
                    Text(detail).font(.callout).foregroundStyle(.secondary)
                        .lineLimit(1).truncationMode(.middle).help(detail)
                }
            }
        }
    }

    private var general: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle(L10n.text("Capturas y sistema"), "macwindow")
            group {
                HStack {
                    rowTitle(
                        L10n.text("Idioma"), "globe", .indigo, detail: L10n.text("Elegí el idioma de la interfaz."))
                    Spacer()
                    Picker(L10n.text("Idioma"), selection: $store.language) {
                        ForEach(AppLanguage.allCases) { language in
                            Text(language.displayName).tag(language)
                        }
                    }.labelsHidden().frame(width: 150)
                }
                Divider()
                HStack(spacing: 12) {
                    rowTitle(
                        L10n.text("Sonido de captura"), "speaker.wave.2.fill", .pink,
                        detail: L10n.text("Se reproduce al completar una captura."))
                    Spacer()
                    Picker(L10n.text("Sonido"), selection: $store.selectedSound) {
                        ForEach(CaptureSound.allCases) { sound in
                            Text(sound.title).tag(sound)
                        }
                    }
                    .labelsHidden().frame(width: 120).id(store.language)
                    .disabled(!store.soundEnabled)
                    Button(action: store.playCaptureSound) {
                        Image(systemName: "speaker.wave.2").frame(width: 24, height: 24)
                    }
                    .buttonStyle(.plain).foregroundStyle(.secondary)
                    .help(L10n.text("Probar sonido")).accessibilityLabel(L10n.text("Probar sonido"))
                    .disabled(!store.soundEnabled)
                    Toggle(L10n.text("Sonido de captura"), isOn: $store.soundEnabled)
                        .labelsHidden().toggleStyle(.switch).controlSize(.small)
                }
                Divider()
                HStack(spacing: 12) {
                    rowTitle(
                        L10n.text("Carpeta de capturas"), "folder.fill", .blue,
                        detail: (store.directory.path as NSString).abbreviatingWithTildeInPath)
                    Spacer()
                    Button(L10n.text("Restablecer carpeta"), systemImage: "arrow.counterclockwise") {
                        store.setDirectory(StorageManager.defaultDirectory)
                    }
                    .labelStyle(.iconOnly).buttonStyle(.borderless).help(L10n.text("Restablecer carpeta"))
                    .disabled(store.directory == StorageManager.defaultDirectory)
                    Button(L10n.text("Elegir…"), action: chooseFolder).glassAction()
                }
                Divider()
                HStack {
                    rowTitle(L10n.text("Abrir al iniciar sesión"), "power", .indigo)
                    Spacer()
                    if store.loginStatus == .requiresApproval {
                        Button(L10n.text("Autorizar…")) { SMAppService.openSystemSettingsLoginItems() }.glassAction()
                    }
                    Toggle(
                        L10n.text("Abrir al iniciar sesión"),
                        isOn: Binding(
                            get: { store.loginStatus == .enabled || store.loginStatus == .requiresApproval },
                            set: { enabled in
                                do { try store.setLogin(enabled) } catch {
                                    store.errorMessage = error.localizedDescription
                                }
                            }
                        )
                    ).labelsHidden().toggleStyle(.switch)
                }
                Divider()
                HStack {
                    rowTitle(
                        L10n.text("Grabación de pantalla"), "macwindow", .teal,
                        detail: store.screenAccess ? nil : L10n.text("MacShot necesita permiso para capturar."))
                    Spacer()
                    if store.screenAccess {
                        Label(L10n.text("Permitida"), systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Button(L10n.text("Abrir Ajustes…")) { PermissionsManager.showScreenRecordingSettings() }
                            .glassAction()
                    }
                }
            }
            Label(L10n.text("Al cerrar se copia la imagen. Usá ⌘S para guardar un PNG."), systemImage: "clipboard")
                .font(.callout).foregroundStyle(.secondary).padding(.horizontal, 4)
        }
    }

    private var keyboard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle(L10n.text("Atajos globales"), "keyboard")
            group {
                shortcutRow(.region)
                Divider()
                shortcutRow(.fullScreen)
                Divider()
                shortcutRow(.timed)
            }
            if store.recording != nil {
                HStack(spacing: 6) {
                    ForEach(Hotkey.Modifier.allCases, id: \.self) { modifier in
                        let active = store.draft.modifiers & modifier.rawValue != 0
                        Button {
                            store.draft.modifiers ^= modifier.rawValue
                        } label: {
                            Text(modifier.glyph).font(.title3.weight(.medium)).frame(width: 30, height: 23)
                        }
                        .buttonStyle(.bordered).tint(active ? Color.accentColor : .secondary)
                        .background(
                            active ? Color.accentColor.opacity(0.18) : .clear, in: RoundedRectangle(cornerRadius: 8)
                        )
                        .accessibilityLabel(modifier.name).accessibilityAddTraits(active ? .isSelected : [])
                        .help(modifier.name)
                    }
                    Spacer()
                    Button(L10n.text("Cancelar")) { store.cancelRecording() }.glassAction()
                    Button(L10n.text("Aplicar")) { store.applyRecording() }.glassAction(prominent: true).disabled(
                        !store.draft.isValid)
                }
                Text(
                    store.draft.isValid
                        ? L10n.text("Pulsá una letra o la combinación completa. Esc cancela.")
                        : L10n.text("Elegí Control, Opción o Comando para conservar la escritura normal.")
                )
                .foregroundStyle(.secondary)
            } else {
                Label(
                    L10n.text("Hacé clic en un atajo y pulsá una letra o una combinación de teclas."),
                    systemImage: "keyboard"
                )
                .font(.callout).foregroundStyle(.secondary).padding(.horizontal, 4)
                ForEach(CaptureAction.allCases) { action in
                    if let error = store.shortcutErrors[action] {
                        Text(action.title + " · " + error).font(.caption).foregroundStyle(.red)
                    }
                }
            }
        }
    }

    private func shortcutRow(_ action: CaptureAction) -> some View {
        let editing = store.recording == action
        let shortcut = editing ? store.draft : store.shortcut(for: action)
        return HStack(spacing: 10) {
            rowTitle(
                action.title, action.icon, action == .timed ? .orange : (action == .region ? .blue : .indigo),
                detail: action == .timed ? L10n.text("Soltá el atajo y pulsá un número. 0 son 10 segundos.") : nil)
            Spacer()
            Button {
                if editing { store.cancelRecording() } else { store.beginRecording(action) }
            } label: {
                HStack(spacing: 4) {
                    ForEach(shortcut.activeModifiers, id: \.self) { modifier in keycap(modifier.glyph) }
                    keycap(shortcut.keyLabel)
                    Image(systemName: editing ? "keyboard" : "pencil")
                        .foregroundStyle(editing ? Color.accentColor : .secondary).padding(.leading, 4)
                }
                .padding(5)
                .background(editing ? Color.accentColor.opacity(0.16) : .clear, in: RoundedRectangle(cornerRadius: 10))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain).help(L10n.text("Cambiar atajo"))
            .accessibilityLabel(L10n.text("Cambiar atajo de ") + action.title).accessibilityValue(shortcut.display)
            Button(L10n.text("Restablecer"), systemImage: "arrow.counterclockwise") {
                store.cancelRecording()
                do { try store.setShortcut(action.initial, action: action) } catch {
                    store.errorMessage = error.localizedDescription
                }
            }
            .labelStyle(.iconOnly).buttonStyle(.borderless)
            .help(L10n.text("Restablecer ") + action.initial.display)
            .disabled(store.shortcut(for: action) == action.initial && store.shortcutErrors[action] == nil)
        }
    }

    private func keycap(_ text: String) -> some View {
        Text(text).font(.system(size: 14, weight: .medium, design: .rounded))
            .padding(.horizontal, 5).frame(minWidth: 25, minHeight: 25)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(.primary.opacity(0.12), lineWidth: 1))
            .shadow(color: .black.opacity(0.08), radius: 1, y: 1)
    }

    private var siri: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle(L10n.text("Capturar con Siri"), "waveform")
            group {
                rowTitle(
                    L10n.text("«Siri, captura la pantalla»"), "display", .indigo, detail: L10n.text("Pantalla completa")
                )
                Divider()
                rowTitle(
                    L10n.text("«Siri, captura una región»"), "rectangle.dashed", .blue,
                    detail: L10n.text("Selección con el cursor"))
            }
            Text(
                L10n.text(
                    "En Atajos, creá un atajo por cada acción de MacShot. Usá como nombre la frase que sigue a «Siri» y probalo con el botón de reproducción."
                )
            )
            .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Spacer()
                if !store.screenAccess {
                    Button(L10n.text("Revisar permiso de pantalla…")) {
                        PermissionsManager.showScreenRecordingSettings()
                    }
                    .glassAction()
                }
                Button(L10n.text("Abrir Atajos"), systemImage: "arrow.up.forward.app") {
                    if let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.shortcuts") {
                        NSWorkspace.shared.openApplication(at: app, configuration: .init())
                    }
                }.glassAction(prominent: true)
            }
        }
    }

    private var about: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle(L10n.text("Acerca de MacShot"), "info.circle")
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 12) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable().scaledToFit()
                        .frame(width: 44, height: 44)
                        .accessibilityHidden(true)
                    Text("MacShot").font(.title3.bold())
                    Spacer()
                    Text(AppIdentity.version)
                        .font(.subheadline.monospacedDigit())
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(.cyan.opacity(0.1), in: Capsule())
                        .accessibilityLabel(L10n.text("Versión ") + AppIdentity.version)
                }
                Divider()
                aboutRow(L10n.text("Desarrollador"), AppIdentity.author)
                aboutRow(L10n.text("Fecha de versión"), AppIdentity.releaseDate)
                aboutRow(L10n.text("Licencia"), "MIT")
                Divider()
                HStack {
                    GitHubProfile().id(store.language)
                    Spacer()
                    Text(AppIdentity.copyright).font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(18)
            .glassSurface(22)
        }
    }

    private func aboutRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(.secondary)
            Spacer()
            Text(value).textSelection(.enabled)
        }
        .font(.subheadline)
    }

    private func group<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12, content: content)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .glassSurface(18, glow: 0.1)
    }

    private func refresh() {
        store.refreshLoginStatus()
        store.screenAccess = PermissionsManager.authorized
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = store.directory
        panel.prompt = L10n.text("Elegir")
        if panel.runModal() == .OK, let url = panel.url { store.setDirectory(url) }
    }
}
