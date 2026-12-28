import SwiftUI

struct WindowSurface: View {
    var body: some View {
        LinearGradient(
            colors: [.blue.opacity(0.17), Color(nsColor: .windowBackgroundColor), .cyan.opacity(0.09)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
        .background(Color(nsColor: .windowBackgroundColor))
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

extension View {
    @ViewBuilder
    private func surfaceMaterial(_ shape: RoundedRectangle) -> some View {
        if #available(macOS 26, *) {
            glassEffect(.regular, in: shape)
        } else {
            background(.regularMaterial, in: shape)
        }
    }

    func glassSurface(_ radius: CGFloat = 18, glow: Double = 0) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return surfaceMaterial(shape)
            .background {
                shape.fill(
                    RadialGradient(
                        colors: [.cyan.opacity(glow * 0.12), .clear],
                        center: .topLeading, startRadius: 0, endRadius: 280))
            }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.2), .cyan.opacity(0.16 + glow * 0.12), .cyan.opacity(0.05)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ), lineWidth: 0.75
                ).allowsHitTesting(false)
            }
            .shadow(color: .cyan.opacity(glow * 0.08), radius: 14, y: 4)
    }

    @ViewBuilder
    func glassAction(prominent: Bool = false) -> some View {
        if #available(macOS 26, *) {
            if prominent { buttonStyle(.glassProminent) } else { buttonStyle(.glass) }
        } else if prominent {
            buttonStyle(.borderedProminent)
        } else {
            buttonStyle(.bordered)
        }
    }
}

struct BrandLabel: View {
    let compact: Bool
    let subtitle: String

    var body: some View {
        HStack(spacing: compact ? 8 : 12) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable().interpolation(.high).scaledToFit()
                .frame(width: compact ? 36 : 60, height: compact ? 36 : 60)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: compact ? 1 : 3) {
                Text("MacShot")
                    .font(.system(size: compact ? 15 : 25, weight: .bold, design: .rounded))
                Text(subtitle).font(compact ? .caption : .subheadline).foregroundStyle(.secondary)
            }
        }
        .fixedSize()
    }
}

struct ToolTab: View {
    let title: String
    let icon: String
    let active: Bool
    var compact = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon).frame(width: 17)
                if !compact { Text(title) }
            }
            .font(.system(size: 13, weight: .medium))
            .padding(.horizontal, compact ? 8 : 12)
            .frame(height: 32)
            .background(
                active ? Color.accentColor.opacity(0.18) : .clear,
                in: RoundedRectangle(cornerRadius: 9, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(active ? .isSelected : [])
        .help(title)
    }
}

enum AppIdentity {
    static let version =
        "v" + (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0")
    static let author = "Denis Gontero"
    static let copyright =
        Bundle.main.object(forInfoDictionaryKey: "NSHumanReadableCopyright") as? String ?? "© 2026 " + author
    static let profile = URL(string: "https://github.com/DevnisG")!
    static var releaseDate: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        guard let value = Bundle.main.object(forInfoDictionaryKey: "MacShotReleaseDate") as? String,
            let date = formatter.date(from: value)
        else { return L10n.text("Pendiente de publicación") }
        formatter.locale = Locale(identifier: AppLanguage.current.rawValue)
        formatter.dateStyle = .long
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }
}

struct GitHubProfile: View {
    var compact = false

    var body: some View {
        Link(destination: AppIdentity.profile) {
            HStack(spacing: compact ? 5 : 8) {
                Image("GitHubMark")
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: compact ? 13 : 16, height: compact ? 13 : 16)
                Text(compact ? "GitHub" : "DevnisG")
                Image(systemName: "arrow.up.right").font(.system(size: compact ? 9 : 11, weight: .semibold))
            }
            .contentShape(Rectangle())
        }
        .help(L10n.text("Ver perfil en GitHub"))
        .accessibilityLabel(L10n.text("Ver perfil de DevnisG en GitHub"))
    }
}

struct AppFooter: View {
    var compact = false

    var body: some View {
        HStack(spacing: 12) {
            Text(AppIdentity.copyright)
            Text(AppIdentity.version)
                .monospacedDigit()
                .padding(.horizontal, 6).padding(.vertical, 3)
                .background(.primary.opacity(0.04), in: Capsule())
                .accessibilityLabel(L10n.text("Versión ") + AppIdentity.version)
            Spacer()
            GitHubProfile(compact: true)
        }
        .foregroundStyle(.secondary)
        .font(.system(size: 10, weight: .medium))
        .padding(.top, compact ? 7 : 12)
        .padding(.bottom, compact ? 9 : 14)
        .overlay(alignment: .top) {
            LinearGradient(colors: [.clear, .cyan.opacity(0.15), .clear], startPoint: .leading, endPoint: .trailing)
                .frame(height: 0.5)
        }
        .padding(.horizontal, compact ? 20 : 28)
    }
}
