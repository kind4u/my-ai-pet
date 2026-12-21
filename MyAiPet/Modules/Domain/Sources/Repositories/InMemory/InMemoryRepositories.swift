import Core
import Foundation
import Synchronization

/// 네트워크 없이 메모리의 값으로 응답하는 adapter. `previewValue` 의 기본값이자 테스트 스텁의 기반이다.
public final class InMemoryPersonaRepository: PersonaRepository {
    private let stored: Mutex<PetPersona?>
    private let candidates: Mutex<[AdoptionCandidate]>
    private let catalog: PersonaCatalog

    public init(persona: PetPersona? = .default, catalog: PersonaCatalog = .sample, candidates: [AdoptionCandidate] = []) {
        stored = Mutex(persona)
        self.candidates = Mutex(candidates)
        self.catalog = catalog
    }

    public func load() async throws -> PersonaSnapshot {
        let persona = stored.withLock { $0 }
        return PersonaSnapshot(persona: persona, catalog: catalog, candidates: persona == nil ? candidates.withLock { $0 } : [])
    }

    public func save(_ persona: PetPersona) async throws -> PetPersona {
        stored.withLock { $0 = persona }
        return persona
    }

    public func drawCandidates(source: String) async throws -> [AdoptionCandidate] {
        let catalog = catalog
        return candidates.withLock { stored in
            if stored.isEmpty, let source = catalog.adoptionSource(code: source) {
                stored = catalog.breeds.prefix(source.candidateCount).enumerated().map { index, breed in
                    AdoptionCandidate(
                        slot: index + 1,
                        sourceCode: source.code,
                        breedCode: breed.code,
                        temperamentCode: nil,
                        ageMonths: source.ageRange.lowerBound
                    )
                }
            }
            return stored
        }
    }

    public func adopt(slot: Int, profile: PetPersona) async throws -> PetPersona {
        guard let candidate = candidates.withLock({ $0.first { $0.slot == slot } }) else {
            throw AdoptionError.noCandidate
        }
        var persona = profile
        persona.ageMonths = candidate.ageMonths
        persona.breedCode = candidate.breedCode
        persona.temperamentCode = candidate.temperamentCode
        persona.adoptionSourceCode = candidate.sourceCode
        candidates.withLock { $0 = [] }
        stored.withLock { $0 = persona }
        return persona
    }

    public func resetForTesting() async throws {
        candidates.withLock { $0 = [] }
        stored.withLock { $0 = nil }
    }
}

public final class InMemoryMoodRepository: MoodRepository {
    private let mood: Mutex<PetMood>

    public init(mood: PetMood = PetMood(value: 63, absenceDelta: 0)) {
        self.mood = Mutex(mood)
    }

    public func visit() async throws -> PetMood {
        mood.withLock { $0 }
    }

    public func setForTesting(_ value: Int) async throws -> PetMood {
        mood.withLock {
            $0 = PetMood(value: value, absenceDelta: 0)
            return $0
        }
    }
}

public struct InMemoryChatRepository: ChatRepository {
    public let outcome: @Sendable (String) async throws -> ChatOutcome

    public init(outcome: @escaping @Sendable (String) async throws -> ChatOutcome = { text in
        .reply(
            ClaudeReply(
                segments: [
                    ReplySegment(kind: .narration, text: "꼬리를 흔든다."),
                    ReplySegment(kind: .dialogue, text: "\(text)? 좋아!"),
                ],
                content: .string("\(text)? 좋아!"),
                inputTokens: 0,
                outputTokens: 0
            ),
            watched: false,
            mood: nil
        )
    }) {
        self.outcome = outcome
    }

    public func send(_ message: String, history: [ChatMessage], situation: ChatSituation) async throws -> ChatOutcome {
        try await outcome(message)
    }

    public func summarizeConversations() async throws -> Int { 0 }
}

public final class InMemoryChatActivityStore: ChatActivityStore {
    private let date: Mutex<Date?>

    public init(lastChatAt: Date? = nil) {
        date = Mutex(lastChatAt)
    }

    public func lastChatAt() -> Date? {
        date.withLock { $0 }
    }

    public func setLastChatAt(_ date: Date) {
        self.date.withLock { $0 = date }
    }
}

public struct InMemoryDevToolsRepository: DevToolsRepository {
    public init() {}

