import SwiftUI
import UIKit

/// Global theme facade. The app has two palettes, but keeping a single facade
/// lets the existing `Theme.*` call sites switch instantly without a mass
/// environment-injection refactor.
enum Theme {
    // MARK: - Active theme

    private(set) static var currentID: ThemeID = .blush
    private(set) static var current: ThemePalette = .blush

    static func apply(_ id: ThemeID) {
        currentID = id
        current = id.palette
        AppThemeStore.saveSharedTheme(id)
        configureAppearance()
    }

    static var isNeon: Bool { currentID == .neonSyndicate }

    /// Returns the Blush or Neon Syndicate variant of a tone-bearing string.
    /// Neutral form labels should stay as literals.
    static func copy(_ blush: String, _ neon: String) -> String {
        isNeon ? neon : blush
    }

    // MARK: - Colors

    static var backgroundTop: Color { current.backgroundTop }
    static var backgroundBottom: Color { current.backgroundBottom }

    static var card: Color { current.card }
    static var cardAlt: Color { current.cardAlt }
    static var cardBorder: Color { current.cardBorder }

    static var textPrimary: Color { current.textPrimary }
    static var textSecondary: Color { current.textSecondary }
    static var textTertiary: Color { current.textTertiary }

    static var primary: Color { current.primary }
    static var primaryDeep: Color { current.primaryDeep }
    static var primarySoft: Color { current.primarySoft }
    static var primaryPale: Color { current.primaryPale }

    static var income: Color { current.income }
    static var expense: Color { current.expense }
    static var warning: Color { current.warning }

    static var accentYellow: Color { current.accentYellow }
    static var accentOrange: Color { current.accentOrange }
    static var accentPink: Color { current.accentPink }
    static var accentPurple: Color { current.accentPurple }
    static var accentMint: Color { current.accentMint }

    static var tabInactive: Color { current.tabInactive }
    static var cardShadow: Color { current.cardShadow }
    static var track: Color { current.track }
    static var ringTrack: Color { current.ringTrack }

    static var chartPalette: [Color] { current.chartPalette }
    static var cornerRadius: CGFloat { current.cornerRadius }
    static var isDark: Bool { current.isDark }
    static var currencyMark: String? { current.currencyMark }

    static var backgroundGradient: LinearGradient { current.backgroundGradient }

    static var heroImageName: String? { current.heroImageName }
    static var heroOverlayTop: Color { current.heroOverlayTop }
    static var heroOverlayBottom: Color { current.heroOverlayBottom }
    static var heroText: Color { current.heroText }
    static var heroTextSecondary: Color { current.heroTextSecondary }
    static var heroAccent: Color { current.heroAccent }

    // MARK: - UIKit chrome

    static func configureAppearance() {
        let tab = UITabBarAppearance()
        tab.configureWithOpaqueBackground()
        tab.backgroundColor = UIColor(card)
        tab.shadowColor = UIColor(primary).withAlphaComponent(0.18)

        for layout in [tab.stackedLayoutAppearance, tab.inlineLayoutAppearance, tab.compactInlineLayoutAppearance] {
            layout.normal.iconColor = UIColor(tabInactive)
            layout.normal.titleTextAttributes = [
                .foregroundColor: UIColor(tabInactive),
                .font: roundedUIFont(size: 10, weight: .medium)
            ]
            layout.selected.iconColor = UIColor(primary)
            layout.selected.titleTextAttributes = [
                .foregroundColor: UIColor(primary),
                .font: roundedUIFont(size: 10, weight: .semibold)
            ]
        }

        UITabBar.appearance().standardAppearance = tab
        UITabBar.appearance().scrollEdgeAppearance = tab
        UITabBar.appearance().tintColor = UIColor(primary)
        UITabBar.appearance().unselectedItemTintColor = UIColor(tabInactive)

        let nav = UINavigationBarAppearance()
        nav.configureWithTransparentBackground()
        nav.titleTextAttributes = [
            .foregroundColor: UIColor(textPrimary),
            .font: roundedUIFont(size: 17, weight: .semibold)
        ]
        nav.largeTitleTextAttributes = [
            .foregroundColor: UIColor(textPrimary),
            .font: roundedUIFont(size: 34, weight: .bold)
        ]
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
        UINavigationBar.appearance().compactAppearance = nav
        UINavigationBar.appearance().tintColor = UIColor(primary)

        UITableView.appearance().backgroundColor = .clear
        UICollectionView.appearance().backgroundColor = .clear

        let segment = UISegmentedControl.appearance()
        if isDark {
            segment.selectedSegmentTintColor = UIColor(primaryPale)
            segment.setTitleTextAttributes([.foregroundColor: UIColor(textPrimary)], for: .selected)
            segment.setTitleTextAttributes([.foregroundColor: UIColor(textSecondary)], for: .normal)
        } else {
            segment.selectedSegmentTintColor = .white
            segment.setTitleTextAttributes([.foregroundColor: UIColor(textPrimary)], for: .selected)
            segment.setTitleTextAttributes([.foregroundColor: UIColor(textSecondary)], for: .normal)
        }
    }

    private static func roundedUIFont(size: CGFloat, weight: UIFont.Weight) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        guard let descriptor = base.fontDescriptor.withDesign(.rounded) else { return base }
        return UIFont(descriptor: descriptor, size: size)
    }
}

// MARK: - Helpers

extension View {
    /// Themed rounded card with a gold or blush border depending on the active palette.
    func themeCard(
        cornerRadius: CGFloat = Theme.cornerRadius,
        fill: Color = Theme.card
    ) -> some View {
        background(fill, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Theme.cardBorder, lineWidth: Theme.isNeon ? 1.5 : 1)
            )
            .shadow(color: Theme.cardShadow, radius: 14, x: 0, y: 6)
    }

    /// Themed canvas behind a list, form, or scroll view.
    func themedScreen() -> some View {
        scrollContentBackground(.hidden)
            .background(ThemeBackgroundArt())
    }

    /// A poster-like accent block used in Neon Syndicate for section headers or
    /// callouts. Blush keeps its softer card treatment.
    func themePosterBlock(fill: Color = Theme.primaryPale) -> some View {
        padding()
            .background(fill, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Theme.isNeon ? Theme.primary.opacity(0.55) : Theme.cardBorder, lineWidth: 1.5)
            )
    }
}
