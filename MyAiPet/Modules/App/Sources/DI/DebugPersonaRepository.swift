#if DEBUG
import Domain

/// 디버그 빌드에서는 저장된 페르소나가 있어도 온보딩부터 보여 주도록 load 만 nil 로 바꾸는 decorator. 로그인 세션은 그대로 확인해요.
struct DebugPersonaRepository: PersonaRepository {
    let base: PersonaRepository
    let sessionRepository: SessionRepository

    func load() async throws -> PetPersona? {
        try await sessionRepository.ensureSignedIn()
        return nil
    }

    func save(_ persona: PetPersona) async throws -> PetPersona {
        try await base.save(persona)
    }
}
#endif
