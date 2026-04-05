import SwiftUI

private enum OpenAIModelOption: String, CaseIterable, Identifiable {
    case gpt4oMini = "gpt-4o-mini"
    case gpt4o = "gpt-4o"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .gpt4oMini: return "gpt-4o-mini"
        case .gpt4o: return "gpt-4o"
        }
    }
}

struct SettingsView: View {
    @Environment(SubscriptionManager.self) private var subs: SubscriptionManager
    @Environment(AppPreferences.self) private var prefs
    @Environment(NotificationManager.self) private var notifications
    @State private var showProPaywall = false
    @State private var provider: AIProvider = AIProvider.selected
    @State private var apiKeyDraft = ""
    @State private var openaiModel: String = UserDefaults.standard.string(forKey: "infoul.openai.model") ?? "gpt-4o-mini"
    @State private var groqModel: String = UserDefaults.standard.string(forKey: "infoul.groq.model") ?? GroqModelOption.defaultModel
    @State private var statusText: String?
    @State private var quickBuyBusy = false

    private var hasKeyForCurrent: Bool {
        KeychainHelper.hasKey(for: provider)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Infoul Pro — простое подключение") {
                    if subs.isProActive {
                        Label("Подписка активна", systemImage: "checkmark.seal.fill")
                            .foregroundStyle(.green)
                    }
                    Text("Один шаг: купить месячную подписку через Apple (если продукты настроены в App Store / StoreKit).")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button {
                        Task {
                            quickBuyBusy = true
                            let ok = await subs.purchaseSimpleDefault()
                            quickBuyBusy = false
                            statusText = ok ? "Готово." : (subs.lastError ?? "Не удалось. Открой полный экран Pro.")
                        }
                    } label: {
                        HStack {
                            if quickBuyBusy { ProgressView() }
                            Text(subs.isProActive ? "Продлить через экран Pro" : "Купить Pro в один тап")
                        }
                    }
                    .disabled(quickBuyBusy)
                    Button("Все тарифы и восстановление") {
                        showProPaywall = true
                    }
                    Button("Восстановить покупки") {
                        Task { await subs.restorePurchases() }
                    }
                }

                Section("Продукт") {
                    NavigationLink {
                        BusinessModelView()
                    } label: {
                        Label("Бизнес-модель Infoul", systemImage: "doc.text.fill")
                    }
                }

                Section("Тема оформления") {
                    Picker("Палитра", selection: Binding(
                        get: { prefs.visualTheme },
                        set: { prefs.setTheme($0, isPro: subs.isProActive) }
                    )) {
                        ForEach(AppVisualTheme.allCases) { t in
                            HStack {
                                Text(t.titleRu)
                                if t.requiresPro {
                                    Image(systemName: "lock.fill")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .tag(t)
                        }
                    }
                    Text("Премиальные темы — с Pro.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("Пакет ментора") {
                    Picker("Стиль ответов ИИ", selection: Binding(
                        get: { prefs.mentorPackage },
                        set: { prefs.setMentorPackage($0, isPro: subs.isProActive) }
                    )) {
                        ForEach(MentorPackage.allCases) { p in
                            Text(p.titleRu + (p.requiresPro ? " · Pro" : "")).tag(p)
                        }
                    }
                    Text(prefs.mentorPackage.subtitleRu)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("Уведомления") {
                    Toggle("Напоминания о чек-ине (утро, день, вечер)", isOn: Binding(
                        get: { prefs.checkInRemindersEnabled },
                        set: { prefs.checkInRemindersEnabled = $0 }
                    ))
                    .onChange(of: prefs.checkInRemindersEnabled) { _, on in
                        Task { await notifications.syncCheckInReminders(enabled: on) }
                    }
                    Text("Разреши уведомления в системном запросе — иначе напоминания не придут.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section {
                    Text(
                        "У OpenAI нет постоянного бесплатного API — оплата по использованию (иногда дают стартовые кредиты). " +
                            "Groq — отдельный сервис с бесплатным лимитом запросов; ключ бесплатно в консоли Groq."
                    )
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                }

                Section("Провайдер ИИ") {
                    Picker("Кто отвечает", selection: $provider) {
                        ForEach(AIProvider.allCases) { p in
                            Text(p.title).tag(p)
                        }
                    }
                    .onChange(of: provider) { _, new in
                        AIProvider.setSelected(new)
                    }

                    Text(provider.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("API-ключ") {
                    if hasKeyForCurrent {
                        Label("Ключ для «\(provider.title)» сохранён", systemImage: "checkmark.shield.fill")
                            .foregroundStyle(.green)
                    }
                    SecureField("Вставь ключ", text: $apiKeyDraft)
                        .textContentType(.password)
                        .autocorrectionDisabled()

                    Button("Сохранить ключ") {
                        let t = apiKeyDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !t.isEmpty else {
                            statusText = "Вставь ключ."
                            return
                        }
                        if KeychainHelper.saveKey(t, for: provider) {
                            apiKeyDraft = ""
                            statusText = "Ключ сохранён."
                        } else {
                            statusText = "Не удалось сохранить в Keychain."
                        }
                    }

                    Button("Удалить ключ для этого провайдера", role: .destructive) {
                        KeychainHelper.deleteKey(for: provider)
                        apiKeyDraft = ""
                        statusText = "Ключ удалён."
                    }

                    switch provider {
                    case .openai:
                        Picker("Модель OpenAI", selection: $openaiModel) {
                            ForEach(OpenAIModelOption.allCases) { opt in
                                Text(opt.title).tag(opt.rawValue)
                            }
                        }
                        .onChange(of: openaiModel) { _, new in
                            AIProvider.setModel(new, for: .openai)
                        }
                        Link("Ключ и биллинг: platform.openai.com", destination: URL(string: "https://platform.openai.com/api-keys")!)
                    case .groq:
                        Picker("Модель Groq", selection: $groqModel) {
                            ForEach(GroqModelOption.allCases) { opt in
                                Text(opt.title).tag(opt.rawValue)
                            }
                        }
                        .onChange(of: groqModel) { _, new in
                            AIProvider.setModel(new, for: .groq)
                        }
                        Link("Бесплатный ключ: console.groq.com", destination: URL(string: "https://console.groq.com/keys")!)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(prefs.canvasBackground)
            .tint(prefs.accent)
            .navigationTitle("Настройки")
            .onAppear {
                AIProvider.ensureDefaults()
                provider = AIProvider.selected
                openaiModel = UserDefaults.standard.string(forKey: "infoul.openai.model") ?? "gpt-4o-mini"
                groqModel = UserDefaults.standard.string(forKey: "infoul.groq.model") ?? GroqModelOption.defaultModel
            }
            .alert("Статус", isPresented: Binding(
                get: { statusText != nil },
                set: { if !$0 { statusText = nil } }
            )) {
                Button("OK", role: .cancel) { statusText = nil }
            } message: {
                Text(statusText ?? "")
            }
            .sheet(isPresented: $showProPaywall) {
                ProPaywallView()
                    .environment(subs)
            }
            .task {
                await subs.refreshEntitlements()
            }
        }
    }
}

#Preview {
    SettingsView()
        .environment(SubscriptionManager())
        .environment(AppPreferences())
        .environment(NotificationManager())
}
