import Foundation

enum ChatOutcome {
    case reply(ClaudeReply, watched: Bool)
    case deflected(String)
    case offTopicFallback(leaked: Bool)
    case leakFallback
    case cooldown(seconds: Int)
}

/// 주제 판정, 경고 누적, 출력 검사는 서버(chat 함수)가 하고, 앱은 결과에 맞는 말풍선만 골라요.
struct PetChatClient {
    func send(
        _ message: String,
        history: [ChatMessage],
        sendsHistory: Bool,
        persona: PetPersona,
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
            "sendsHistory": .bool(sendsHistory),
            "persona": persona.requestJSON,
            "situation": situationJSON,
        ]))

        switch json["kind"]?.stringValue {
        case "reply":
            let content = json["content"] ?? .array([])
            return .reply(
                ClaudeReply(
                    text: content.joinedText,
                    content: content,
                    inputTokens: json["inputTokens"]?.intValue ?? 0,
                    outputTokens: json["outputTokens"]?.intValue ?? 0
                ),
                watched: json["watching"]?.boolValue ?? false
            )
        case "deflected":
            guard let text = json["text"]?.stringValue else { throw ClaudeError.unexpectedResponse }
            return .deflected(text)
        case "offTopicFallback":
            return .offTopicFallback(leaked: json["reason"]?.stringValue == "leaked")
        case "leakFallback":
            return .leakFallback
        case "cooldown":
            return .cooldown(seconds: json["cooldownSeconds"]?.intValue ?? 0)
        case "refused":
            throw ClaudeError.refused
        default:
            throw ClaudeError.unexpectedResponse
        }
    }
}

extension PetPersona {
    /// 서버가 이 값으로 성격 프롬프트를 만들어요.
    var requestJSON: JSONValue {
        .object([
            "name": .string(name),
            "ageMonths": .int(ageMonths),
            "temperament": temperament.map { .string($0.rawValue) } ?? .null,
            "address": address.map { .string($0.rawValue) } ?? .null,
        ])
    }
}
