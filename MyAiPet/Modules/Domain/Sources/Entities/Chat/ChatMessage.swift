import Core
import Foundation

public struct ChatMessage: Identifiable, Equatable, Sendable {
    public enum Role: String, Sendable {
        case user, assistant
    }

    public let id: UUID
    public let role: Role
    public let segments: [ReplySegment]
    /// thinking 블록까지 수정 없이 다시 보내야 해서 응답 원본을 그대로 보관해요.
    public let apiContent: JSONValue
    public var usage: String?
    public var isBlocked: Bool

    public init(
        id: UUID = UUID(),
        role: Role,
        segments: [ReplySegment],
        apiContent: JSONValue,
        usage: String? = nil,
        isBlocked: Bool = false
    ) {
        self.id = id
        self.role = role
        self.segments = segments
        self.apiContent = apiContent
        self.usage = usage
        self.isBlocked = isBlocked
    }

    public init(id: UUID = UUID(), role: Role, text: String, usage: String? = nil, isBlocked: Bool = false) {
        self.init(
            id: id,
            role: role,
            segments: [ReplySegment(id: id, kind: .dialogue, text: text)],
            apiContent: .string(text),
            usage: usage,
            isBlocked: isBlocked
        )
    }
}

public struct ReplySegment: Identifiable, Equatable, Sendable {
    public enum Kind: String, Sendable {
        case dialogue, narration
    }

    public let id: UUID
    public let kind: Kind
    public let text: String

    public init(id: UUID = UUID(), kind: Kind, text: String) {
        self.id = id
        self.kind = kind
        self.text = text
    }
}
