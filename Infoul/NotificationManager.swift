import Foundation
import UserNotifications

@MainActor
@Observable
final class NotificationManager {
    private static let ids = ["infoul.checkin.morning", "infoul.checkin.afternoon", "infoul.checkin.evening"]

    private static let slots: [(hour: Int, minute: Int, title: String, body: String)] = [
        (9, 0, "Утренний чек-ин", "Как настроение? Открой Infoul — ментор и план рядом."),
        (14, 0, "Дневной чек-ин", "Короткая пауза: как энергия? Загляни в приложение."),
        (20, 0, "Вечерний чек-ин", "Подведи день в Infoul — без давления, в своём темпе.")
    ]

    func requestAuthorization() async -> Bool {
        await withCheckedContinuation { cont in
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { ok, _ in
                cont.resume(returning: ok)
            }
        }
    }

    func syncCheckInReminders(enabled: Bool) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: Self.ids)
        guard enabled else { return }

        let ok = await requestAuthorization()
        guard ok else { return }

        for (index, slot) in Self.slots.enumerated() {
            var dc = DateComponents()
            dc.hour = slot.hour
            dc.minute = slot.minute
            let trigger = UNCalendarNotificationTrigger(dateMatching: dc, repeats: true)
            let content = UNMutableNotificationContent()
            content.title = slot.title
            content.body = slot.body
            content.sound = .default
            let req = UNNotificationRequest(identifier: Self.ids[index], content: content, trigger: trigger)
            do {
                try await center.add(req)
            } catch {
                // ignore single failure
            }
        }
    }
}
