import StoreKit
import SwiftUI

struct ProPaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(SubscriptionManager.self) private var subs: SubscriptionManager
    @Environment(AppPreferences.self) private var prefs
    @State private var purchasingID: String?
    @State private var isRestoring = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header

                    VStack(alignment: .leading, spacing: 10) {
                        benefitRow("5 вариантов плана на день", "ИИ предлагает варианты под настроение; можно добавить своё пожелание и пересобрать.")
                        benefitRow("Чат с ИИ-ментором", "Диалог с учётом плана и пакета стиля (нужен твой API-ключ в Настройках).")
                        benefitRow("Темы и пакеты ментора", "Премиальные палитры и стили ответов коуча.")
                        benefitRow("Аналитика на главной", "Сводка настроения за неделю.")
                    }
                    .infoulCard()

                    if subs.isProActive {
                        Label("Подписка активна", systemImage: "checkmark.seal.fill")
                            .foregroundStyle(.green)
                            .font(.headline)
                    } else if subs.isLoadingProducts && subs.products.isEmpty {
                        VStack(spacing: 10) {
                            ProgressView()
                            Text("Загрузка предложений…")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                    } else if subs.products.isEmpty {
                        Text(
                            "Продукты не загрузились. Проверь подключение и настройку подписок в App Store Connect (идентификаторы как в коде). Для теста в Xcode: схема → Run → Options → StoreKit Configuration."
                        )
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    } else {
                        ForEach(subs.products, id: \.id) { product in
                            productRow(product)
                        }
                    }

                    if let err = subs.lastError, !err.isEmpty {
                        Text(err)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }

                    Button {
                        Task {
                            isRestoring = true
                            await subs.restorePurchases()
                            isRestoring = false
                        }
                    } label: {
                        if isRestoring {
                            ProgressView()
                                .frame(maxWidth: .infinity)
                        } else {
                            Text("Восстановить покупки")
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(isRestoring)

                    Button("Управление подпиской в App Store") {
                        openURL(URL(string: "https://apps.apple.com/account/subscriptions")!)
                    }
                    .font(.footnote)
                    .frame(maxWidth: .infinity)

                    Text("Оплата списывается с Apple ID. Отмена в настройках подписки Apple. Использование ИИ требует собственного API-ключа (OpenAI или Groq) — см. Настройки.")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
                .padding()
            }
            .background(prefs.canvasBackground)
            .navigationTitle("Infoul Pro")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                }
            }
            .task {
                await subs.loadProducts()
                await subs.refreshEntitlements()
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Цели без выгорания — с умной поддержкой")
                .font(.title2.weight(.bold))
            Text("Бесплатно: локальная подстройка плана, чек-ины, базовые подсказки. Pro открывает ИИ и расширенную аналитику.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private func benefitRow(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.subheadline.weight(.semibold))
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func productRow(_ product: Product) -> some View {
        let isYearly = product.id == SubscriptionProductIDs.proYearly
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(product.displayName)
                        .font(.headline)
                    Text(product.description)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if isYearly {
                    Text("Выгоднее")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(prefs.accentMuted)
                        .clipShape(Capsule())
                }
            }
            Button {
                Task {
                    purchasingID = product.id
                    let ok = await subs.purchase(product)
                    purchasingID = nil
                    if ok { dismiss() }
                }
            } label: {
                HStack {
                    if purchasingID == product.id {
                        ProgressView()
                            .tint(.white)
                    }
                    Text("\(product.displayPrice) / \(periodLabel(for: product))")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(prefs.accent)
            .disabled(purchasingID != nil || subs.isProActive)
        }
        .infoulCard()
    }

    private func periodLabel(for product: Product) -> String {
        guard let sub = product.subscription else { return "период" }
        switch sub.subscriptionPeriod.unit {
        case .day: return "день"
        case .week: return "неделя"
        case .month: return "мес"
        case .year: return "год"
        @unknown default: return "период"
        }
    }
}

#Preview {
    ProPaywallView()
        .environment(SubscriptionManager())
        .environment(AppPreferences())
}
