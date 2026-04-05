import Foundation
import StoreKit

struct DailyTask: Identifiable, Codable, Equatable {
    var id: UUID
    var title: String
    var isDone: Bool
    var priority: Int
    var createdAt: Date

    init(
        id: UUID = UUID(),
        title: String,
        isDone: Bool = false,
        priority: Int = 1,
        createdAt: Date = .now
    ) {
        self.id = id
        self.title = title
        self.isDone = isDone
        self.priority = priority
        self.createdAt = createdAt
    }
}

struct MoodEntry: Identifiable, Codable, Equatable {
    var id: UUID
    var date: Date
    var mood: Int
    var energy: Int
    var note: String?

    init(
        id: UUID = UUID(),
        date: Date = .now,
        mood: Int,
        energy: Int,
        note: String? = nil
    ) {
        self.id = id
        self.date = date
        self.mood = min(5, max(1, mood))
        self.energy = min(5, max(1, energy))
        self.note = note
    }
}

enum CheckInSlot: String, Codable, CaseIterable, Identifiable {
    case morning
    case afternoon
    case evening

    var id: String { rawValue }

    var titleRu: String {
        switch self {
        case .morning: return "Утро"
        case .afternoon: return "День"
        case .evening: return "Вечер"
        }
    }

    var timeRangeRu: String {
        switch self {
        case .morning: return "до 12:00"
        case .afternoon: return "12:00–18:00"
        case .evening: return "после 18:00"
        }
    }

    var symbolName: String {
        switch self {
        case .morning: return "sun.horizon.fill"
        case .afternoon: return "sun.max.fill"
        case .evening: return "moon.stars.fill"
        }
    }
}

struct CheckInRecord: Identifiable, Codable, Equatable {
    var id: UUID
    var slot: CheckInSlot
    var date: Date
    var mood: Int
    var energy: Int
    var userMessage: String
    var mentorReply: String

    init(
        id: UUID = UUID(),
        slot: CheckInSlot,
        date: Date = .now,
        mood: Int,
        energy: Int,
        userMessage: String,
        mentorReply: String
    ) {
        self.id = id
        self.slot = slot
        self.date = date
        self.mood = min(5, max(1, mood))
        self.energy = min(5, max(1, energy))
        self.userMessage = userMessage
        self.mentorReply = mentorReply
    }
}

struct HorizonPlan: Codable, Equatable {
    var text: String
    var horizon: PlanHorizon
    var updatedAt: Date
}

enum PlanHorizon: String, Codable, CaseIterable, Identifiable {
    case day
    case week
    case month
    case custom

    var id: String { rawValue }

    var titleRu: String {
        switch self {
        case .day: return "День"
        case .week: return "Неделя"
        case .month: return "Месяц"
        case .custom: return "Свой срок"
        }
    }
}

/// Сообщение в чате с ИИ-ментором.
struct ChatMessage: Identifiable, Codable, Equatable {
    var id: UUID
    var role: String
    var text: String
    var createdAt: Date

    init(id: UUID = UUID(), role: String, text: String, createdAt: Date = .now) {
        self.id = id
        self.role = role
        self.text = text
        self.createdAt = createdAt
    }

    var isUser: Bool { role == "user" }
}

/// Один из вариантов плана на день от ИИ.
struct PlanVariant: Identifiable, Equatable {
    let id: UUID
    var title: String
    var taskTitles: [String]

    init(id: UUID = UUID(), title: String, taskTitles: [String]) {
        self.id = id
        self.title = title
        self.taskTitles = taskTitles
    }
}

// MARK: - Подписки (StoreKit)

/// Идентификаторы подписок в App Store Connect должны совпадать с этими значениями.
enum SubscriptionProductIDs {
    static let proMonthly = "com.infoul.app.pro.monthly"
    static let proYearly = "com.infoul.app.pro.yearly"

    static var all: [String] { [proMonthly, proYearly] }
}

@MainActor
@Observable
final class SubscriptionManager {
    private(set) var products: [Product] = []
    private(set) var isProActive = false
    var isLoadingProducts = false
    var lastError: String?

    init() {
        Task { @MainActor in
            for await update in Transaction.updates {
                await handle(transactionUpdate: update)
            }
        }
        Task { await loadProducts(); await refreshEntitlements() }
    }

    private func handle(transactionUpdate: VerificationResult<Transaction>) async {
        if case .verified(let t) = transactionUpdate {
            await t.finish()
        }
        await refreshEntitlements()
    }

    func loadProducts() async {
        isLoadingProducts = true
        lastError = nil
        defer { isLoadingProducts = false }
        do {
            let loaded = try await Product.products(for: SubscriptionProductIDs.all)
            products = loaded.sorted { lhs, rhs in
                sortRank(lhs) < sortRank(rhs)
            }
        } catch {
            lastError = error.localizedDescription
            products = []
        }
    }

    private func sortRank(_ p: Product) -> Int {
        switch p.id {
        case SubscriptionProductIDs.proMonthly: return 0
        case SubscriptionProductIDs.proYearly: return 1
        default: return 9
        }
    }

    func refreshEntitlements() async {
        var active = false
        for await entitlement in Transaction.currentEntitlements {
            guard case .verified(let t) = entitlement else { continue }
            if SubscriptionProductIDs.all.contains(t.productID) {
                active = true
                break
            }
        }
        isProActive = active
    }

    @discardableResult
    func purchase(_ product: Product) async -> Bool {
        lastError = nil
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                switch verification {
                case .verified(let t):
                    await t.finish()
                    await refreshEntitlements()
                    return true
                case .unverified(_, let err):
                    lastError = err.localizedDescription
                    return false
                }
            case .userCancelled:
                return false
            case .pending:
                lastError = "Покупка в ожидании (Ask to Buy или другая проверка)."
                return false
            @unknown default:
                return false
            }
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    func restorePurchases() async {
        lastError = nil
        do {
            try await AppStore.sync()
            await refreshEntitlements()
        } catch {
            lastError = error.localizedDescription
        }
    }

    /// Один тап: купить месячный Pro, иначе первый загруженный продукт.
    @discardableResult
    func purchaseSimpleDefault() async -> Bool {
        await loadProducts()
        if let monthly = products.first(where: { $0.id == SubscriptionProductIDs.proMonthly }) {
            return await purchase(monthly)
        }
        guard let first = products.first else {
            lastError = "Продукты не загружены. Проверь App Store Connect или StoreKit Configuration."
            return false
        }
        return await purchase(first)
    }
}
