import Domain

public final class RemotePersonaRepository: PersonaRepository {
    private let apiClient: APIClientProtocol

    public init(apiClient: APIClientProtocol) {
        self.apiClient = apiClient
    }

    public func load() async throws -> PersonaSnapshot {
        let json = try await apiClient.invoke("persona", method: "GET")
        guard let catalog = json["catalog"].flatMap(PersonaCatalogDTO.toDomain) else {
            throw ClaudeError.unexpectedResponse
        }
        return PersonaSnapshot(persona: json["persona"].flatMap(PetPersonaDTO.toDomain), catalog: catalog)
    }

    public func save(_ persona: PetPersona) async throws -> PetPersona {
        let json = try await apiClient.invoke("persona", method: "PUT", body: PetPersonaDTO.request(from: persona))
        guard let saved = json["persona"].flatMap(PetPersonaDTO.toDomain) else {
            throw ClaudeError.unexpectedResponse
        }
        return saved
    }
}
