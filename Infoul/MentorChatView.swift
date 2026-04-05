import SwiftUI

struct MentorChatView: View {
    @Environment(PlanStore.self) private var store
    @Environment(SubscriptionManager.self) private var subs: SubscriptionManager
    @Environment(AppPreferences.self) private var prefs
    @State private var draft = ""
    @State private var sending = false
    @State private var errorText: String?
    @State private var showPaywall = false

    private var hasKey: Bool {
        KeychainHelper.hasKeyForSelectedProvider
    }

    private var canUseAI: Bool {
        subs.isProActive && hasKey
    }

    var body: some View {
        VStack(spacing: 0) {
            if !canUseAI {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Чат с ИИ-ментором")
                        .font(.headline)
                    Text("Нужны Infoul Pro и API-ключ (Groq или OpenAI) в Настройках. Так запросы идут через твой ключ — без отдельного сервера Infoul.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Button("Оформить Pro") {
                        showPaywall = true
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(prefs.accent)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .infoulCard()
                .padding()
            }

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        if store.chatMessages.isEmpty && canUseAI {
                            Text("Напиши, что на душе — ментор ответит с учётом твоего плана и выбранного пакета стиля.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity)
                                .padding()
                        }
                        ForEach(store.chatMessages) { m in
                            chatBubble(m)
                                .id(m.id)
                        }
                    }
                    .padding()
                }
                .onChange(of: store.chatMessages.count) { _, _ in
                    if let last = store.chatMessages.last {
                        withAnimation {
                            proxy.scrollTo(last.id, anchor: .bottom)
                        }
                    }
                }
            }

            if canUseAI {
                HStack(alignment: .bottom, spacing: 10) {
                    TextField("Сообщение ментору…", text: $draft, axis: .vertical)
                        .lineLimit(1...5)
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(.tertiarySystemFill)))

                    Button {
                        Task { await send() }
                    } label: {
                        if sending {
                            ProgressView()
                        } else {
                            Image(systemName: "arrow.up.circle.fill")
                                .font(.title)
                                .foregroundStyle(prefs.accent)
                        }
                    }
                    .disabled(sending || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding()
                .background(Color(.secondarySystemGroupedBackground))
            }
        }
        .background(prefs.canvasBackground)
        .sheet(isPresented: $showPaywall) {
            ProPaywallView()
                .environment(subs)
        }
        .alert("Не получилось отправить", isPresented: Binding(
            get: { errorText != nil },
            set: { if !$0 { errorText = nil } }
        )) {
            Button("OK", role: .cancel) { errorText = nil }
        } message: {
            Text(errorText ?? "")
        }
    }

    private func chatBubble(_ m: ChatMessage) -> some View {
        HStack {
            if m.isUser { Spacer(minLength: 40) }
            Text(m.text)
                .font(.subheadline)
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(m.isUser ? prefs.accent.opacity(0.22) : Color(.secondarySystemGroupedBackground))
                )
            if !m.isUser { Spacer(minLength: 40) }
        }
    }

    @MainActor
    private func send() async {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        sending = true
        defer { sending = false }
        draft = ""

        store.appendChatMessage(ChatMessage(role: "user", text: text))

        AIProvider.ensureDefaults()
        let prov = AIProvider.selected
        guard let key = KeychainHelper.readKey(for: prov), !key.isEmpty else {
            errorText = "Нет ключа API."
            return
        }

        let system = """
        Ты ИИ-ментор приложения Infoul. Помогаешь без выгорания: настроение, план, границы, самокомпассия.
        Отвечай по-русски, 2–8 предложений, без медицинских диагнозов и без обещаний «вылечить».
        Если нужен план — предлагай маленькие шаги.
        План пользователя (может быть пустым): \(store.horizonPlan?.text ?? "не указан")
        \(prefs.mentorPackage.aiStyleSuffix)
        """

        let transcript = store.chatMessages.map { ($0.role, $0.text) }

        do {
            let reply = try await OpenAIChatService.reply(
                endpoint: prov.chatCompletionsURL,
                apiKey: key,
                model: prov.resolvedModel(),
                systemPrompt: system,
                transcript: transcript
            )
            store.appendChatMessage(ChatMessage(role: "assistant", text: reply))
        } catch {
            errorText = error.localizedDescription
        }
    }
}
