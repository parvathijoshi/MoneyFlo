import SwiftUI

/// The two visual identities shipped with MoneyFlo.
enum ThemeID: String, CaseIterable, Codable, Identifiable {
    case blush
    case neonSyndicate

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .blush: return "Blush"
        case .neonSyndicate: return "Neon Syndicate"
        }
    }

    var tagline: String {
        switch self {
        case .blush: return "Soft, playful, pink"
        case .neonSyndicate: return "Black, gold, neon"
        }
    }

    var symbolName: String {
        switch self {
        case .blush: return "heart.circle.fill"
        case .neonSyndicate: return "crown.fill"
        }
    }

    var isDark: Bool { self == .neonSyndicate }

    var palette: ThemePalette {
        switch self {
        case .blush: return .blush
        case .neonSyndicate: return .neonSyndicate
        }
    }

    var alternate: ThemeID {
        self == .blush ? .neonSyndicate : .blush
    }
}

/// Every color and shape token the app uses. Kept in `Shared` so the app and
/// the widget extension resolve the same palette.
struct ThemePalette {
    let id: ThemeID

    let backgroundTop: Color
    let backgroundBottom: Color

    let card: Color
    let cardAlt: Color
    let cardBorder: Color

    let textPrimary: Color
    let textSecondary: Color
    let textTertiary: Color

    let primary: Color
    let primaryDeep: Color
    let primarySoft: Color
    let primaryPale: Color

    let income: Color
    let expense: Color
    let warning: Color

    let accentYellow: Color
    let accentOrange: Color
    let accentPink: Color
    let accentPurple: Color
    let accentMint: Color

    let tabInactive: Color
    let cardShadow: Color
    let track: Color
    let ringTrack: Color

    let chartPalette: [Color]
    let cornerRadius: CGFloat
    let isDark: Bool
    /// Decorative money mark. Never replaces the true currency identifier.
    let currencyMark: String?

    /// Hero card artwork and overlays. Both themes share the same composition;
    /// only these tokens and the copy differ.
    let heroImageName: String?
    let heroOverlayTop: Color
    let heroOverlayBottom: Color
    let heroText: Color
    let heroTextSecondary: Color
    let heroAccent: Color

