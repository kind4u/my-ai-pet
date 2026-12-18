/// 페르소나와 성격·견종 목록은 서버(persona 함수)에만 저장하고, 앱은 화면 표시용으로 받아 둔 값만 들고 있어요.
public protocol PersonaRepository: Sendable {
    func load() async throws -> PersonaSnapshot
    func save(_ persona: PetPersona) async throws -> PetPersona
}
