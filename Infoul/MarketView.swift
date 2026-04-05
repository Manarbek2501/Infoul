import SwiftUI

struct MarketView: View {
    @Environment(SubscriptionManager.self) private var subs: SubscriptionManager
    @Environment(AppPreferences.self) private var prefs
    @State private var showPaywall = false
    @State private var quickBusy = false
    @State private var banner: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Маркет Infoul")
                        .font(.title2.weight(.bold))
                    Text("Подписка, темы и стиль ментора. Оплата Pro — через App Store.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Быстрое подключение Pro")
                            .font(.headline)
                        Button {
                            Task {
                                quickBusy = true
                                let ok = await subs.purchaseSimpleDefault()
                                quickBusy = false
                                banner = ok ? "Подписка оформлена." : (subs.lastError ?? "Открой полный экран Pro или проверь продукты в App Store Connect.")
                            }
                        } label: {
                            HStack {
                                if quickBusy { ProgressView() }
                                Text(subs.isProActive ? "Pro уже активна" : "Оформить Pro в один тап")
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(prefs.accent)
                        .disabled(quickBusy || subs.isProActive)

                        Button("Все тарифы и восстановление") {
                            showPaywall = true
                        }
                    }
                    .infoulCard()

                    if let banner {
                        Text(banner)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    Text("Темы оформления")
                        .font(.headline)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        ForEach(AppVisualTheme.allCases) { theme in
                            Button {
                                prefs.setTheme(theme, isPro: subs.isProActive)
                            } label: {
                                VStack(spacing: 8) {
                                    Circle()
                                        .fill(theme.accent)
                                        .frame(width: 36, height: 36)
                                    Text(theme.titleRu)
                                        .font(.caption.weight(.medium))
                                        .multilineTextAlignment(.center)
                                    if theme.requiresPro {
                                        Text("Pro")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .fill(prefs.visualTheme == theme ? prefs.accentMuted : Color(.tertiarySystemFill))
                                )
                            }
                            .buttonStyle(.plain)
                            .disabled(theme.requiresPro && !subs.isProActive)
                            .opacity(theme.requiresPro && !subs.isProActive ? 0.45 : 1)
                        }
                    }

                    Text("Пакеты ментора")
                        .font(.headline)
                    VStack(spacing: 10) {
                        ForEach(MentorPackage.allCases) { pkg in
                            Button {
                                prefs.setMentorPackage(pkg, isPro: subs.isProActive)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(pkg.titleRu)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                        Text(pkg.subtitleRu)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if prefs.mentorPackage == pkg {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(prefs.accent)
                                    }
                                    if pkg.requiresPro {
                                        Image(systemName: "lock.fill")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .padding()
                                .background(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(Color(.tertiarySystemFill))
                                )
                            }
                            .buttonStyle(.plain)
                            .disabled(pkg.requiresPro && !subs.isProActive)
                            .opacity(pkg.requiresPro && !subs.isProActive ? 0.45 : 1)
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Как платить")
                            .font(.headline)
                        Text(
                            "Цифровые функции в iOS-приложении оформляются через встроенные покупки Apple. Веб-оплата возможна для других каналов продукта — уточняй у юриста."
                        )
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(prefs.accentMuted)
                    )
                }
                .padding()
            }
            .background(prefs.canvasBackground)
            .navigationTitle("Маркет")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showPaywall) {
                ProPaywallView()
                    .environment(subs)
                    .environment(prefs)
            }
        }
    }
}

#Preview {
    MarketView()
        .environment(SubscriptionManager())
        .environment(AppPreferences())
}
