import AppIntents
import SwiftUI
import WidgetKit

@main
struct MoneyFloWidgetBundle: WidgetBundle {
    @WidgetBundleBuilder
    var body: some Widget {
        MoneyFloSummaryWidget()
        if #available(iOS 18.0, *) {
            MoneyTeaControl()
        }
    }
}

// MARK: - Timeline

struct MoneyFloSummaryEntry: TimelineEntry {
    let date: Date
    let snapshot: MonthlySummarySnapshot?
}

struct MoneyFloSummaryProvider: TimelineProvider {
    func placeholder(in context: Context) -> MoneyFloSummaryEntry {
        MoneyFloSummaryEntry(date: Date(), snapshot: .widgetPreview)
    }

    func getSnapshot(
        in context: Context,
        completion: @escaping (MoneyFloSummaryEntry) -> Void
    ) {
        completion(
            MoneyFloSummaryEntry(
                date: Date(),
                snapshot: MonthlySummarySnapshot.load() ?? .widgetPreview
            )
        )
    }

    func getTimeline(
        in context: Context,
        completion: @escaping (Timeline<MoneyFloSummaryEntry>) -> Void
    ) {
        let now = Date()
        let entry = MoneyFloSummaryEntry(date: now, snapshot: MonthlySummarySnapshot.load())
        let refresh = Calendar.current.date(byAdding: .hour, value: 1, to: now)
            ?? now.addingTimeInterval(3600)
        completion(Timeline(entries: [entry], policy: .after(refresh)))
    }
}

extension MonthlySummarySnapshot {
    static var widgetPreview: MonthlySummarySnapshot {
        MonthlySummarySnapshot(
            monthKey: MoneyMonth.key(for: Date()),
            monthLabel: Date().formatted(Date.FormatStyle().month(.wide).year()),
            scopeLabel: "Household",
            incomeMinor: 480_000,
            expensesMinor: 215_000,
            netMinor: 265_000,
            currencyCode: "CAD",
            overBudgetCount: 1,
            updatedAt: Date()
        )
    }
}

// MARK: - Widget

