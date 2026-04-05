import Foundation

/// Одна точка на графике: средние настроение и энергия за календарный день.
struct MoodDayAggregate: Identifiable {
    let day: Date
    let moodAvg: Double
    let energyAvg: Double

    var id: Date { day }
}

/// Простая персональная сводка по настроению (Pro).
enum MoodInsights {
    static func weeklySummary(store: PlanStore) -> String? {
        let cal = Calendar.current
        guard let weekAgo = cal.date(byAdding: .day, value: -7, to: Date()) else { return nil }
        let entries = store.moodHistory.filter { $0.date >= weekAgo }
        guard !entries.isEmpty else {
            return "За 7 дней ещё нет отметок настроения. Загляни на главную — пара тапов, и сводка оживёт."
        }
        let avgMood = Double(entries.map(\.mood).reduce(0, +)) / Double(entries.count)
        let avgEnergy = Double(entries.map(\.energy).reduce(0, +)) / Double(entries.count)
        let lowDays = entries.filter { $0.mood <= 2 || $0.energy <= 2 }.count
        var parts: [String] = []
        parts.append("Записей за 7 дней: \(entries.count).")
        parts.append(String(format: "Среднее настроение: %.1f из 5, энергия: %.1f из 5.", avgMood, avgEnergy))
        if lowDays >= 3 {
            parts.append("Несколько тяжёлых дней подряд — имеет смысл чаще упрощать план и использовать чек-ины с ментором.")
        } else if lowDays == 0 {
            parts.append("Стабильный фон — можно держать чуть более смелый фокус, не забывая про отдых.")
        } else {
            parts.append("Бывают спады — это нормально; адаптивный план как раз для таких дней.")
        }
        return parts.joined(separator: " ")
    }

    /// Средние значения по дням за последние `lastDays` дней (по `moodHistory`).
    static func dailyAggregates(store: PlanStore, lastDays: Int) -> [MoodDayAggregate] {
        let cal = Calendar.current
        guard let start = cal.date(byAdding: .day, value: -lastDays, to: cal.startOfDay(for: .now)) else {
            return []
        }
        let relevant = store.moodHistory.filter { $0.date >= start }
        var buckets: [Date: (m: Int, e: Int, c: Int)] = [:]
        for entry in relevant {
            let d = cal.startOfDay(for: entry.date)
            var b = buckets[d] ?? (0, 0, 0)
            b.m += entry.mood
            b.e += entry.energy
            b.c += 1
            buckets[d] = b
        }
        return buckets.keys.sorted().map { d in
            let b = buckets[d]!
            return MoodDayAggregate(
                day: d,
                moodAvg: Double(b.m) / Double(b.c),
                energyAvg: Double(b.e) / Double(b.c)
            )
        }
    }

    /// Подряд идущие дни с хотя бы одной записью настроения (сегодня может быть пропущен — тогда считаем с вчера).
    static func moodStreakDays(store: PlanStore) -> Int {
        let cal = Calendar.current
        var count = 0
        var day = cal.startOfDay(for: .now)
        if !store.moodHistory.contains(where: { cal.isDate($0.date, inSameDayAs: day) }) {
            guard let prev = cal.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = cal.startOfDay(for: prev)
        }
        while store.moodHistory.contains(where: { cal.isDate($0.date, inSameDayAs: day) }) {
            count += 1
            guard let prev = cal.date(byAdding: .day, value: -1, to: day) else { break }
            day = cal.startOfDay(for: prev)
        }
        return count
    }

    static func tasksCompletedThisWeek(store: PlanStore) -> Int {
        let cal = Calendar.current
        guard let start = cal.date(byAdding: .day, value: -7, to: Date()) else { return 0 }
        return store.tasks.filter { $0.isDone && $0.createdAt >= start }.count
    }
}
