import SwiftUI

/// Shared background canvas. Both themes use the same composition; only the
/// palette and the decorative motif change.
struct ThemeBackgroundArt: View {
    var body: some View {
        ZStack {
            Theme.backgroundGradient
            if Theme.isNeon {
                NeonBackdrop()
            } else {
                BlushBackdrop()
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

private struct BlushBackdrop: View {
    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Circle()
                    .fill(Theme.primary.opacity(0.07))
                    .frame(width: proxy.size.width * 0.9)
                    .offset(x: proxy.size.width * 0.42, y: -proxy.size.height * 0.36)

                Circle()
                    .fill(Theme.primaryDeep.opacity(0.05))
                    .frame(width: proxy.size.width * 0.55)
                    .offset(x: -proxy.size.width * 0.42, y: -proxy.size.height * 0.20)

                curvedLines(in: proxy.size)
                    .stroke(Theme.primary.opacity(0.08), lineWidth: 1.4)

                ForEach(0..<6, id: \.self) { index in
                    Circle()
                        .fill(Theme.primary.opacity(0.09))
                        .frame(width: index.isMultiple(of: 2) ? 4 : 2.5)
                        .position(
                            x: proxy.size.width * (0.12 + CGFloat(index) * 0.14),
                            y: proxy.size.height * (0.08 + CGFloat(index).truncatingRemainder(dividingBy: 3) * 0.04)
                        )
                }
            }
        }
    }

    private func curvedLines(in size: CGSize) -> Path {
        Path { path in
            path.move(to: CGPoint(x: -20, y: size.height * 0.20))
            path.addCurve(
                to: CGPoint(x: size.width + 20, y: size.height * 0.06),
                control1: CGPoint(x: size.width * 0.28, y: size.height * 0.02),
                control2: CGPoint(x: size.width * 0.62, y: size.height * 0.22)
            )
            path.move(to: CGPoint(x: -20, y: size.height * 0.26))
            path.addCurve(
                to: CGPoint(x: size.width + 20, y: size.height * 0.12),
                control1: CGPoint(x: size.width * 0.30, y: size.height * 0.07),
                control2: CGPoint(x: size.width * 0.66, y: size.height * 0.28)
            )
        }
    }
}

private struct NeonBackdrop: View {
    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Circle()
                    .fill(Theme.primary.opacity(0.14))
                    .frame(width: proxy.size.width * 0.72)
                    .blur(radius: 42)
                    .offset(x: proxy.size.width * 0.38, y: -proxy.size.height * 0.34)

                Circle()
                    .fill(Theme.expense.opacity(0.05))
                    .frame(width: proxy.size.width * 0.48)
                    .blur(radius: 60)
                    .offset(x: -proxy.size.width * 0.42, y: -proxy.size.height * 0.16)

                dottedRibbon(in: proxy.size)
                    .stroke(
                        Theme.primary.opacity(0.20),
                        style: StrokeStyle(lineWidth: 1.3, lineCap: .round, dash: [2, 7])
                    )

                Path { path in
                    path.move(to: CGPoint(x: proxy.size.width * 0.10, y: proxy.size.height * 0.16))
                    path.addQuadCurve(
                        to: CGPoint(x: proxy.size.width * 0.94, y: proxy.size.height * 0.08),
                        control: CGPoint(x: proxy.size.width * 0.56, y: proxy.size.height * 0.29)
                    )
                }
                .stroke(Theme.primary.opacity(0.10), lineWidth: 1)
            }
        }
    }

    private func dottedRibbon(in size: CGSize) -> Path {
        Path { path in
            path.move(to: CGPoint(x: size.width * 0.04, y: size.height * 0.28))
            path.addCurve(
                to: CGPoint(x: size.width * 0.96, y: size.height * 0.24),
                control1: CGPoint(x: size.width * 0.28, y: size.height * 0.12),
                control2: CGPoint(x: size.width * 0.68, y: size.height * 0.38)
            )
        }
    }
}
