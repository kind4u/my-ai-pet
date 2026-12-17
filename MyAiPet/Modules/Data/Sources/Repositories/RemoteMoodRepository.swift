import Domain

public final class RemoteMoodRepository: MoodRepository {
    private let apiClient: APIClientProtocol

    public init(apiClient: APIClientProtocol) {
        self.apiClient = apiClient
    }

    public func visit() async throws -> PetMood {
        try PetMoodDTO.toDomain(try await apiClient.invoke("mood"))
    }

    public func setForTesting(_ value: Int) async throws -> PetMood {
        let mood = try PetMoodDTO.toDomain(try await apiClient.invoke("dev-mood", body: .object(["mood": .int(value)])))
        return PetMood(value: mood.value, absenceDelta: 0)
    }
}
