import Foundation

struct BurnoutSignal: Equatable {
    let message: String
    let severity: Int
}

enum BurnoutAnalyzer {
    static func analyze(store: PlanStore) -> BurnoutSignal? {
        let missed = store.missedTasksCount(days: 7)
        let recent = Array(store.moodHistory.suffix(8))
        let lowStreak = recent.filter { $0.mood <= 2 && $0.energy <= 2 }.count

        if let sleep = store.sleepHoursLastNight, sleep > 0, sleep < 5 {
            return BurnoutSignal(
                message: "Мало сна — сегодня лучше снизить нагрузку.",
                severity: 2
            )
        }
        if missed >= 5 {
            return BurnoutSignal(
                message: "Много отложенных задач. Давай упростим план и восстановим ритм.",
                severity: 3
            )
        }
        if lowStreak >= 3 {
            return BurnoutSignal(
                message: "Несколько дней подряд низкая энергия. Замедлимся и позаботимся о себе.",
                severity: 2
            )
        }
        return nil
    }
}
