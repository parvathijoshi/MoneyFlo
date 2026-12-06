import SwiftUI

/// A small, soft icon tile used in category rows. Keeps user-chosen emojis as
/// compact illustrations instead of oversized inline glyphs.
struct CategoryIconTile: View {
    let emoji: String
    var size: CGFloat = 34
    var fill: Color = Theme.isNeon ? Theme.cardAlt : Theme.primaryPale

    var body: some View {
        Text(emoji)
            .font(.system(size: size * 0.46))
            .frame(width: size, height: size)
            .background(
                fill,
                in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                    .strokeBorder(Theme.cardBorder, lineWidth: 0.5)
            )
    }
}
