import Foundation

enum AdaptivePlanEngine {
    struct AdaptResult: Equatable {
        let tasks: [DailyTask]
        let message: String
    }

    /// Подстраивает только задачи **на сегодня**; остальные дни не трогаем.
    /// Сообщение всегда объясняет, что сделал «ментор» (пока без сетевого ИИ — правила + текст).
    static func adaptTodayPlan(
        allTasks: [DailyTask],
        mood: Int,
        energy: Int,
        horizonSummary: String?
    ) -> AdaptResult {
        let cal = Calendar.current
        let otherDays = allTasks.filter { !cal.isDateInToday($0.createdAt) }
        let today = allTasks.filter { cal.isDateInToday($0.createdAt) }
        let todayDone = today.filter(\.isDone)
        let todayUndone = today.filter { !$0.isDone }.sorted { $0.priority < $1.priority }

        if today.isEmpty {
            return AdaptResult(
                tasks: otherDays,
                message: MentorService.planAdaptationMessage(
                    mood: mood,
                    energy: energy,
                    beforeUndone: 0,
                    afterUndone: 0,
                    removedTitles: [],
                    horizonSummary: horizonSummary,
                    reason: .noTasksToday
                )
            )
        }

        let avg = (mood + energy) / 2
        let cap: Int
        switch avg {
        case ...2:
            cap = 2
        case 3:
            cap = 4
        default:
            cap = max(todayUndone.count, 6)
        }

        let kept = Array(todayUndone.prefix(cap))
        let dropped = Array(todayUndone.dropFirst(cap))
        let newTasks = otherDays + todayDone + kept

        let reason: AdaptReason
        if todayUndone.isEmpty {
            reason = .allDone
        } else if dropped.isEmpty {
            reason = avg >= 4 ? .alreadyStrong : .alreadyFits
        } else {
            reason = .simplified
        }

        let message = MentorService.planAdaptationMessage(
            mood: mood,
            energy: energy,
            beforeUndone: todayUndone.count,
            afterUndone: kept.count,
            removedTitles: dropped.map(\.title),
            horizonSummary: horizonSummary,
            reason: reason
        )

        return AdaptResult(tasks: newTasks, message: message)
    }

    /// До пяти локальных вариантов плана с разной «жёсткостью» (для офлайна и дополнения ответа ИИ).
    static func localPlanVariants(
        allTasks: [DailyTask],
        mood: Int,
        energy: Int,
        horizonSummary: String?
    ) -> [PlanVariant] {
        let labels = [
            "Очень лёгкий день",
            "Мягкий фокус",
            "Сбалансированно",
            "Побольше задач",
            "Максимум из списка"
        ]
        let moods = [max(1, mood - 2), max(1, mood - 1), mood, min(5, mood + 1), min(5, mood + 2)]
        let energies = [max(1, energy - 2), max(1, energy - 1), energy, min(5, energy + 1), min(5, energy + 2)]
        return (0..<5).map { i in
            let label = labels[i]
            let m = moods[i]
            let en = energies[i]
            let r = adaptTodayPlan(allTasks: allTasks, mood: m, energy: en, horizonSummary: horizonSummary)
            let cal = Calendar.current
            let titles = r.tasks.filter { cal.isDateInToday($0.createdAt) }.map(\.title)
            let finalTitles: [String]
            if titles.isEmpty {
                finalTitles = ["Короткая прогулка или перерыв 10 мин", "Один маленький шаг по цели"]
            } else {
                finalTitles = titles
            }
            return PlanVariant(title: label, taskTitles: finalTitles)
        }
    }
}

enum AdaptReason: Equatable {
    case noTasksToday
    case allDone
    case alreadyFits
    case alreadyStrong
    case simplified
}