    var backgroundGradient: LinearGradient {
        LinearGradient(
            colors: [backgroundTop, backgroundBottom],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    static let blush = ThemePalette(
        id: .blush,
        backgroundTop: Color(hex: 0xFDEBF3),
        backgroundBottom: Color(hex: 0xFFFBFC),
        card: .white,
        cardAlt: Color(hex: 0xFCEFF5),
        cardBorder: Color(hex: 0xF8DEE9),
        textPrimary: Color(hex: 0x241C22),
        textSecondary: Color(hex: 0x8F7C87),
        textTertiary: Color(hex: 0xBCAAB4),
        primary: Color(hex: 0xD92F6E),
        primaryDeep: Color(hex: 0xB92458),
        primarySoft: Color(hex: 0xF7CCDE),
        primaryPale: Color(hex: 0xFCE7EF),
        income: Color(hex: 0x2FAE8A),
        expense: Color(hex: 0xF26D6D),
        warning: Color(hex: 0xF5A623),
        accentYellow: Color(hex: 0xFFF0B8),
        accentOrange: Color(hex: 0xFFD8B8),
        accentPink: Color(hex: 0xFBD9E6),
        accentPurple: Color(hex: 0xEADFFB),
        accentMint: Color(hex: 0xD9F4EA),
        tabInactive: Color(hex: 0xB4A3AC),
        cardShadow: Color(hex: 0xD92F6E).opacity(0.10),
        track: Color(hex: 0xF8E3EC),
        ringTrack: Color(hex: 0xFBE4EE),
        chartPalette: [
            Color(hex: 0xD92F6E),
            Color(hex: 0xB26BB0),
            Color(hex: 0xF0825A),
            Color(hex: 0x2FAE8A),
            Color(hex: 0xE0A93B)
        ],
        cornerRadius: 24,
        isDark: false,
        currencyMark: nil,
        heroImageName: "BlushTexture",
        heroOverlayTop: Color(hex: 0x7A1B43).opacity(0.82),
        heroOverlayBottom: Color(hex: 0xD92F6E).opacity(0.55),
        heroText: .white,
        heroTextSecondary: Color.white.opacity(0.78),
        heroAccent: Color(hex: 0xFFD6E4)
    )

    static let neonSyndicate = ThemePalette(
        id: .neonSyndicate,
        backgroundTop: Color(hex: 0x08080A),
        backgroundBottom: Color(hex: 0x111116),
        card: Color(hex: 0x15151A),
        cardAlt: Color(hex: 0x1D1D24),
        cardBorder: Color(hex: 0x3A3018),
        textPrimary: Color(hex: 0xF5E9C8),
        textSecondary: Color(hex: 0xBFA86E),
        textTertiary: Color(hex: 0x7E6D4B),
        primary: Color(hex: 0xD4AF37),
        primaryDeep: Color(hex: 0xA8841F),
        primarySoft: Color(hex: 0x3D3218),
        primaryPale: Color(hex: 0x241E10),
        income: Color(hex: 0x23D3C4),
        expense: Color(hex: 0xFF2E88),
        warning: Color(hex: 0xFFC24B),
        accentYellow: Color(hex: 0xFFE9A8),
        accentOrange: Color(hex: 0xFF8A3D),
        accentPink: Color(hex: 0xFF2E88),
        accentPurple: Color(hex: 0xA855F7),
        accentMint: Color(hex: 0x23D3C4),
        tabInactive: Color(hex: 0x6E6553),
        cardShadow: Color.black.opacity(0.55),
        track: Color(hex: 0x2A2A31),
        ringTrack: Color(hex: 0x2A2A31),
        chartPalette: [
            Color(hex: 0xD4AF37),
            Color(hex: 0xFF2E88),
            Color(hex: 0x23D3C4),
            Color(hex: 0xB77CFF),
            Color(hex: 0xFF8A3D)
        ],
        cornerRadius: 22,
        isDark: true,
        currencyMark: "MF$",
        heroImageName: "NeonTexture",
        heroOverlayTop: Color.black.opacity(0.55),
        heroOverlayBottom: Color.black.opacity(0.92),
        heroText: Color(hex: 0xF7E9C4),
        heroTextSecondary: Color(hex: 0xD4AF37),
        heroAccent: Color(hex: 0xD4AF37)
    )
}

/// App Group–backed theme sharing. The widget reads the mirrored theme so it can
/// render the correct palette without touching Firestore or the app's session.
enum AppThemeStore {
    static let appGroupID = "group.com.parvathijoshi.moneyflo"
    static let appGroupKey = "moneyflo.themeID"

    static func sharedDefaults() -> UserDefaults? {
        UserDefaults(suiteName: appGroupID)
    }

    static func loadSharedTheme() -> ThemeID {
        guard let raw = sharedDefaults()?.string(forKey: appGroupKey),
              let id = ThemeID(rawValue: raw) else {
            return .blush
        }
        return id
    }

    static func saveSharedTheme(_ id: ThemeID) {
        sharedDefaults()?.set(id.rawValue, forKey: appGroupKey)
    }

    static func localOverrideKey(uid: String) -> String {
        "moneyflo.theme.\(uid)"
    }

    static func loadLocalOverride(uid: String) -> ThemeID? {
        guard let raw = UserDefaults.standard.string(forKey: localOverrideKey(uid: uid)) else {
            return nil
        }
        return ThemeID(rawValue: raw)
    }

    static func saveLocalOverride(_ id: ThemeID, uid: String) {
        UserDefaults.standard.set(id.rawValue, forKey: localOverrideKey(uid: uid))
    }

    static func clearLocalOverride(uid: String) {
        UserDefaults.standard.removeObject(forKey: localOverrideKey(uid: uid))
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}
