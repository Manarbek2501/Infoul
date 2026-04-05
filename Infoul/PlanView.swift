import SwiftUI

struct PlanView: View {
    @Environment(PlanStore.self) private var store
    @Environment(SubscriptionManager.self) private var subs: SubscriptionManager
    @Environment(AppPreferences.self) private var prefs
    @State private var newTitle = ""
    @State private var planText = ""
    @State private var horizon: PlanHorizon = .day
    @FocusState private var fieldFocused: Bool
    @State private var isAdapting = false
    @State private var showProPaywall = false

    @State private var showVariantSheet = false
    @State private var planSheetVariants: [PlanVariant] = []
    @State private var planSheetMessage = ""
    @State private var planUserWish = ""
    @State private var isRefreshingPlans = false

    var body: some View {
        NavigationStack {
            List {
                Section("План на период") {
                    if let hp = store.horizonPlan {
                        Text(hp.text)
                            .font(.subheadline)
                        Text("Горизонт: \(hp.horizon.titleRu)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    TextField("Опиши цель или план…", text: $planText, axis: .vertical)
                        .lineLimit(3...6)
                    Picker("Период", selection: $horizon) {
                        ForEach(PlanHorizon.allCases) { h in
                            Text(h.titleRu).tag(h)
                        }
                    }
                    Button("Сохранить план") {
                        let t = planText.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !t.isEmpty else { return }
                        store.setHorizonPlan(text: t, horizon: horizon)
                        planText = ""
                    }
                }

                Section("Задачи на сегодня") {
                    ForEach(store.todayTasks()) { task in
                        HStack {
                            Button {
                                store.toggleTask(task.id)
                            } label: {
                                Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(task.isDone ? .green : .secondary)
                            }
                            .buttonStyle(.plain)
                            Text(task.title)
                                .strikethrough(task.isDone)
                                .foregroundStyle(task.isDone ? .secondary : .primary)
                        }
                    }
                    .onDelete { offsets in
                        let ids = offsets.map { store.todayTasks()[$0].id }
                        ids.forEach { store.removeTask($0) }
                    }

                    HStack {
                        TextField("Новая задача", text: $newTitle)
                            .focused($fieldFocused)
                        Button("Добавить") {
                            let t = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !t.isEmpty else { return }
                            store.addTask(t)
                            newTitle = ""
                            fieldFocused = false
                        }
                        .disabled(newTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }

                Section {
                    let (m, e) = store.latestMoodEnergy()
                    let hasKey = KeychainHelper.hasKeyForSelectedProvider
                    let aiUnlocked = subs.isProActive && hasKey
                    Button {
                        Task { await runAdaptation() }
                    } label: {
                        HStack {
                            if isAdapting {
                                ProgressView()
                            } else {
                                Label("Подстроить план под настроение", systemImage: "wand.and.stars")
                            }
                        }
                    }
                    .disabled(isAdapting)

                    if aiUnlocked {
                        Text("Pro: ИИ предложит 5 вариантов плана на день; можно добавить своё пожелание и пересобрать. Пакет ментора: \(prefs.mentorPackage.titleRu).")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else if subs.isProActive, !hasKey {
                        Text("Pro активна. Добавь API-ключ в «Настройках». Пока доступны 5 локальных вариантов плана.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Сейчас: 5 локальных вариантов под настроение \(m) и энергию \(e). С ИИ — Infoul Pro и ключ Groq/OpenAI.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Button("Узнать про Infoul Pro") {
                            showProPaywall = true
                        }
                        .font(.caption.weight(.semibold))
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(prefs.canvasBackground)
            .tint(prefs.accent)
            .navigationTitle("План")
            .sheet(isPresented: $showProPaywall) {
                ProPaywallView()
                    .environment(subs)
            }
            .sheet(isPresented: $showVariantSheet) {
                PlanVariantsSheet(
                    mentorMessage: planSheetMessage,
                    variants: planSheetVariants,
                    userWish: $planUserWish,
                    isLoading: isRefreshingPlans,
                    onPick: { v in
                        store.replaceTodayTasks(with: v.taskTitles)
                    },
                    onRefresh: {
                        Task { await refreshPlanVariantsAI() }
                    }
                )
                .environment(prefs)
            }
        }
    }

    private func mergedVariants(ai: [PlanVariant], mood: Int, energy: Int) -> [PlanVariant] {
        var out = Array(ai.prefix(5))
        let local = AdaptivePlanEngine.localPlanVariants(
            allTasks: store.tasks,
            mood: mood,
            energy: energy,
            horizonSummary: store.horizonPlan?.text
        )
        var i = 0
        while out.count < 5, i < local.count {
            let cand = local[i]
            i += 1
            if out.contains(where: { $0.title == cand.title }) { continue }
            out.append(cand)
        }
        var j = 0
        while out.count < 5, !local.isEmpty {
            out.append(local[j % local.count])
            j += 1
        }
        return Array(out.prefix(5))
    }

    @MainActor
    private func runAdaptation() async {
        guard !isAdapting else { return }
        isAdapting = true
        defer { isAdapting = false }

        let (m, e) = store.latestMoodEnergy()
        let hp = store.horizonPlan
        let todayTitles = store.todayTasks().map(\.title)
        let sleep = store.sleepHoursLastNight

        AIProvider.ensureDefaults()
        let prov = AIProvider.selected

        if subs.isProActive, let key = KeychainHelper.readKey(for: prov), !key.isEmpty {
            let model = prov.resolvedModel()
            do {
                let result = try await OpenAIPlanService.adaptTodayPlanVariants(
                    endpoint: prov.chatCompletionsURL,
                    apiKey: key,
                    model: model,
                    useJSONResponseFormat: prov.usesJSONResponseFormat,
                    mood: m,
                    energy: e,
                    horizonSummary: hp?.text,
                    horizonTitle: hp?.horizon.titleRu,
                    todayTaskTitles: todayTitles,
                    sleepHours: sleep,
                    userExtraWish: planUserWish.isEmpty ? nil : planUserWish,
                    mentorStyle: prefs.mentorPackage
                )
                planSheetMessage = result.mentorMessage
                planSheetVariants = mergedVariants(ai: result.variants, mood: m, energy: e)
                showVariantSheet = true
            } catch {
                let local = AdaptivePlanEngine.adaptTodayPlan(
                    allTasks: store.tasks,
                    mood: m,
                    energy: e,
                    horizonSummary: hp?.text
                )
                planSheetMessage =
                    "Не удалось получить ответ ИИ: \(error.localizedDescription)\n\n\(local.message)\n\nНиже — локальные варианты."
                planSheetVariants = mergedVariants(ai: [], mood: m, energy: e)
                showVariantSheet = true
            }
        } else {
            let local = AdaptivePlanEngine.adaptTodayPlan(
                allTasks: store.tasks,
                mood: m,
                energy: e,
                horizonSummary: hp?.text
            )
            var msg = local.message
            if !subs.isProActive {
                msg += "\n\nInfoul Pro и ключ API — чтобы ИИ собрал 5 вариантов под тебя."
            } else if KeychainHelper.readKey(for: prov) == nil {
                msg += "\n\nДобавь ключ в «Настройках» для ИИ."
            }
            planSheetMessage = msg
            planSheetVariants = mergedVariants(ai: [], mood: m, energy: e)
            showVariantSheet = true
        }
    }

    @MainActor
    private func refreshPlanVariantsAI() async {
        guard !isRefreshingPlans else { return }
        let (m, e) = store.latestMoodEnergy()
        let hp = store.horizonPlan
        let todayTitles = store.todayTasks().map(\.title)
        let sleep = store.sleepHoursLastNight
        AIProvider.ensureDefaults()
        let prov = AIProvider.selected
        guard subs.isProActive, let key = KeychainHelper.readKey(for: prov), !key.isEmpty else { return }

        isRefreshingPlans = true
        defer { isRefreshingPlans = false }

        let model = prov.resolvedModel()
        do {
            let result = try await OpenAIPlanService.adaptTodayPlanVariants(
                endpoint: prov.chatCompletionsURL,
                apiKey: key,
                model: model,
                useJSONResponseFormat: prov.usesJSONResponseFormat,
                mood: m,
                energy: e,
                horizonSummary: hp?.text,
                horizonTitle: hp?.horizon.titleRu,
                todayTaskTitles: todayTitles,
                sleepHours: sleep,
                userExtraWish: planUserWish.isEmpty ? nil : planUserWish,
                mentorStyle: prefs.mentorPackage
            )
            planSheetMessage = result.mentorMessage
            planSheetVariants = mergedVariants(ai: result.variants, mood: m, energy: e)
        } catch {
            planSheetMessage = "Ошибка: \(error.localizedDescription)"
        }
    }
}

#Preview {
    PlanView()
        .environment(PlanStore())
        .environment(SubscriptionManager())
        .environment(AppPreferences())
}
