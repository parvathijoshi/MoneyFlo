import SwiftUI

/// Rounded, gradient progress bar used across budgets, goals, and summaries.
struct CuteProgressBar: View {
    var progress: Double
    var tint: Color = Theme.primary
    var height: CGFloat = 9

    private var clamped: Double { min(max(progress, 0), 1) }

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(Theme.track)
                Capsule(style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [tint.opacity(0.7), tint],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: clamped <= 0 ? 0 : max(height, geometry.size.width * clamped))
            }
        }
        .frame(height: height)
        .animation(.easeInOut(duration: 0.25), value: clamped)
    }
}

/// Big circular ring like the reference's emergency-fund gauge.
struct CuteProgressRing: View {
    var progress: Double
    var lineWidth: CGFloat = 16
    var tint: Color = Theme.primary

    private var clamped: Double { min(max(progress, 0), 1) }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Theme.ringTrack, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: clamped)
                .stroke(
                    AngularGradient(
                        colors: [tint.opacity(0.5), tint, tint.opacity(0.5)],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
        }
        .animation(.easeInOut(duration: 0.35), value: clamped)
    }
}

/// Emoji in a pastel circle.
struct EmojiBadge: View {
    let emoji: String
    var fill: Color = Theme.accentPink
    var size: CGFloat = 36

    var body: some View {
        Text(emoji)
            .font(.system(size: size * 0.55))
            .frame(width: size, height: size)
            .background(fill, in: Circle())
    }
}

/// A small, friendly emoji grid used when creating categories and goals.
struct EmojiPicker: View {
    @Binding var selection: String
    var choices: [String] = CategoryEmoji.choices

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 6)

    var body: some View {
        LazyVGrid(columns: columns, spacing: 6) {
            ForEach(choices, id: \.self) { emoji in
                Button {
                    selection = emoji
                } label: {
                    Text(emoji)
                        .font(.system(size: 22))
                        .frame(width: 42, height: 42)
                        .background(
                            selection == emoji ? Theme.primaryPale : Color.clear,
                            in: Circle()
                        )
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    selection == emoji ? Theme.primary : Color.clear,
                                    lineWidth: 2
                                )
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 4)
    }
}
