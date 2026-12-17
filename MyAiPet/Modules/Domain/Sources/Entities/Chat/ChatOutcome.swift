import Core

public enum ChatOutcome: Equatable, Sendable {
    case reply(ClaudeReply, watched: Bool, mood: Int?)
    case deflected([ReplySegment])
    case offTopicFallback(leaked: Bool)
    case leakFallback
    case cooldown(seconds: Int)
    case needsPersona
}

public struct ClaudeReply: Equatable, Sendable {
    public let segments: [ReplySegment]
    public let content: JSONValue
    public let inputTokens: Int
    public let outputTokens: Int

    public init(segments: [ReplySegment], content: JSONValue, inputTokens: Int, outputTokens: Int) {
        self.segments = segments
        self.content = content
        self.inputTokens = inputTokens
        self.outputTokens = outputTokens
    }
}
