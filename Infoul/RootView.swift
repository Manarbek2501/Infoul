import SwiftUI

struct RootView: View {
    @Environment(PlanStore.self) private var store
    @Environment(AppPreferences.self) private var prefs

    var body: some View {
        Group {
            if store.hasSeenOnboarding {
                TabView {
                    HomeView()
                        .tabItem { Label("Главная", systemImage: "heart.circle") }
                    PlanView()
                        .tabItem { Label("План", systemImage: "list.bullet.clipboard") }
                    MentorView()
                        .tabItem { Label("Ментор", systemImage: "bubble.left.and.bubble.right") }
                    MarketView()
                        .tabItem { Label("Маркет", systemImage: "bag.fill") }
                    SettingsView()
                        .tabItem { Label("Настройки", systemImage: "gearshape") }
                }
                .tint(prefs.accent)
            } else {
                OnboardingView()
            }
        }
    }
}

#Preview {
    RootView()
        .environment(PlanStore())
        .environment(SubscriptionManager())
        .environment(AppPreferences())
        .environment(NotificationManager())
}
