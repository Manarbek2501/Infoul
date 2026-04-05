import Foundation

enum OpenAIPlanError: LocalizedError {
    case invalidURL
    case emptyResponse
    case httpStatus(Int, String?)
    case decodeFailed(String)
    case network(Error)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Некорректный адрес API."
        case .emptyResponse:
            return "Пустой ответ от ИИ."
        case let .httpStatus(code, body):
            if code == 401 {
                return "Неверный API-ключ (401)."
            }
            if let body, !body.isEmpty {
                return "Ошибка сервера (\(code)): \(body.prefix(200))"
            }
            return "Ошибка сервера: HTTP \(code)."
        case let .decodeFailed(msg):
            return "Не удалось разобрать ответ ИИ: \(msg)"
        case let .network(err):
            return err.localizedDescription
        }
    }
}

enum OpenAIPlanService {
    private struct ChatRequestBody: Encodable {
        let model: String
        let messages: [Message]
        let temperature: Double
        let response_format: ResponseFormat?

        struct Message: Encodable {
            let role: String
            let content: String
        }

        struct ResponseFormat: Encodable {
            let type: String
        }

        enum CodingKeys: String, CodingKey {
            case model, messages, temperature, response_format
        }

        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(model, forKey: .model)
            try c.encode(messages, forKey: .messages)
            try c.encode(temperature, forKey: .temperature)
            if let rf = response_format {
                try c.encode(rf, forKey: .response_format)
            }
        }
    }

    private struct ChatResponse: Decodable {
        let choices: [Choice]

        struct Choice: Decodable {
            let message: Msg
        }

        struct Msg: Decodable {
            let content: String
        }
    }

    private struct PlanPayload: Decodable {
        let mentor_message: String?
        let today_task_titles: [String]?
    }

    /// Универсальный запрос (OpenAI, Groq и др. с тем же форматом `/v1/chat/completions`).
    static func adaptTodayPlan(
        endpoint: URL,
        apiKey: String,
        model: String,
        useJSONResponseFormat: Bool,
        mood: Int,
        energy: Int,
        horizonSummary: String?,
        horizonTitle: String?,
        todayTaskTitles: [String],
        sleepHours: Double?
    ) async throws -> (mentorMessage: String, taskTitles: [String]) {
        let userBlock = buildUserPrompt(
            mood: mood,
            energy: energy,
            horizonSummary: horizonSummary,
            horizonTitle: horizonTitle,
            todayTaskTitles: todayTaskTitles,
            sleepHours: sleepHours
        )

        let jsonHint = useJSONResponseFormat
            ? "Отвечай ТОЛЬКО одним JSON-объектом без markdown и без текста вокруг."
            : "Отвечай ТОЛЬКО одним JSON-объектом в одной строке или блоке, без markdown-ограждений ```, без пояснений до и после."

        let system = """
        Ты спокойный ИИ-ментор приложения Infoul. Помогаешь без выгорания: план подстраивается под настроение и энергию пользователя (шкала 1–5).
        \(jsonHint) Поля JSON:
        - mentor_message (string): коротко по-русски, сочувственно, 2–4 предложения — что ты сделал с планом и почему.
        - today_task_titles (array of string): итоговый список задач на СЕГОДНЯ (3–8 пунктов при норме; при очень низкой энергии 1–3 коротких шага). Можно переформулировать или объединить старые задачи, убрать лишнее, добавить один мягкий шаг про отдых если уместно. Заголовки короткие, на русском.
        """

        let rf: ChatRequestBody.ResponseFormat? = useJSONResponseFormat ? .init(type: "json_object") : nil

        let body = ChatRequestBody(
            model: model,
            messages: [
                .init(role: "system", content: system),
                .init(role: "user", content: userBlock)
            ],
            temperature: 0.65,
            response_format: rf
        )

        var req = URLRequest(url: endpoint)
        req.httpMethod = "POST"
        req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONEncoder().encode(body)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: req)
        } catch {
            throw OpenAIPlanError.network(error)
        }

        guard let http = response as? HTTPURLResponse else {
            throw OpenAIPlanError.httpStatus(-1, nil)
        }

        guard (200...299).contains(http.statusCode) else {
            let snippet = String(data: data, encoding: .utf8)
            throw OpenAIPlanError.httpStatus(http.statusCode, snippet)
        }

        let decoded: ChatResponse
        do {
            decoded = try JSONDecoder().decode(ChatResponse.self, from: data)
        } catch {
            throw OpenAIPlanError.decodeFailed(error.localizedDescription)
        }

        guard let raw = decoded.choices.first?.message.content else {
            throw OpenAIPlanError.emptyResponse
        }

        return try parsePlanJSON(raw)
    }

    // MARK: - Несколько вариантов плана (минимум 5)

    private struct MultiPlanPayload: Decodable {
        let mentor_message: String?
        let plan_options: [PlanOptionDTO]?
    }

    private struct PlanOptionDTO: Decodable {
        let title: String?
        let today_task_titles: [String]?
    }

    struct AIPlanVariantsResult: Equatable {
        let mentorMessage: String
        let variants: [PlanVariant]
    }

    static func adaptTodayPlanVariants(
        endpoint: URL,
        apiKey: String,
        model: String,
        useJSONResponseFormat: Bool,
        mood: Int,
        energy: Int,
        horizonSummary: String?,
        horizonTitle: String?,
        todayTaskTitles: [String],
        sleepHours: Double?,
        userExtraWish: String?,
        mentorStyle: MentorPackage
    ) async throws -> AIPlanVariantsResult {
        let userBlock = buildUserPromptVariants(
            mood: mood,
            energy: energy,
            horizonSummary: horizonSummary,
            horizonTitle: horizonTitle,
            todayTaskTitles: todayTaskTitles,
            sleepHours: sleepHours,
            userExtraWish: userExtraWish
        )

        let jsonHint = useJSONResponseFormat
            ? "Отвечай ТОЛЬКО одним JSON-объектом без markdown и без текста вокруг."
            : "Отвечай ТОЛЬКО одним JSON-объектом в одной строке или блоке, без markdown-ограждений ```, без пояснений до и после."

        let system = """
        Ты спокойный ИИ-ментор приложения Infoul. Помогаешь без выгорания: план подстраивается под настроение и энергию пользователя (шкала 1–5).
        \(jsonHint)
        Поля JSON:
        - mentor_message (string): 2–4 предложения по-русски — что ты предлагаешь и почему.
        - plan_options (array): РОВНО 5 объектов. Каждый объект:
          - title (string): короткое название варианта (например «Мягкий день», «Фокус на работе»).
          - today_task_titles (array of string): 3–9 коротких задач на СЕГОДНЯ на русском; варианты должны заметно отличаться по нагрузке или фокусу.
        Не дублируй одинаковые списки во всех пяти вариантах.
        \(mentorStyle.aiStyleSuffix)
        """

        let rf: ChatRequestBody.ResponseFormat? = useJSONResponseFormat ? .init(type: "json_object") : nil

        let body = ChatRequestBody(
            model: model,
            messages: [
                .init(role: "system", content: system),
                .init(role: "user", content: userBlock)
            ],
            temperature: 0.72,
            response_format: rf
        )

        var req = URLRequest(url: endpoint)
        req.httpMethod = "POST"
        req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONEncoder().encode(body)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: req)
        } catch {
            throw OpenAIPlanError.network(error)
        }

        guard let http = response as? HTTPURLResponse else {
            throw OpenAIPlanError.httpStatus(-1, nil)
        }

        guard (200...299).contains(http.statusCode) else {
            let snippet = String(data: data, encoding: .utf8)
            throw OpenAIPlanError.httpStatus(http.statusCode, snippet)
        }

        let decoded: ChatResponse
        do {
            decoded = try JSONDecoder().decode(ChatResponse.self, from: data)
        } catch {
            throw OpenAIPlanError.decodeFailed(error.localizedDescription)
        }

        guard let raw = decoded.choices.first?.message.content else {
            throw OpenAIPlanError.emptyResponse
        }

        return try parseMultiPlanJSON(raw)
    }

    private static func buildUserPromptVariants(
        mood: Int,
        energy: Int,
        horizonSummary: String?,
        horizonTitle: String?,
        todayTaskTitles: [String],
        sleepHours: Double?,
        userExtraWish: String?
    ) -> String {
        var lines: [String] = []
        lines.append("Настроение (1–5): \(mood). Энергия (1–5): \(energy).")
        if let h = horizonTitle {
            lines.append("Горизонт плана: \(h).")
        }
        if let s = horizonSummary, !s.isEmpty {
            lines.append("Текст плана/цели пользователя: \(s)")
        }
        if !todayTaskTitles.isEmpty {
            lines.append("Текущие задачи на сегодня (можно менять): \(todayTaskTitles.joined(separator: " | "))")
        } else {
            lines.append("Сегодня задач ещё нет — предложи реалистичные варианты с учётом настроения и цели.")
        }
        if let sleep = sleepHours {
            lines.append("Сон прошлой ночью (часы): \(sleep).")
        }
        if let w = userExtraWish?.trimmingCharacters(in: .whitespacesAndNewlines), !w.isEmpty {
            lines.append("Пожелание пользователя к плану (обязательно учти во всех вариантах): \(w)")
        }
        lines.append("Верни JSON с полями mentor_message и plan_options (ровно 5 элементов).")
        return lines.joined(separator: "\n")
    }

    private static func parseMultiPlanJSON(_ content: String) throws -> AIPlanVariantsResult {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let start = trimmed.firstIndex(of: "{"), let end = trimmed.lastIndex(of: "}") else {
            throw OpenAIPlanError.decodeFailed("Нет JSON в ответе")
        }
        let sub = String(trimmed[start...end])
        guard let data = sub.data(using: .utf8) else {
            throw OpenAIPlanError.decodeFailed("Кодировка")
        }
        let payload: MultiPlanPayload
        do {
            payload = try JSONDecoder().decode(MultiPlanPayload.self, from: data)
        } catch {
            throw OpenAIPlanError.decodeFailed(error.localizedDescription)
        }
        let msg = payload.mentor_message?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
            ?? "Вот несколько вариантов плана на сегодня — выбери тот, что ближе к состоянию."
        let rawOptions = payload.plan_options ?? []
        var variants: [PlanVariant] = []
        for opt in rawOptions.prefix(10) {
            let title = opt.title?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty ?? "Вариант"
            let titles = (opt.today_task_titles ?? [])
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            if !titles.isEmpty {
                variants.append(PlanVariant(title: title, taskTitles: Array(titles.prefix(12))))
            }
        }
        return AIPlanVariantsResult(mentorMessage: msg, variants: variants)
    }

    private static func buildUserPrompt(
        mood: Int,
        energy: Int,
        horizonSummary: String?,
        horizonTitle: String?,
        todayTaskTitles: [String],
        sleepHours: Double?
    ) -> String {
        var lines: [String] = []
        lines.append("Настроение (1–5): \(mood). Энергия (1–5): \(energy).")
        if let h = horizonTitle {
            lines.append("Горизонт плана: \(h).")
        }
        if let s = horizonSummary, !s.isEmpty {
            lines.append("Текст плана/цели пользователя: \(s)")
        }
        if !todayTaskTitles.isEmpty {
            lines.append("Текущие задачи на сегодня (можно менять): \(todayTaskTitles.joined(separator: " | "))")
        } else {
            lines.append("Сегодня задач ещё нет — предложи реалистичный список с учётом настроения и цели.")
        }
        if let sleep = sleepHours {
            lines.append("Сон прошлой ночью (часы): \(sleep).")
        }
        lines.append("Собери итоговый план на сегодня в JSON с полями mentor_message и today_task_titles.")
        return lines.joined(separator: "\n")
    }

    private static func parsePlanJSON(_ content: String) throws -> (String, [String]) {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let start = trimmed.firstIndex(of: "{"), let end = trimmed.lastIndex(of: "}") else {
            throw OpenAIPlanError.decodeFailed("Нет JSON в ответе")
        }
        let sub = String(trimmed[start...end])
        guard let data = sub.data(using: .utf8) else {
            throw OpenAIPlanError.decodeFailed("Кодировка")
        }
        let payload: PlanPayload
        do {
            payload = try JSONDecoder().decode(PlanPayload.self, from: data)
        } catch {
            throw OpenAIPlanError.decodeFailed(error.localizedDescription)
        }
        let msg = payload.mentor_message?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty ?? "План обновлён под твоё состояние."
        let titles = (payload.today_task_titles ?? [])
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let capped = Array(titles.prefix(12))
        return (msg, capped)
    }
}

private extension String {
    var nilIfEmpty: String? {
        isEmpty ? nil : self
    }
}
