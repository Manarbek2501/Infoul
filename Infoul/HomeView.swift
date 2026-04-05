import SwiftUI

private enum HomeStatsTab: String, CaseIterable {
    case overview = "Обзор"
    case sleep = "Сон"
    case feelings = "Настроение"
}

struct HomeView: View {
    @Environment(PlanStore.self) private var store
    @Environment(SubscriptionManager.self) private var subs: SubscriptionManager
    @Environment(AppPreferences.self) private var prefs
    @State private var showMoodSheet = false
    @State private var moodLevel = 3
    @State private var energyLevel = 3
    @State private var showProPaywall = false
    @State private var statsTab: HomeStatsTab = .overview

    private var signal: BurnoutSignal? {
        BurnoutAnalyzer.analyze(store: store)
    }

    private var chartPoints: [MoodDayAggregate] {
        MoodInsights.dailyAggregates(store: store, lastDays: 22)
    }

    private var todayProgress: Double {
        let today = store.todayTasks()
        guard !today.isEmpty else { return 0 }
        return Double(today.filter(\.isDone).count) / Double(today.count)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    profileHeader

                    Picker("", selection: $statsTab) {
                        ForEach(HomeStatsTab.allCases, id: \.self) { tab in
                            Text(tab.rawValue).tag(tab)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.vertical, 4)

                    switch statsTab {
                    case .overview:
                        overviewSection
                    case .sleep:
                        sleepCard
                    case .feelings:
                        feelingsSection
                    }
                }
                .padding()
                .padding(.bottom, 8)
            }
            .background(prefs.canvasBackground)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("Infoul")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(prefs.accent)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 16) {
                        Image(systemName: "bubble.left.and.bubble.right")
                            .foregroundStyle(prefs.accent.opacity(0.85))
                        Image(systemName: "bell")
                            .foregroundStyle(prefs.accent.opacity(0.85))
                    }
                    .font(.body)
                }
            }
            .sheet(isPresented: $showMoodSheet) {
                moodSheet
            }
            .sheet(isPresented: $showProPaywall) {
                ProPaywallView()
                    .environment(subs)
            }
        }
    }

    private var profileHeader: some View {
        HStack(alignment: .center, spacing: 14) {
            ZStack {
                Circle()
                    .fill(prefs.accentMuted)
                Image(systemName: "person.fill")
                    .font(.title2)
                    .foregroundStyle(prefs.accent)
            }
            .frame(width: 52, height: 52)
            VStack(alignment: .leading, spacing: 6) {
                Text("Привет")
                    .font(.title3.weight(.semibold))
                Text("Расти без выгорания — в своём темпе.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color(.tertiarySystemFill))
                        Capsule()
                            .fill(prefs.accent)
                            .frame(width: max(8, geo.size.width * todayProgress))
                    }
                }
                .frame(height: 8)
                Text("План на сегодня: \(Int(todayProgress * 100))%")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 4)
    }

    private var overviewSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Настроение и энергия")
                    .font(.headline)
                HStack(spacing: 16) {
                    legendDot(prefs.chartMood, "Настроение")
                    legendDot(prefs.chartEnergy, "Энергия")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                MoodTrendChart(
                    points: chartPoints,
                    accent: prefs.accent,
                    chartMood: prefs.chartMood,
                    chartEnergy: prefs.chartEnergy
                )
            }
            .infoulCard()

            challengesSection

            if let signal {
                burnoutCard(signal)
            }

            todaySummary
        }
    }

    private func legendDot(_ color: Color, _ title: String) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color.opacity(0.85))
                .frame(width: 8, height: 8)
            Text(title)
        }
    }

    private var challengesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Мини-цели")
                    .font(.headline)
                Spacer()
                Text("скоро больше")
                    .font(.caption)
                    .foregroundStyle(prefs.accent)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    challengePill(
                        symbol: "leaf.fill",
                        title: "Серия",
                        subtitle: "\(MoodInsights.moodStreakDays(store: store)) дн.",
                        unlocked: MoodInsights.moodStreakDays(store: store) >= 3
                    )
                    challengePill(
                        symbol: "checkmark.circle.fill",
                        title: "Задачи",
                        subtitle: "\(MoodInsights.tasksCompletedThisWeek(store: store))/10",
                        unlocked: MoodInsights.tasksCompletedThisWeek(store: store) >= 10
                    )
                    challengePill(
                        symbol: "bubble.left.fill",
                        title: "Ментор",
                        subtitle: "чек-ин",
                        unlocked: !store.checkIns.isEmpty
                    )
                }
            }
        }
        .infoulCard()
    }

    private func challengePill(symbol: String, title: String, subtitle: String, unlocked: Bool) -> some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(unlocked ? prefs.accentMuted : Color(.tertiarySystemFill))
                    .frame(width: 64, height: 64)
                Image(systemName: symbol)
                    .font(.title2)
                    .foregroundStyle(unlocked ? prefs.accent : .secondary)
            }
            Text(title)
                .font(.caption.weight(.semibold))
            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(width: 96)
    }

    private var feelingsSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            quickMoodCard
            patternCard
            analyticsCard
        }
    }

    @ViewBuilder
    private var analyticsCard: some View {
        if subs.isProActive {
            VStack(alignment: .leading, spacing: 10) {
                Text("Аналитика за 7 дней (Pro)")
                    .font(.headline)
                if let text = MoodInsights.weeklySummary(store: store) {
                    Text(text)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .infoulCard()
        } else {
            VStack(alignment: .leading, spacing: 10) {
                Text("Персональная аналитика")
                    .font(.headline)
                Text("Сводка по настроению за неделю и тренды — в Infoul Pro.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button("Смотреть Infoul Pro") {
                    showProPaywall = true
                }
                .buttonStyle(.borderedProminent)
                .tint(prefs.accent)
            }
            .infoulCard()
        }
    }

    private func burnoutCard(_ signal: BurnoutSignal) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Color.orange)
            Text(signal.message)
                .font(.subheadline)
        }
        .infoulCard()
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Color.orange.opacity(0.35), lineWidth: 1)
        )
    }

    private var quickMoodCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Настроение за пару нажатий")
                .font(.headline)
            Button {
                showMoodSheet = true
            } label: {
                Label("Отметить настроение", systemImage: "face.smiling")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(prefs.accent)
        }
        .infoulCard()
    }

    private var sleepCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Сон (опционально)")
                .font(.headline)
            Text("Помогает предупреждать перегруз. Выключи трекинг, если не хочешь указывать.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Toggle("Учитывать сон", isOn: Binding(
                get: { store.sleepHoursLastNight != nil },
                set: { on in
                    if on {
                        store.sleepHoursLastNight = 7
                    } else {
                        store.sleepHoursLastNight = nil
                    }
                    store.save()
                }
            ))
            .tint(prefs.accent)
            if store.sleepHoursLastNight != nil {
                HStack {
                    Text("Часов прошлой ночью")
                    Spacer()
                    Text(String(format: "%.1f", store.sleepHoursLastNight ?? 0))
                        .foregroundStyle(.secondary)
                }
                Slider(
                    value: Binding(
                        get: { store.sleepHoursLastNight ?? 7 },
                        set: { store.sleepHoursLastNight = $0; store.save() }
                    ),
                    in: 0...12,
                    step: 0.5
                )
                .tint(prefs.accent)
            }
        }
        .infoulCard()
    }

    private var patternCard: some View {
        let cal = Calendar.current
        let weekday = cal.component(.weekday, from: .now)
        let sameWeekday = store.moodHistory.filter {
            cal.component(.weekday, from: $0.date) == weekday && $0.energy <= 2
        }
        let text: String
        if sameWeekday.count >= 2 {
            text = "Заметили паттерн: в этот день недели чаще низкая энергия. Можно закладывать полегче."
        } else {
            text = "Со временем Infoul подсветит паттерны — например, усталость по средам."
        }
        return Text(text)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .infoulCard()
    }

    private var todaySummary: some View {
        let today = store.todayTasks()
        let done = today.filter(\.isDone).count
        return VStack(alignment: .leading, spacing: 8) {
            Text("Сегодня")
                .font(.headline)
            Text("\(done) из \(today.count) задач сделано")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .infoulCard()
    }

    private var moodSheet: some View {
        NavigationStack {
            Form {
                Section("Настроение") {
                    Picker("Уровень", selection: $moodLevel) {
                        ForEach(1...5, id: \.self) { n in
                            Text("\(n)").tag(n)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                Section("Энергия") {
                    Picker("Уровень", selection: $energyLevel) {
                        ForEach(1...5, id: \.self) { n in
                            Text("\(n)").tag(n)
                        }
                    }
                    .pickerStyle(.segmented)
                }
            }
            .navigationTitle("Быстрый чек-ин")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { showMoodSheet = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        store.addMood(MoodEntry(mood: moodLevel, energy: energyLevel))
                        showMoodSheet = false
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

#Preview {
    HomeView()
        .environment(PlanStore())
        .environment(SubscriptionManager())
        .environment(AppPreferences())
}
