import Core
import Domain
import Foundation

public final class RemoteChatRepository: ChatRepository {
    private let apiClient: APIClientProtocol

    public init(apiClient: APIClientProtocol) {
        self.apiClient = apiClient
    }

    public func summarizeConversations() async throws -> Int {
        let json = try await apiClient.invoke("summarize", body: .object([
            "timeZone": .string(TimeZone.current.identifier),
        ]))
        return json["summarized"]?.intValue ?? 0
    }

    public func send(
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

        let json = try await apiClient.invoke("chat", body: .object([
            "message": .string(message),
            "history": .array(historyJSON),
            "situation": situationJSON,
            "conversationId": .string(situation.conversationId.uuidString.lowercased()),
        ]))

        return try ChatOutcomeDTO.toDomain(json)
    }
}
