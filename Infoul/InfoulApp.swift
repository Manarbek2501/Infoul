import SwiftUI

@main
struct InfoulApp: App {
    @State private var store = PlanStore()
    @State private var subscriptions = SubscriptionManager()
    @State private var preferences = AppPreferences()
    @State private var notifications = NotificationManager()

    init() {
        AIProvider.ensureDefaults()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(subscriptions)
                .environment(preferences)
                .environment(notifications)
                .task {
                    await notifications.syncCheckInReminders(enabled: preferences.checkInRemindersEnabled)
                }
        }
    }
}
