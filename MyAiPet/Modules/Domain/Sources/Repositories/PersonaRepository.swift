/// 페르소나와 목록은 서버(persona·adoption 함수)에만 저장하고, 앱은 화면 표시용으로 받아 둔 값만 들고 있어요.
public protocol PersonaRepository: Sendable {
    func load() async throws -> PersonaSnapshot
    /// 이름·호칭·좋아하는 것·무서워하는 것만 저장돼요. 견종·성격·나이는 입양으로만 정해져요.
    func save(_ persona: PetPersona) async throws -> PetPersona
    /// 이미 뽑아 둔 세트가 있으면 장소와 상관없이 그 세트가 와요.
    func drawCandidates(source: String) async throws -> [AdoptionCandidate]
    /// `profile`에서는 이름·호칭·좋아하는 것·무서워하는 것만 써요.
    func adopt(slot: Int, profile: PetPersona) async throws -> PetPersona
    /// 개발자 계정만 돼요. 펫·입양 후보·기억·대화를 지워서 입양부터 다시 시험할 수 있어요.
    func resetForTesting() async throws
}

public enum AdoptionError: Error, Equatable {
    /// 이미 입양한 펫이 있어요.
    case alreadyAdopted
    /// 고른 후보가 없어요. 이미 입양했거나 세트가 사라졌어요.
    case noCandidate
}