struct MoneyFloSummaryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(
            kind: "MoneyFloSummaryWidget",
            provider: MoneyFloSummaryProvider()
        ) { entry in
            MoneyFloSummaryWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    ZStack {
                        if let name = WidgetTheme.heroImageName {
                            Image(name)
                                .resizable()
                                .scaledToFill()
                        } else {
                            LinearGradient(
                                colors: [WidgetTheme.backgroundTop, WidgetTheme.backgroundBottom],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        }
                        LinearGradient(
                            colors: [WidgetTheme.heroOverlayTop, WidgetTheme.heroOverlayBottom],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    }
                }
        }
        .configurationDisplayName(WidgetTheme.copy("Money Tea", "The Empire"))
        .description(
            WidgetTheme.copy(
                "Your live monthly summary — cash in, spent, and leftover.",
                "Your live monthly report — stacked, burned, and left to stack."
            )
        )
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct MoneyFloSummaryWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: MoneyFloSummaryEntry

    var body: some View {
        if let snapshot = entry.snapshot {
            let isLive = snapshot.monthKey == MoneyMonth.key(for: entry.date)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 4) {
                    Text(WidgetTheme.copy("Money Tea", "The Empire"))
                        .font(.caption.weight(.bold))
                        .foregroundStyle(WidgetTheme.titleColor)
                    Spacer()
                    Text(snapshot.scopeLabel)
                        .font(.caption2)
                        .foregroundStyle(WidgetTheme.textSecondary)
                }

                if isLive {
                    if family == .systemSmall {
                        smallContent(snapshot)
                    } else {
                        mediumContent(snapshot)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(WidgetTheme.copy("New month", "New month, new moves"))
                            .font(.subheadline.weight(.semibold))
                        Text(WidgetTheme.copy("Open MoneyFlo to refresh your tea", "Open MoneyFlo to refresh the report"))
                            .font(.caption2)
                            .foregroundStyle(WidgetTheme.textSecondary)
                    }
                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text(WidgetTheme.copy("Money Tea", "The Empire"))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(WidgetTheme.titleColor)
                Text(WidgetTheme.copy("Open MoneyFlo to set up your monthly summary", "Open MoneyFlo to set up your report"))
                    .font(.caption2)
                    .foregroundStyle(WidgetTheme.textSecondary)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private func smallContent(_ snapshot: MonthlySummarySnapshot) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(snapshot.monthLabel)
                .font(.caption2)
                .foregroundStyle(WidgetTheme.textSecondary)
            Text(money(snapshot.netMinor, code: snapshot.currencyCode))
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundStyle(WidgetTheme.titleColor)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            Text(WidgetTheme.copy("left over", "left to stack"))
                .font(.caption2)
                .foregroundStyle(WidgetTheme.textSecondary)
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                mini("In", snapshot.incomeMinor, code: snapshot.currencyCode, color: WidgetTheme.income)
                mini("Out", snapshot.expensesMinor, code: snapshot.currencyCode, color: WidgetTheme.expense)
            }
            if let count = snapshot.overBudgetCount, count > 0 {
                Text(WidgetTheme.copy("\(count) over limit", "\(count) over the line"))
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(WidgetTheme.expense)
            }
        }
    }

    private func mediumContent(_ snapshot: MonthlySummarySnapshot) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(snapshot.monthLabel)
                .font(.caption2)
                .foregroundStyle(WidgetTheme.textSecondary)
            HStack(spacing: 14) {
                stat(WidgetTheme.copy("Cash in", "Stacked"), snapshot.incomeMinor, code: snapshot.currencyCode, color: WidgetTheme.income)
                stat(WidgetTheme.copy("Spent", "Burned"), snapshot.expensesMinor, code: snapshot.currencyCode, color: WidgetTheme.expense)
                stat(WidgetTheme.copy("Leftover", "Left to stack"), snapshot.netMinor, code: snapshot.currencyCode, color: WidgetTheme.titleColor)
            }
            Spacer(minLength: 0)
            HStack {
                if let count = snapshot.overBudgetCount {
                    if count > 0 {
                        Text(WidgetTheme.copy("\(count) over limit", "\(count) over the line"))
                            .foregroundStyle(WidgetTheme.expense)
                    } else {
                        Text(WidgetTheme.copy("all within limits", "all within limits"))
                            .foregroundStyle(WidgetTheme.income)
                    }
                }
                Spacer()
                Text("Updated \(snapshot.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                    .foregroundStyle(WidgetTheme.textSecondary)
            }
            .font(.system(size: 9))
        }
    }

    private func stat(_ title: String, _ minor: Int, code: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 10))
                .foregroundStyle(WidgetTheme.textSecondary)
            Text(money(minor, code: code))
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(color)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func mini(_ title: String, _ minor: Int, code: String, color: Color) -> some View {
        HStack(spacing: 2) {
            Text(title)
                .font(.system(size: 9))
                .foregroundStyle(WidgetTheme.textSecondary)
            Text(money(minor, code: code))
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(color)
                .lineLimit(1)
        }
    }

    private func money(_ minor: Int, code: String) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = code
        formatter.maximumFractionDigits = 0
        formatter.minimumFractionDigits = 0
        formatter.locale = .current
        return formatter.string(from: NSNumber(value: Double(minor) / 100))
            ?? "\(code) \(minor / 100)"
    }
}

// MARK: - Control Center (iOS 18+)

@available(iOS 18.0, *)
struct MoneyTeaControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "MoneyFloMoneyTeaControl") {
            ControlWidgetButton(action: OpenMoneyTeaIntent()) {
                Label("Money Tea", systemImage: "cup.and.saucer.fill")
            }
        }
        .displayName("Money Tea")
        .description("Open your live monthly summary.")
    }
}

@available(iOS 18.0, *)
struct OpenMoneyTeaIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Money Tea"
    static var openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult {
        .result()
    }
}

// MARK: - Helpers

private enum MoneyMonth {
    static func key(for date: Date) -> String {
        let components = Calendar.current.dateComponents([.year, .month], from: date)
        return String(
            format: "%04d-%02d",
            components.year ?? 1970,
            components.month ?? 1
        )
    }
}

private enum WidgetTheme {
    static var palette: ThemePalette { AppThemeStore.loadSharedTheme().palette }
    static var isNeon: Bool { palette.id == .neonSyndicate }

    static var primary: Color { palette.primary }
    static var primaryDeep: Color { palette.primaryDeep }
    static var income: Color { palette.income }
    static var expense: Color { palette.expense }
    static var textSecondary: Color { palette.heroTextSecondary }
    static var titleColor: Color { palette.heroText }
    static var backgroundTop: Color { palette.backgroundTop }
    static var backgroundBottom: Color { palette.backgroundBottom }
    static var heroImageName: String? { palette.heroImageName }
    static var heroOverlayTop: Color { palette.heroOverlayTop }
    static var heroOverlayBottom: Color { palette.heroOverlayBottom }

    static func copy(_ blush: String, _ neon: String) -> String {
        isNeon ? neon : blush
    }
}
