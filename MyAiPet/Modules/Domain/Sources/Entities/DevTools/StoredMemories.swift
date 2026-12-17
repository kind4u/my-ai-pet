import Foundation

public struct StoredMemories: Equatable, Sendable {
    public struct Item: Identifiable, Equatable, Sendable {
        public let id: UUID
        public let content: String
        public let happenedAt: Date?
        public let expiresAt: Date?

        public init(id: UUID = UUID(), content: String, happenedAt: Date?, expiresAt: Date?) {
            self.id = id
            self.content = content
            self.happenedAt = happenedAt
            self.expiresAt = expiresAt
        }
    }

    public struct Pending: Identifiable, Equatable, Sendable {
        public let id: String
        public let startedAt: Date?
        public let messages: Int

        public init(id: String, startedAt: Date?, messages: Int) {
            self.id = id
            self.startedAt = startedAt
            self.messages = messages
        }
    }

    public let facts: [Item]
    public let events: [Item]
    public let pending: [Pending]

    public init(facts: [Item], events: [Item], pending: [Pending]) {
        self.facts = facts
        self.events = events
        self.pending = pending
    }
}
