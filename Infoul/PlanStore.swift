import Foundation
import Observation

@Observable
final class PlanStore {
    private let defaults = UserDefaults.standard
    private let tasksKey = "infoul.tasks"
    private let moodsKey = "infoul.moods"
    private let checkInsKey = "infoul.checkins"
    private let horizonKey = "infoul.horizon"
    private let onboardingKey = "infoul.onboarding"
    private let sleepHoursKey = "infoul.sleepHours"
    private let chatKey = "infoul.chatMessages"

    var tasks: [DailyTask] = []
    var moodHistory: [MoodEntry] = []
    var checkIns: [CheckInRecord] = []
    var horizonPlan: HorizonPlan?
    var hasSeenOnboarding: Bool = false
    var sleepHoursLastNight: Double?
    var chatMessages: [ChatMessage] = []

    init() {
        load()
    }

    func load() {
        if let data = defaults.data(forKey: tasksKey),
           let decoded = try? JSONDecoder().decode([DailyTask].self, from: data) {
            tasks = decoded
        }
        if let data = defaults.data(forKey: moodsKey),
           let decoded = try? JSONDecoder().decode([MoodEntry].self, from: data) {
            moodHistory = decoded
        }
        if let data = defaults.data(forKey: checkInsKey),
           let decoded = try? JSONDecoder().decode([CheckInRecord].self, from: data) {
            checkIns = decoded
        }
        if let data = defaults.data(forKey: horizonKey),
           let decoded = try? JSONDecoder().decode(HorizonPlan.self, from: data) {
            horizonPlan = decoded
        }
        hasSeenOnboarding = defaults.bool(forKey: onboardingKey)
        if defaults.object(forKey: sleepHoursKey) != nil {
            sleepHoursLastNight = defaults.double(forKey: sleepHoursKey)
        }
        if let data = defaults.data(forKey: chatKey),
           let decoded = try? JSONDecoder().decode([ChatMessage].self, from: data) {
            chatMessages = decoded
        }
    }

    func save() {
        if let data = try? JSONEncoder().encode(tasks) {
            defaults.set(data, forKey: tasksKey)
        }
        if let data = try? JSONEncoder().encode(moodHistory) {
            defaults.set(data, forKey: moodsKey)
        }
        if let data = try? JSONEncoder().encode(checkIns) {
            defaults.set(data, forKey: checkInsKey)
        }
        if let p = horizonPlan, let data = try? JSONEncoder().encode(p) {
            defaults.set(data, forKey: horizonKey)
        } else {
            defaults.removeObject(forKey: horizonKey)
        }
        defaults.set(hasSeenOnboarding, forKey: onboardingKey)
        if let s = sleepHoursLastNight {
            defaults.set(s, forKey: sleepHoursKey)
        } else {
            defaults.removeObject(forKey: sleepHoursKey)
        }
        if let data = try? JSONEncoder().encode(chatMessages) {
            defaults.set(data, forKey: chatKey)
        } else {
            defaults.removeObject(forKey: chatKey)
        }
    }

    func setOnboardingDone() {
        hasSeenOnboarding = true
        save()
    }

    func addTask(_ title: String) {
        let t = DailyTask(title: title, priority: tasks.count + 1)
        tasks.append(t)
        save()
    }

    func toggleTask(_ id: UUID) {
        guard let i = tasks.firstIndex(where: { $0.id == id }) else { return }
        tasks[i].isDone.toggle()
        save()
    }

    func removeTask(_ id: UUID) {
        tasks.removeAll { $0.id == id }
        save()
    }

    func replaceTasks(_ new: [DailyTask]) {
        tasks = new
        save()
    }

    /// Заменяет только задачи на сегодня; задачи с других дат не трогает.
    func replaceTodayTasks(with titles: [String]) {
        let cal = Calendar.current
        let other = tasks.filter { !cal.isDateInToday($0.createdAt) }
        let fresh = titles.enumerated().map { index, title in
            DailyTask(title: title, isDone: false, priority: index + 1, createdAt: .now)
        }
        tasks = other + fresh
        save()
    }

    func addMood(_ entry: MoodEntry) {
        moodHistory.append(entry)
        save()
    }

    func addCheckIn(_ record: CheckInRecord) {
        checkIns.append(record)
        save()
    }

    func setHorizonPlan(text: String, horizon: PlanHorizon) {
        horizonPlan = HorizonPlan(text: text, horizon: horizon, updatedAt: .now)
        save()
    }

    func todayTasks() -> [DailyTask] {
        let cal = Calendar.current
        return tasks.filter { cal.isDateInToday($0.createdAt) }
    }

    func checkInCompleted(for slot: CheckInSlot, on day: Date = .now) -> Bool {
        let cal = Calendar.current
        return checkIns.contains { $0.slot == slot && cal.isDate($0.date, inSameDayAs: day) }
    }

    func missedTasksCount(days: Int = 7) -> Int {
        let cal = Calendar.current
        guard let start = cal.date(byAdding: .day, value: -days, to: cal.startOfDay(for: .now)) else {
            return 0
        }
        return tasks.filter { !$0.isDone && $0.createdAt < start }.count
    }

    /// Последние настроение и энергия для адаптации плана.
    func latestMoodEnergy() -> (mood: Int, energy: Int) {
        if let last = moodHistory.sorted(by: { $0.date > $1.date }).first {
            return (last.mood, last.energy)
        }
        if let lastCheck = checkIns.sorted(by: { $0.date > $1.date }).first {
            return (lastCheck.mood, lastCheck.energy)
        }
        return (3, 3)
    }

    func appendChatMessage(_ m: ChatMessage) {
        chatMessages.append(m)
        save()
    }

    func clearChatMessages() {
        chatMessages = []
        save()
    }
}
