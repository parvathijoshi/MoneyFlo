import Foundation
import UserNotifications

final class ForegroundNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }
}

struct BillReminderRequest: Sendable {
    var identifier: String
    var title: String
    var body: String
    var fireDate: Date
}

final class NotificationService {
    private let center = UNUserNotificationCenter.current()
    private let delegate = ForegroundNotificationDelegate()

    init() {
        center.delegate = delegate
    }

    func postBudgetExceeded(
        identifier: String,
        categoryName: String,
        currency: CurrencyCode,
        budgetMinor: Int,
        spentMinor: Int,
        overspendMinor: Int
    ) async {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .notDetermined:
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            guard granted else { return }
        case .authorized, .provisional, .ephemeral:
            break
        case .denied:
            return
        @unknown default:
            return
        }

        let content = UNMutableNotificationContent()
        content.title = Theme.copy("Budget exceeded", "Over the line")
        let spent = Money.formatted(minor: spentMinor, currency: currency)
        let budget = Money.formatted(minor: budgetMinor, currency: currency)
        let over = Money.formatted(minor: overspendMinor, currency: currency)
        content.body = Theme.copy(
            "\(categoryName): \(spent) spent of \(budget). Over by \(over).",
            "\(categoryName): \(spent) of \(budget). \(over) past the line."
        )
        content.sound = .default

        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
        try? await center.add(request)
    }

    /// Reconciles the scheduled bill reminders with the current bill state.
    /// Reminders are only scheduled when authorization already exists, unless
    /// `requestingAuthorization` is true (set when the member saves a bill with
    /// reminders enabled).
    func rescheduleBillReminders(
        _ reminders: [BillReminderRequest],
        requestingAuthorization: Bool = false
    ) async {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .notDetermined:
            guard requestingAuthorization else { return }
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            guard granted else { return }
        case .authorized, .provisional, .ephemeral:
            break
        case .denied:
            return
        @unknown default:
            return
        }

        let pending = await center.pendingNotificationRequests()
        let stale = pending
            .map(\.identifier)
            .filter { $0.hasPrefix("bill-reminder-") }
        center.removePendingNotificationRequests(withIdentifiers: stale)

        let calendar = Calendar.current
        for reminder in reminders where reminder.fireDate > Date() {
            let components = calendar.dateComponents(
                [.year, .month, .day, .hour, .minute],
                from: reminder.fireDate
            )
            let content = UNMutableNotificationContent()
            content.title = reminder.title
            content.body = reminder.body
            content.sound = .default

            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(
                identifier: reminder.identifier,
                content: content,
                trigger: trigger
            )
            try? await center.add(request)
        }
    }
}
