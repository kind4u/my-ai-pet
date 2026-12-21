import Core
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
        return PersonaSnapshot(
            persona: json["persona"].flatMap(PetPersonaDTO.toDomain),
            catalog: catalog,
            candidates: AdoptionCandidateDTO.list(json["candidates"])
        )
    }

    public func save(_ persona: PetPersona) async throws -> PetPersona {
        let json = try await apiClient.invoke("persona", method: "PUT", body: .object(PetPersonaDTO.profile(from: persona)))
        return try Self.persona(in: json)
    }

    public func drawCandidates(source: String) async throws -> [AdoptionCandidate] {
        let json = try await adoption("candidates", body: ["source": .string(source)])
        let candidates = AdoptionCandidateDTO.list(json["candidates"])
        guard !candidates.isEmpty else { throw ClaudeError.unexpectedResponse }
        return candidates
    }

    public func adopt(slot: Int, profile: PetPersona) async throws -> PetPersona {
        var body = PetPersonaDTO.profile(from: profile)
        body["slot"] = .int(slot)
        return try Self.persona(in: try await adoption("adopt", body: body))
    }

    public func resetForTesting() async throws {
        _ = try await apiClient.invoke("dev-adoption", method: "POST", body: nil)
    }

    private func adoption(_ action: String, body: [String: JSONValue]) async throws -> JSONValue {
        do {
            return try await apiClient.invoke("adoption/\(action)", method: "POST", body: .object(body))
        } catch ClaudeError.http(409, let message) where message.contains("already_adopted") {
            throw AdoptionError.alreadyAdopted
        } catch ClaudeError.http(409, let message) where message.contains("no_candidate") {
            throw AdoptionError.noCandidate
        }
    }

    private static func persona(in json: JSONValue) throws -> PetPersona {
        guard let persona = json["persona"].flatMap(PetPersonaDTO.toDomain) else {
            throw ClaudeError.unexpectedResponse
        }
        return persona
    }
}
