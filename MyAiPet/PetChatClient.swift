import Foundation

enum ChatOutcome {
    case reply(ClaudeReply, watched: Bool, mood: Int?)
    case deflected([ReplySegment])
    case offTopicFallback(leaked: Bool)
    case leakFallback
    case cooldown(seconds: Int)
    case needsPersona
}

/// 주제 판정, 경고 누적, 출력 검사는 서버(chat 함수)가 하고, 앱은 결과에 맞는 말풍선만 골라요.
struct PetChatClient {
    func send(
        _ message: String,
        history: [ChatMessage],
        situation: ChatSituation
    ) async throws -> ChatOutcome {
        let historyJSON: [JSONValue] = history.map { message in
            .object(["role": .string(message.role.rawValue), "content": message.apiContent])
        }
        let situationJSON: JSONValue = .object([
            "startedAt": .string(situation.now.ISO8601Format()),
            "lastChatAt": situation.lastChatAt.map { .string($0.ISO8601Format()) } ?? .null,
            "timeZone": .string(TimeZone.current.identifier),
        ])

        let json = try await Backend.invoke("chat", body: .object([
            "message": .string(message),
            "history": .array(historyJSON),
            "situation": situationJSON,
            "conversationId": .string(situation.conversationId.uuidString.lowercased()),
        ]))

        let segments = (json["segments"]?.arrayValue ?? []).compactMap(ReplySegment.init(json:))

        switch json["kind"]?.stringValue {
        case "reply":
            guard !segments.isEmpty, let content = json["content"] else { throw ClaudeError.unexpectedResponse }
            return .reply(
                ClaudeReply(
                    segments: segments,
                    content: content,
                    inputTokens: json["inputTokens"]?.intValue ?? 0,
                    outputTokens: json["outputTokens"]?.intValue ?? 0
                ),
                watched: json["watching"]?.boolValue ?? false,
                mood: json["mood"]?.intValue
            )
        case "deflected":
            guard !segments.isEmpty else { throw ClaudeError.unexpectedResponse }
            return .deflected(segments)
        case "offTopicFallback":
            return .offTopicFallback(leaked: json["reason"]?.stringValue == "leaked")
        case "leakFallback":
            return .leakFallback
        case "cooldown":
            return .cooldown(seconds: json["cooldownSeconds"]?.intValue ?? 0)
        case "needsPersona":
            return .needsPersona
        case "refused":
            throw ClaudeError.refused
        default:
            throw ClaudeError.unexpectedResponse
        }
    }
}
