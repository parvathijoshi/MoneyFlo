import SwiftUI

struct CurrencyText: View {
    let amountMinor: Int
    let currency: CurrencyCode
    var showSign: Bool = false

    var body: some View {
        HStack(spacing: 4) {
            if let mark = Theme.currencyMark {
                Text(mark)
                    .font(.caption2.weight(.black))
                    .foregroundStyle(Theme.primary)
            }
            Text(displayText)
                .monospacedDigit()
        }
    }

    private var displayText: String {
        let value = Money.formatted(minor: abs(amountMinor), currency: currency)
        guard showSign else { return value }
        if amountMinor > 0 { return "+\(value)" }
        if amountMinor < 0 { return "−\(value)" }
        return value
    }
}
