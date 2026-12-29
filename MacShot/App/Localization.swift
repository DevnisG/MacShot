import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case spanish = "es"
    case english = "en"

    static let preferenceKey = "macShotLanguage"
    static var current: AppLanguage { read(from: .standard) }

    static func read(from defaults: UserDefaults) -> AppLanguage {
        AppLanguage(rawValue: defaults.string(forKey: preferenceKey) ?? "") ?? .spanish
    }

    var id: String { rawValue }
    var displayName: String { self == .spanish ? "Español" : "English" }
}

enum L10n {
    static func text(_ key: String, language: AppLanguage = .current) -> String {
        language == .english ? english[key] ?? key : key
    }

    private static let english: [String: String] = [
        "Abre MacShot y vuelve a intentarlo.": "Open MacShot and try again.",
        "Abrir Ajustes del Sistema": "Open System Settings",
        "Abrir Ajustes…": "Open Settings…",
        "Abrir al iniciar sesión": "Launch at login",
        "Abrir Atajos": "Open Shortcuts",
        "Abrir carpeta de capturas": "Open screenshots folder",
        "Aceptar": "OK",
        "Acerca de": "About",
        "Acerca de MacShot": "About MacShot",
        "Al cerrar se copia la imagen. Usá ⌘S para guardar un PNG.":
            "Closing the editor copies the image. Press ⌘S to save a PNG.",
        "Aplicar": "Apply",
        "Archivo": "File",
        "Arrastrá el área a conservar": "Drag to select the area to keep",
        "Arrastrá la esquina para cambiar el tamaño": "Drag the corner to resize",
        "Arrastrá para capturar": "Drag to capture",
        "Arrastrá para dibujar una flecha": "Drag to draw an arrow",
        "Arrastrá para recortar · Esc cancela": "Drag to crop · Esc cancels",
        "Atajos": "Shortcuts",
        "Atajos globales": "Global shortcuts",
        "Autoriza la grabación de pantalla de MacShot en Ajustes del Sistema.":
            "Allow MacShot to record the screen in System Settings.",
        "Autoriza MacShot en Ajustes del Sistema → Privacidad y seguridad → Grabación de pantalla y audio del sistema, y vuelve a intentarlo. Puede que debas reabrir MacShot.":
            "Allow MacShot in System Settings → Privacy & Security → Screen & System Audio Recording, then try again. You may need to reopen MacShot.",
        "Autorizar…": "Allow…",
        "Añadir foto": "Add photo",
        "Cambiar atajo": "Change shortcut",
        "Cambiar atajo de ": "Change shortcut for ",
        "Cancelar": "Cancel",
        "Cancelar temporizador": "Cancel timer",
        "Capturar con temporizador": "Timed screenshot",
        "Pantalla completa en…": "Capture full screen in…",
        "Soltá el atajo y pulsá un número. 0 son 10 segundos.": "Release the shortcut and press a number. 0 means 10 seconds.",
        "0 = 10 segundos": "0 = 10 seconds",
        "1–9 o 0 para 10 s": "1–9 or 0 for 10 s",
        "Captura en %d s": "Capture in %d s",
        "Capturar con Siri": "Capture with Siri",
        "Capturar pantalla completa": "Capture full screen",
        "Capturar región": "Capture region",
        "Capturas y sistema": "Capture and system",
        "Carpeta de capturas": "Screenshots folder",
        "Cerrar": "Close",
        "Cerrar y copiar al portapapeles": "Close and copy to the clipboard",
        "Color de anotación": "Annotation color",
        "Comando": "Command",
        "Copiar": "Copy",
        "Cortar": "Cut",
        "Desarrollador": "Developer",
        "Deshacer": "Undo",
        "Deshacer (⌘Z)": "Undo (⌘Z)",
        "Doble clic para editar texto · ⌘V pega una foto": "Double-click to edit text · ⌘V pastes a photo",
        "Doble clic para editar · Esquina para ajustar": "Double-click to edit · Drag corner to resize",
        "Edición": "Edit",
        "El monitor seleccionado ya no está disponible.": "The selected display is no longer available.",
        "Elegir": "Choose",
        "Elegir…": "Choose…",
        "Elegí Control, Opción o Comando para conservar la escritura normal.":
            "Choose Control, Option or Command to keep typing normally.",
        "Elegí el idioma de la interfaz.": "Choose the interface language.",
        "Elige un atajo distinto para cada captura.": "Choose a different shortcut for each capture.",
        "Eliminar anotación": "Delete annotation",
        "Eliminar selección": "Delete selection",
        "En Atajos, creá un atajo por cada acción de MacShot. Usá como nombre la frase que sigue a «Siri» y probalo con el botón de reproducción.":
            "In Shortcuts, create one shortcut per MacShot action. Name each one after the phrase following “Siri” and use the play button to test it.",
        "Esc para cancelar": "Esc to cancel",
        "Fecha de versión": "Release date",
        "Flecha": "Arrow",
        "Foto": "Photo",
        "Grabación de pantalla": "Screen recording",
        "Grosor": "Thickness",
        "Grosor de flecha": "Arrow thickness",
        "Grosor de flecha en píxeles": "Arrow thickness in pixels",
        "Guardar": "Save",
        "Guardar PNG": "Save PNG",
        "Guardar PNG (⌘S)": "Save PNG (⌘S)",
        "Hacé clic en un atajo y pulsá una letra o una combinación de teclas.":
            "Click a shortcut and press a letter or a key combination.",
        "Hacé clic para escribir": "Click to type",
        "Hay una captura en curso. Termínala antes de iniciar otra.":
            "Finish the current capture before starting another one.",
        "Idioma": "Language",
        "Incluye Control, Opción o Comando en el atajo.": "Include Control, Option or Command in the shortcut.",
        "Intro para aplicar · Esc para cancelar": "Return to apply · Esc to cancel",
        "Licencia": "License",
        "Listo": "Done",
        "MacShot necesita permiso para capturar.": "MacShot needs permission to capture the screen.",
        "Mayúsculas": "Shift",
        "Mové la flecha o arrastrá sus extremos": "Move the arrow or drag either endpoint",
        "Negrita": "Bold",
        "No se pudo abrir la imagen.": "Could not open the image.",
        "No se pudo copiar la captura al portapapeles.": "Could not copy the screenshot to the clipboard.",
        "No se pudo generar el PNG.": "Could not create the PNG.",
        "No se pudo registrar el atajo (%d). Puede estar en uso.":
            "Could not register the shortcut (%d). It may already be in use.",
        "No se pudo renderizar la captura anotada.": "Could not render the annotated screenshot.",
        "Opción": "Option",
        "Pantalla completa": "Full screen",
        "Pegar": "Paste",
        "Pendiente de publicación": "Pending release",
        "Permiso de grabación de pantalla necesario": "Screen recording permission required",
        "Permitida": "Allowed",
        "Preferencias": "Settings",
        "Preferencias de MacShot": "MacShot Settings",
        "Preferencias…": "Settings…",
        "Probar sonido": "Preview sound",
        "Pulsá una letra o la combinación completa. Esc cancela.": "Press a letter or the full shortcut. Esc cancels.",
        "Recortar": "Crop",
        "Rehacer": "Redo",
        "Rehacer (⇧⌘Z)": "Redo (⇧⌘Z)",
        "Restablecer": "Reset",
        "Restablecer ": "Reset to ",
        "Restablecer carpeta": "Reset folder",
        "Revisar permiso de pantalla…": "Review screen permission…",
        "Salir de MacShot": "Quit MacShot",
        "Se copia al cerrar": "Copies on close",
        "Se reproduce al completar una captura.": "Plays when a screenshot is captured.",
        "Selecciona una región más grande.": "Select a larger region.",
        "Seleccionar": "Select",
        "Seleccionar todo": "Select All",
        "Selección con el cursor": "Select with the pointer",
        "Sombra": "Shadow",
        "Sonido": "Sound",
        "Sonido de captura": "Capture sound",
        "Tamaño de la foto": "Photo size",
        "Tamaño de texto": "Text size",
        "Tamaño del texto en píxeles": "Text size in pixels",
        "Texto": "Text",
        "Texto de la anotación": "Annotation text",
        "Ver perfil de DevnisG en GitHub": "View DevnisG’s GitHub profile",
        "Ver perfil en GitHub": "View GitHub profile",
        "Versión ": "Version ",
        "«Siri, captura la pantalla»": "“Siri, capture the screen”",
        "«Siri, captura una región»": "“Siri, capture a region”",
        "Sutil": "Subtle",
        "Burbuja": "Bubble",
        "Cristal": "Glass",
        "Campana": "Bell",
        "Suave": "Soft",
    ]
}
