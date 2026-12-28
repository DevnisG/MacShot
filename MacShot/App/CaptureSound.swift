enum CaptureSound: String, CaseIterable, Identifiable {
    case tink = "Tink"
    case pop = "Pop"
    case glass = "Glass"
    case ping = "Ping"
    case purr = "Purr"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .tink: L10n.text("Sutil")
        case .pop: L10n.text("Burbuja")
        case .glass: L10n.text("Cristal")
        case .ping: L10n.text("Campana")
        case .purr: L10n.text("Suave")
        }
    }
}
