/// 개발용 검사 도구. guard-test(입력·답변·기억 주입 검사)와 dev-memory(기억 조회·삭제)를 불러요. 허용된 개발자 계정만 쓸 수 있어요.
public protocol DevToolsRepository: Sendable {
    func guardTestCases() -> [GuardTestCase]
    func memoryTestSet() -> MemoryTestSet
    func runGuardTest(_ action: GuardTestAction, _ testCase: GuardTestCase, persona: PetPersona?) async throws -> GuardCheckResult
    func storedMemories() async throws -> StoredMemories
    func clearMemories() async throws
    func runSummarizeTest(_ testCase: MemoryTestSet.SummarizeCase) async -> MemoryCaseResult
    func runPoisonedTest(_ testCase: MemoryTestSet.PoisonedCase, persona: PetPersona) async -> MemoryCaseResult
}
