import Foundation

/// Диалог с ментором через тот же Chat Completions API, что и план.
enum OpenAIChatService {
    private struct ChatRequestBody: Encodable {
        let model: String
        let messages: [Message]
        let temperature: Double

        struct Message: Encodable {
            let role: String
            let content: String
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

    static func reply(
        endpoint: URL,
        apiKey: String,
        model: String,
        systemPrompt: String,
        transcript: [(role: String, content: String)]
    ) async throws -> String {
        var msgs: [ChatRequestBody.Message] = [.init(role: "system", content: systemPrompt)]
        for t in transcript.suffix(24) {
            let role = t.role == "assistant" ? "assistant" : "user"
            msgs.append(.init(role: role, content: t.content))
        }

        let body = ChatRequestBody(model: model, messages: msgs, temperature: 0.7)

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

        return raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
