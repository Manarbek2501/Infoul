import SwiftUI

struct OnboardingView: View {
    @Environment(PlanStore.self) private var store
    @Environment(AppPreferences.self) private var prefs
    @State private var page = 0

    private let pages: [(String, String, String)] = [
        (
            "heart.text.square.fill",
            "Не просто задачи",
            "Infoul — про человека за списком дел: настроение, энергия, темп."
        ),
        (
            "arrow.triangle.2.circlepath",
            "Адаптивный план",
            "Тяжёлый день — меньше объём и время, но направление к целям сохраняется. Не как чистый таск-менеджер: план подстраивается под состояние."
        ),
        (
            "flame",
            "Без выгорания",
            "Предупреждения при перегрузе, опционально сон — чтобы замедлиться вовремя."
        ),
        (
            "bubble.left.and.bubble.right.fill",
            "ИИ-ментор",
            "Три раза в день (утро, день, вечер) — как коуч: настроение, совет и при необходимости корректировка плана."
        )
    ]

    var body: some View {
        VStack(spacing: 24) {
            TabView(selection: $page) {
                ForEach(pages.indices, id: \.self) { i in
                    let p = pages[i]
                    VStack(spacing: 20) {
                        Image(systemName: p.0)
                            .font(.system(size: 56))
                            .foregroundStyle(prefs.accent)
                        Text(p.1)
                            .font(.title2.weight(.bold))
                            .multilineTextAlignment(.center)
                        Text(p.2)
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }
                    .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))

            Button {
                if page < pages.count - 1 {
                    withAnimation { page += 1 }
                } else {
                    store.setOnboardingDone()
                }
            } label: {
                Text(page < pages.count - 1 ? "Далее" : "Начать")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(prefs.accent)
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
        }
        .background(prefs.canvasBackground)
    }
}

#Preview {
    OnboardingView()
        .environment(PlanStore())
        .environment(AppPreferences())
}
