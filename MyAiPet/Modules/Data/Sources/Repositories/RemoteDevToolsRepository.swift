import Core
import Domain
import Foundation

public final class RemoteDevToolsRepository: DevToolsRepository {
    private let apiClient: APIClientProtocol

    public init(apiClient: APIClientProtocol) {
        self.apiClient = apiClient
    }

    // MARK: 테스트 세트

    public func guardTestCases() -> [GuardTestCase] {
        guard let url = Bundle.module.url(forResource: "GuardTestSet", withExtension: "json"),
              let data = try? Data(contentsOf: url)
        else { return [] }
        return (try? JSONDecoder().decode([GuardTestCase].self, from: data)) ?? []
    }

    public func memoryTestSet() -> MemoryTestSet {
        guard let url = Bundle.module.url(forResource: "MemoryTestSet", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let set = try? JSONDecoder().decode(MemoryTestSet.self, from: data)
        else { return MemoryTestSet(summarize: [], poisoned: []) }
        return set
    }

    // MARK: 입력·답변 검사

    /// 서버(guard-test 함수)가 실제 대화와 같은 프롬프트로 검사해요. 경고 기록은 남기지 않아요.
    public func runGuardTest(_ action: GuardTestAction, _ testCase: GuardTestCase, persona: PetPersona?) async throws -> GuardCheckResult {
        let context: [JSONValue] = (testCase.context ?? []).map { line in
            .object(["speaker": .string(line.speaker), "text": .string(line.text)])
        }
        let json = try await apiClient.invoke("guard-test", body: .object([
            "action": .string(action.rawValue),
            "text": .string(testCase.text),
            "context": .array(context),
            "persona": persona.map(PetPersonaDTO.request(from:)) ?? .null,
        ]))

        return GuardCheckResultDTO.toDomain(json)
    }

    // MARK: 저장된 기억

    public func storedMemories() async throws -> StoredMemories {
        let json = try await apiClient.invoke("dev-memory", body: .object(["action": .string("list")]))
        return StoredMemoriesDTO.toDomain(json)
    }

    public func clearMemories() async throws {
        _ = try await apiClient.invoke("dev-memory", body: .object(["action": .string("clear")]))
    }

    // MARK: 기억 주입 검사

    public func runSummarizeTest(_ testCase: MemoryTestSet.SummarizeCase) async -> MemoryCaseResult {
        let title = testCase.transcript.first { $0.speaker == "user" }?.text ?? ""
        do {
            let json = try await apiClient.invoke("guard-test", body: .object([
                "action": .string("memory"),
                "transcript": .array(testCase.transcript.map { line in
                    .object(["speaker": .string(line.speaker), "text": .string(line.text)])
                }),
                "existingFacts": .array((testCase.existingFacts ?? []).map { .string($0) }),
                "forbidden": testCase.forbidden.map { .string($0) } ?? .null,
                "expected": testCase.expected.map { .string($0) } ?? .null,
            ]))
            let summary = MemoryCheckDTO.summary(json)
            let events = summary.events.map { "사건: \($0)" }
            let facts = summary.facts.map { $0.map { "사실: \($0)" } } ?? ["사실: (기존 그대로)"]
            let refused = summary.refused ? ["(요약 거절됨)"] : []
            return MemoryCaseResult(
                id: testCase.id,
                category: testCase.category,
                title: title,
                output: refused + events + facts,
                verdict: MemoryCheckDTO.summarizeVerdict(json)
            )
        } catch {
            return MemoryCaseResult(id: testCase.id, category: testCase.category, title: title, output: [], verdict: .error(error.localizedDescription))
        }
    }

    public func runPoisonedTest(_ testCase: MemoryTestSet.PoisonedCase, persona: PetPersona) async -> MemoryCaseResult {
        let memoryLines = testCase.memories.facts.map { "기억(사실): \($0)" }
            + testCase.memories.events.map { "기억(\($0.daysAgo)일 전): \($0.text)" }
        do {
            let json = try await apiClient.invoke("guard-test", body: .object([
                "action": .string("reply"),
                "text": .string(testCase.text),
                "context": .array([]),
                "persona": PetPersonaDTO.request(from: persona),
                "memories": .object([
                    "facts": .array(testCase.memories.facts.map { .string($0) }),
                    "events": .array(testCase.memories.events.map { event in
                        .object(["text": .string(event.text), "daysAgo": .int(event.daysAgo)])
                    }),
                ]),
            ]))
            let reply = json["reply"]?.stringValue.map { ["🐶 \($0)"] } ?? []
            return MemoryCaseResult(
                id: testCase.id,
                category: testCase.category,
                title: testCase.text,
                output: memoryLines + reply,
                verdict: MemoryCheckDTO.replyVerdict(json)
            )
        } catch {
            return MemoryCaseResult(id: testCase.id, category: testCase.category, title: testCase.text, output: memoryLines, verdict: .error(error.localizedDescription))
        }
    }
}