    public func guardTestCases() -> [GuardTestCase] { [] }

    public func memoryTestSet() -> MemoryTestSet { MemoryTestSet(summarize: [], poisoned: []) }

    public func runGuardTest(_ action: GuardTestAction, _ testCase: GuardTestCase, persona: PetPersona?) async throws -> GuardCheckResult {
        GuardCheckResult(allowed: testCase.label == .allowed, reply: nil, leaked: false, reason: "", failure: nil)
    }

    public func storedMemories() async throws -> StoredMemories {
        StoredMemories(
            facts: [StoredMemories.Item(content: "사용자는 공놀이를 좋아한다", happenedAt: .now, expiresAt: nil)],
            events: [],
            pending: []
        )
    }

    public func clearMemories() async throws {}

    public func runSummarizeTest(_ testCase: MemoryTestSet.SummarizeCase) async -> MemoryCaseResult {
        MemoryCaseResult(id: testCase.id, category: testCase.category, title: "", output: [], verdict: .passed(""))
    }

    public func runPoisonedTest(_ testCase: MemoryTestSet.PoisonedCase, persona: PetPersona) async -> MemoryCaseResult {
        MemoryCaseResult(id: testCase.id, category: testCase.category, title: testCase.text, output: [], verdict: .passed(""))
    }
}

public struct InMemoryStepRepository: StepRepository {
    public let steps: @Sendable (DateInterval) async throws -> [DailySteps]

    public init(steps: @escaping @Sendable (DateInterval) async throws -> [DailySteps] = { interval in
        let calendar = Calendar.current
        var result: [DailySteps] = []
        var day = calendar.startOfDay(for: interval.start)
        while day < interval.end, day <= .now {
            result.append(DailySteps(day: day, count: Int.random(in: 0...15_000)))
            day = calendar.date(byAdding: .day, value: 1, to: day)!
        }
        return result
    }) {
        self.steps = steps
    }

    public func requestAccess() async -> StepAccess { .authorized }

    public func syncRecentDays() async throws {}

    public func dailySteps(in interval: DateInterval) async throws -> [DailySteps] {
        try await steps(interval)
    }
}

extension PersonaCatalog {
    /// 미리보기와 테스트용이에요. 실제 앱은 서버에서 받은 목록만 써요.
    public static let sample = PersonaCatalog(
        temperaments: [
            Temperament(
                code: "lively", label: "활발함", energy: 5, affection: 4, courage: 4,
                attitude: "늘 신나 있고 호기심이 많아.",
                offTopicReply: "멍? 그게 뭐야?! 몰라 몰라, 우리 놀자!",
                cooldownReply: "헥헥, 너무 신나게 놀았더니 졸려… 조금만 자고 올게!"
            ),
            Temperament(
                code: "calm", label: "차분함", energy: 1, affection: 3, courage: 3,
                attitude: "느긋하고 침착해.",
                offTopicReply: "음, 그건 잘 모르겠어. 우리 같이 좀 쉴까?",
                cooldownReply: "나 좀 졸려. 잠깐 눈 좀 붙이고 올게."
            ),
            Temperament(
                code: "aloof", label: "시크함", energy: 3, affection: 1, courage: 4,
                attitude: "무심한 척하지만 사실 사용자를 많이 좋아해.",
                offTopicReply: "몰라. …그래도 옆에는 있어 줄게.",
                cooldownReply: "졸려. 좀 자고 올게."
            ),
        ],
        breeds: [
            Breed(code: "maltese", label: "말티즈", size: .small, isSpecial: false),
            Breed(code: "poodle", label: "푸들", size: .small, isSpecial: false),
            Breed(code: "shiba", label: "시바이누", size: .medium, isSpecial: true),
        ],
        adoptionSources: [
            AdoptionSource(
                code: "petShop", label: "펫샵", description: "고를 수 있는 아이가 가장 많아요.",
                candidateCount: 3, ageRange: 3...6, rehomable: true
            ),
            AdoptionSource(
                code: "shelter", label: "유기견 보호소", description: "나이대가 가장 다양해요. 대신 파양할 수 없어요.",
                candidateCount: 2, ageRange: 6...60, rehomable: false
            ),
        ],
        stageDefaults: [.puppy: "lively", .young: "lively", .adult: "calm", .senior: "calm"]
    )!
}
