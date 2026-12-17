import Core
import Foundation
import Synchronization

/// 네트워크 없이 메모리의 값으로 응답하는 adapter. `previewValue` 의 기본값이자 테스트 스텁의 기반이다.
public final class InMemoryPersonaRepository: PersonaRepository {
    private let stored: Mutex<PetPersona?>

    public init(persona: PetPersona? = .default) {
        stored = Mutex(persona)
    }

    public func load() async throws -> PetPersona? {
        stored.withLock { $0 }
    }

    public func save(_ persona: PetPersona) async throws -> PetPersona {
        stored.withLock { $0 = persona }
        return persona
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
