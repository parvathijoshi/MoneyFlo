import SwiftUI

/// Two-card theme chooser used in onboarding and Settings. Each card previews
/// its own palette so the choice is visible before it is applied.
struct ThemePicker: View {
    let selection: ThemeID
    let onSelect: (ThemeID) -> Void

    var body: some View {
        VStack(spacing: 10) {
            ForEach(ThemeID.allCases) { theme in
                Button {
                    onSelect(theme)
                } label: {
                    HStack(spacing: 12) {
                        themeSwatch(theme)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(theme.displayName)
                                .font(.headline)
                                .foregroundStyle(theme.palette.textPrimary)
                            Text(theme.tagline)
                                .font(.caption)
                                .foregroundStyle(theme.palette.textSecondary)
                        }
                        Spacer()
                        Image(systemName: selection == theme ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(
                                selection == theme
                                    ? theme.palette.primary
                                    : theme.palette.textTertiary
                            )
                    }
                    .padding(12)
                    .background(
                        theme.palette.card,
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(
                                selection == theme
                                    ? theme.palette.primary
                                    : theme.palette.cardBorder,
                                lineWidth: selection == theme ? 2 : 1
                            )
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(theme.displayName) theme")
                .accessibilityValue(selection == theme ? "Selected" : "Not selected")
            }
        }
        .padding(.vertical, 4)
    }

    private func themeSwatch(_ theme: ThemeID) -> some View {
        let palette = theme.palette
        return ZStack {
            if let imageName = palette.heroImageName {
                Image(imageName)
                    .resizable()
                    .scaledToFill()
            } else {
                LinearGradient(
                    colors: [palette.backgroundTop, palette.backgroundBottom],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
            LinearGradient(
                colors: [
                    palette.heroOverlayTop.opacity(0.55),
                    palette.heroOverlayBottom.opacity(0.75)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle()
                .fill(palette.primary)
                .frame(width: 14, height: 14)
        }
        .frame(width: 52, height: 52)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(palette.cardBorder, lineWidth: 1)
        )
    }
}
