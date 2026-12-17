import Domain

public final class RemoteSessionRepository: SessionRepository {
    private let apiClient: APIClientProtocol

    public init(apiClient: APIClientProtocol) {
        self.apiClient = apiClient
    }

    public func ensureSignedIn() async throws {
        _ = try await apiClient.accessToken()
    }
}
