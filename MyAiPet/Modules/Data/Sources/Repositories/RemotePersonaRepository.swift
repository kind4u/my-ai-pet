import Domain

public final class RemotePersonaRepository: PersonaRepository {
    private let apiClient: APIClientProtocol

    public init(apiClient: APIClientProtocol) {
        self.apiClient = apiClient
    }

    public func load() async throws -> PetPersona? {
        let json = try await apiClient.invoke("persona", method: "GET")
        return json["persona"].flatMap(PetPersonaDTO.toDomain)
    }

    public func save(_ persona: PetPersona) async throws -> PetPersona {
        let json = try await apiClient.invoke("persona", method: "PUT", body: PetPersonaDTO.request(from: persona))
        guard let saved = json["persona"].flatMap(PetPersonaDTO.toDomain) else {
            throw ClaudeError.unexpectedResponse
        }
        return saved
    }
}
