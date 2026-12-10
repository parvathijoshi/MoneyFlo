import SwiftUI

/// The shared dashboard hero used by both themes. The composition is identical;
/// the artwork, palette, greeting, and labels come from the active theme.
struct HeroCard: View {
    let eyebrow: String
    let greeting: String
    let subtitle: String
    let meta: [String]
    let initials: String

    var body: some View {
        Color.clear
            .frame(height: 224)
            .background(artwork)
            .overlay(
                LinearGradient(
                    colors: [Theme.heroOverlayTop, Theme.heroOverlayBottom],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay(decorativeShapes)
            .overlay(alignment: .bottomLeading) {
                content
            }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .strokeBorder(Theme.heroText.opacity(0.12), lineWidth: 1)
            )
            .shadow(color: Theme.cardShadow, radius: 20, x: 0, y: 10)
            .accessibilityElement(children: .combine)
    }

    private var artwork: some View {
        Group {
            if let name = Theme.heroImageName {
                Image(name)
                    .resizable()
                    .scaledToFill()
            } else {
                Theme.primary
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
    }

    private var decorativeShapes: some View {
        GeometryReader { proxy in
            ZStack {
                Circle()
                    .fill(Theme.heroAccent.opacity(0.16))
                    .frame(width: 190)
                    .offset(x: proxy.size.width * 0.68, y: -proxy.size.height * 0.34)

                Circle()
                    .stroke(Theme.heroAccent.opacity(0.28), lineWidth: 1)
                    .frame(width: 132)
                    .offset(x: proxy.size.width * 0.72, y: -proxy.size.height * 0.28)

                Path { path in
                    path.move(to: CGPoint(x: -10, y: proxy.size.height * 0.78))
                    path.addCurve(
                        to: CGPoint(x: proxy.size.width + 10, y: proxy.size.height * 0.92),
                        control1: CGPoint(x: proxy.size.width * 0.30, y: proxy.size.height * 0.52),
                        control2: CGPoint(x: proxy.size.width * 0.64, y: proxy.size.height * 1.08)
                    )
                }
                .stroke(Theme.heroText.opacity(0.09), lineWidth: 1.2)
            }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(eyebrow)
                    .font(.caption2.weight(.semibold))
                    .tracking(1.8)
                    .foregroundStyle(Theme.heroTextSecondary)
                Spacer()
                Text(initials)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Theme.heroText)
                    .frame(width: 34, height: 34)
                    .background(Theme.heroText.opacity(0.16), in: Circle())
                    .overlay(Circle().strokeBorder(Theme.heroText.opacity(0.20), lineWidth: 1))
            }

            Text(greeting)
                .font(.system(size: 29, weight: .semibold, design: .serif))
                .foregroundStyle(Theme.heroText)
                .lineLimit(2)
                .minimumScaleFactor(0.75)

            Text(subtitle)
                .font(.caption)
                .foregroundStyle(Theme.heroTextSecondary)

            Spacer(minLength: 0)

            HStack(spacing: 8) {
                ForEach(meta, id: \.self) { item in
                    Text(item)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Theme.heroText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(Theme.heroText.opacity(0.13), in: Capsule())
                        .overlay(
                            Capsule().strokeBorder(Theme.heroText.opacity(0.20), lineWidth: 1)
                        )
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}
