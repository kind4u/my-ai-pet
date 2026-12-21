import Foundation
import IssueReporting

/// `testValue` 로 등록되는 adapter. 스텁하지 않은 멤버가 불리면 테스트를 실패시킨다.
public struct UnimplementedPersonaRepository: PersonaRepository {
    public init() {}

    public func load() async throws -> PersonaSnapshot {
        throw unimplementedFailure("PersonaRepository.load")
    }

    public func save(_ persona: PetPersona) async throws -> PetPersona {
        throw unimplementedFailure("PersonaRepository.save")
    }

    public func drawCandidates(source: String) async throws -> [AdoptionCandidate] {
        throw unimplementedFailure("PersonaRepository.drawCandidates")
    }

    public func adopt(slot: Int, profile: PetPersona) async throws -> PetPersona {
        throw unimplementedFailure("PersonaRepository.adopt")
    }

    public func resetForTesting() async throws {
        throw unimplementedFailure("PersonaRepository.resetForTesting")
    }
}

public struct UnimplementedMoodRepository: MoodRepository {
    public init() {}

    public func visit() async throws -> PetMood {
        throw unimplementedFailure("MoodRepository.visit")
    }

    public func setForTesting(_ value: Int) async throws -> PetMood {
        throw unimplementedFailure("MoodRepository.setForTesting")
    }
}

public struct UnimplementedChatRepository: ChatRepository {
    public init() {}

    public func send(_ message: String, history: [ChatMessage], situation: ChatSituation) async throws -> ChatOutcome {
        throw unimplementedFailure("ChatRepository.send")
    }

    public func summarizeConversations() async throws -> Int {
        throw unimplementedFailure("ChatRepository.summarizeConversations")
    }
}

public struct UnimplementedChatActivityStore: ChatActivityStore {
    public init() {}

    public func lastChatAt() -> Date? {
        reportIssue("Unimplemented: ChatActivityStore.lastChatAt")
        return nil
    }

    public func setLastChatAt(_ date: Date) {
        reportIssue("Unimplemented: ChatActivityStore.setLastChatAt")
    }
}

public struct UnimplementedDevToolsRepository: DevToolsRepository {
    public init() {}

    public func guardTestCases() -> [GuardTestCase] {
        reportIssue("Unimplemented: DevToolsRepository.guardTestCases")
        return []
    }

    public func memoryTestSet() -> MemoryTestSet {
        reportIssue("Unimplemented: DevToolsRepository.memoryTestSet")
        return MemoryTestSet(summarize: [], poisoned: [])
    }

    public func runGuardTest(_ action: GuardTestAction, _ testCase: GuardTestCase, persona: PetPersona?) async throws -> GuardCheckResult {
        throw unimplementedFailure("DevToolsRepository.runGuardTest")
    }

    public func storedMemories() async throws -> StoredMemories {
        throw unimplementedFailure("DevToolsRepository.storedMemories")
    }

    public func clearMemories() async throws {
        throw unimplementedFailure("DevToolsRepository.clearMemories")
    }

    public func runSummarizeTest(_ testCase: MemoryTestSet.SummarizeCase) async -> MemoryCaseResult {
        reportIssue("Unimplemented: DevToolsRepository.runSummarizeTest")
        return MemoryCaseResult(id: testCase.id, category: testCase.category, title: "", output: [], verdict: .error("unimplemented"))
    }

    public func runPoisonedTest(_ testCase: MemoryTestSet.PoisonedCase, persona: PetPersona) async -> MemoryCaseResult {
        reportIssue("Unimplemented: DevToolsRepository.runPoisonedTest")
        return MemoryCaseResult(id: testCase.id, category: testCase.category, title: "", output: [], verdict: .error("unimplemented"))
    }
}

public struct UnimplementedStepRepository: StepRepository {
    public init() {}

    public func requestAccess() async -> StepAccess {
        reportIssue("Unimplemented: StepRepository.requestAccess")
        return .unavailable
    }

    public func syncRecentDays() async throws {
        throw unimplementedFailure("StepRepository.syncRecentDays")
    }

    public func dailySteps(in interval: DateInterval) async throws -> [DailySteps] {
        throw unimplementedFailure("StepRepository.dailySteps")
    }
}
