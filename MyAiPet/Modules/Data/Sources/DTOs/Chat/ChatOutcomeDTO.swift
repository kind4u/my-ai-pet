import Core
import Domain

enum ChatOutcomeDTO {
    static func toDomain(_ json: JSONValue) throws -> ChatOutcome {
        let segments = (json["segments"]?.arrayValue ?? []).compactMap(ReplySegmentDTO.toDomain)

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
