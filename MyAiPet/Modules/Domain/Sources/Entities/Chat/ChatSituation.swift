import Foundation

/// 대화를 시작한 시점의 상황. 한 대화 안에서는 고정해서 서버가 만드는 시스템 프롬프트가 바뀌지 않게 하고, conversationId로 서버가 대화를 묶어 요약해요.
public struct ChatSituation: Equatable, Sendable {
    public let conversationId: UUID
    public let now: Date
    public let lastChatAt: Date?

    public init(conversationId: UUID = UUID(), now: Date, lastChatAt: Date?) {
        self.conversationId = conversationId
        self.now = now
        self.lastChatAt = lastChatAt
    }
}
