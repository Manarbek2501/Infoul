import Foundation

/// Провайдер чата с JSON-ответом (совместимый с OpenAI Chat Completions).
enum AIProvider: String, CaseIterable, Identifiable {
    /// Платно по факту использования; у новых аккаунтов иногда бывают стартовые кредиты — не «навсегда бесплатно».
    case openai
    /// Отдельный сервис с щедрым бесплатным лимитом (ключ на console.groq.com).
    case groq

    var id: String { rawValue }

    static let userDefaultsKey = "infoul.ai.provider"
    private static let openaiModelKey = "infoul.openai.model"
    private static let groqModelKey = "infoul.groq.model"

    static var selected: AIProvider {
        let raw = UserDefaults.standard.string(forKey: userDefaultsKey)
        if let raw, let p = AIProvider(rawValue: raw) { return p }
        return .groq
    }

    static func setSelected(_ p: AIProvider) {
        UserDefaults.standard.set(p.rawValue, forKey: userDefaultsKey)
    }

    var title: String {
        switch self {
        case .openai: return "OpenAI"
        case .groq: return "Groq (бесплатный tier)"
        }
    }

    var subtitle: String {
        switch self {
        case .openai: return "Платный API; ключ: platform.openai.com"
        case .groq: return "Бесплатный лимит; ключ: console.groq.com"
        }
    }

    var chatCompletionsURL: URL {
        switch self {
        case .openai:
            return URL(string: "https://api.openai.com/v1/chat/completions")!
        case .groq:
            return URL(string: "https://api.groq.com/openai/v1/chat/completions")!
        }
    }

    /// У OpenAI стабильно работает json_object; у Groq надёжнее опираться на промпт.
    var usesJSONResponseFormat: Bool {
        switch self {
        case .openai: return true
        case .groq: return false
        }
    }

    func resolvedModel() -> String {
        switch self {
        case .openai:
            return UserDefaults.standard.string(forKey: Self.openaiModelKey) ?? "gpt-4o-mini"
        case .groq:
            return UserDefaults.standard.string(forKey: Self.groqModelKey) ?? GroqModelOption.defaultModel
        }
    }

    static func setModel(_ model: String, for provider: AIProvider) {
        switch provider {
        case .openai:
            UserDefaults.standard.set(model, forKey: openaiModelKey)
        case .groq:
            UserDefaults.standard.set(model, forKey: groqModelKey)
        }
    }

    static func ensureDefaults() {
        if UserDefaults.standard.string(forKey: openaiModelKey) == nil {
            UserDefaults.standard.set("gpt-4o-mini", forKey: openaiModelKey)
        }
        if UserDefaults.standard.string(forKey: groqModelKey) == nil {
            UserDefaults.standard.set(GroqModelOption.defaultModel, forKey: groqModelKey)
        }
        if UserDefaults.standard.string(forKey: userDefaultsKey) == nil {
            UserDefaults.standard.set(AIProvider.groq.rawValue, forKey: userDefaultsKey)
        }
    }
}

enum GroqModelOption: String, CaseIterable, Identifiable {
    case llama33 = "llama-3.3-70b-versatile"
    case llama31Fast = "llama-3.1-8b-instant"

    static let defaultModel = GroqModelOption.llama31Fast.rawValue

    var id: String { rawValue }

    var title: String {
        switch self {
        case .llama33: return "Llama 3.3 70B"
        case .llama31Fast: return "Llama 3.1 8B (быстрее)"
        }
    }
}
