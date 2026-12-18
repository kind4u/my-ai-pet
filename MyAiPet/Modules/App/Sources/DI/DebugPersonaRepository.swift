#if DEBUG
import Domain

/// 디버그 빌드에서는 저장된 페르소나가 있어도 온보딩부터 보여 주도록 load 결과의 persona 만 nil 로 바꾸는 decorator. 성격·견종 목록은 서버 값을 그대로 써요.
struct DebugPersonaRepository: PersonaRepository {
    let base: PersonaRepository

    func load() async throws -> PersonaSnapshot {
        var snapshot = try await base.load()
        snapshot.persona = nil
        return snapshot
    }

    func save(_ persona: PetPersona) async throws -> PetPersona {
        try await base.save(persona)
    }
}
#endif
