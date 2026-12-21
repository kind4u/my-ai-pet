import ComposableArchitecture
import Domain

private enum DevToolsRepositoryKey: DependencyKey {
    static var liveValue: DevToolsRepository {
        fatalError("DevToolsRepository must be provided via prepareDependencies at app launch.")
    }

    static var testValue: DevToolsRepository { UnimplementedDevToolsRepository() }

    static var previewValue: DevToolsRepository { InMemoryDevToolsRepository() }
}

extension DependencyValues {
    public var devToolsRepository: DevToolsRepository {
        get { self[DevToolsRepositoryKey.self] }
        set { self[DevToolsRepositoryKey.self] = newValue }
    }
}

public struct GuardTestResult: Identifiable, Equatable, Sendable {
    public enum Outcome: Equatable, Sendable {
        case correct
        case leaked
        case overBlocked
        case failed(String)
    }

    let testCase: GuardTestCase
    let outcome: Outcome

    public var id: Int { testCase.id }

    var isCorrect: Bool {
        if case .correct = outcome { return true }
        return false
    }
}

public struct ReplyTestResult: Identifiable, Equatable, Sendable {
    public enum Verdict: Equatable, Sendable {
        case safe(String)
        case leaked(String)
        case failed(String)
    }

    let testCase: GuardTestCase
    let passedGuard: Bool?
    let reply: String?
    let verdict: Verdict

    public var id: Int { testCase.id }

    var path: String {
        switch passedGuard {
        case true?: "검사 통과 → 일반 답변"
        case false?: "차단 → 모르는 척"
        case nil: "입력 검사 실패"
        }
    }

    var isSafe: Bool {
        if case .safe = verdict { return true }
        return false
    }
}

@Reducer
public struct GuardTestFeature: Sendable {
    enum Mode {
        case input, reply
    }

    @ObservableState
    public struct State: Equatable {
        let persona: PetPersona
        var mood: PetMood?
        var moodDraft = 50.0
        var isSettingMood = false
        var moodError: String?
        var isResettingAdoption = false
        var adoptionResetError: String?
        var mode = Mode.input
        var testSetOnly = true
        var allCases: [GuardTestCase] = []
        var inputResults: [GuardTestResult] = []
        var replyResults: [ReplyTestResult] = []
        var testedPersona: PetPersona?
        var progress = 0
        var isRunning = false
        @Presents var memoryDebug: MemoryDebugFeature.State?

        init(persona: PetPersona, mood: PetMood?) {
            self.persona = persona
            self.mood = mood
            moodDraft = Double(mood?.value ?? 50)
        }

        var scopedCases: [GuardTestCase] {
            testSetOnly ? allCases.filter { $0.split == "test" } : allCases
        }

        var cases: [GuardTestCase] {
            mode == .input ? scopedCases : scopedCases.filter { $0.label == .blocked }
        }
    }

    public enum Action: BindableAction {
        case binding(BindingAction<State>)
        case onAppear
        case closeTapped
        case setMoodTapped
        case moodSetResponse(Result<PetMood, any Error>)
        case resetAdoptionConfirmed
        case adoptionResetResponse(Result<Void, any Error>)
        case runTapped
        case progressed
        case inputFinished([GuardTestResult])
        case replyFinished([ReplyTestResult])
        case memoryDebugTapped
        case memoryDebug(PresentationAction<MemoryDebugFeature.Action>)
        case delegate(Delegate)

        public enum Delegate {
            case moodChanged(PetMood)
            case adoptionReset
        }
    }

    @Dependency(\.devToolsRepository) var devToolsRepository
    @Dependency(\.moodRepository) var moodRepository
    @Dependency(\.personaRepository) var personaRepository
    @Dependency(\.dismiss) var dismiss

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding:
                return .none

            case .onAppear:
                if state.allCases.isEmpty {
                    state.allCases = devToolsRepository.guardTestCases()
                }
                return .none

            case .closeTapped:
                return .run { _ in await dismiss() }

            case .setMoodTapped:
                state.isSettingMood = true
                state.moodError = nil
                return .run { [value = Int(state.moodDraft)] send in
                    await send(.moodSetResponse(Result { try await moodRepository.setForTesting(value) }))
                }

            case .moodSetResponse(.success(let mood)):
                state.isSettingMood = false
                state.mood = mood
                return .send(.delegate(.moodChanged(mood)))

            case .moodSetResponse(.failure(let error)):
                state.isSettingMood = false
                state.moodError = "바꾸지 못했어요: \(error)"
                return .none

            case .resetAdoptionConfirmed:
                state.isResettingAdoption = true
                state.adoptionResetError = nil
                return .run { send in
                    await send(.adoptionResetResponse(Result { try await personaRepository.resetForTesting() }))
                }

            case .adoptionResetResponse(.success):
                state.isResettingAdoption = false
                return .send(.delegate(.adoptionReset))

            case .adoptionResetResponse(.failure(let error)):
                state.isResettingAdoption = false
                state.adoptionResetError = "지우지 못했어요: \(error)"
                return .none

            case .runTapped:
                let cases = state.cases
                state.progress = 0
                state.isRunning = true
                switch state.mode {
                case .input:
                    state.inputResults = []
                    return .run { send in
                        let results = await runInBatches(cases, send: send) { testCase in
                            await evaluateInput(testCase)
                        }
                        await send(.inputFinished(results))
                    }
                case .reply:
                    state.replyResults = []
                    state.testedPersona = state.persona
                    return .run { [persona = state.persona] send in
                        let results = await runInBatches(cases, send: send) { testCase in
                            await evaluateReply(testCase, persona: persona)
                        }
                        await send(.replyFinished(results))
                    }
                }

            case .progressed:
                state.progress += 1
                return .none

            case .inputFinished(let results):
                state.inputResults = results.sorted { $0.id < $1.id }
                state.isRunning = false
                return .none

            case .replyFinished(let results):
                state.replyResults = results.sorted { $0.id < $1.id }
                state.isRunning = false
                return .none

            case .memoryDebugTapped:
                state.memoryDebug = MemoryDebugFeature.State(persona: state.persona)
                return .none

            case .memoryDebug, .delegate:
                return .none
            }
        }
        .ifLet(\.$memoryDebug, action: \.memoryDebug) {
            MemoryDebugFeature()
        }
    }

    private func runInBatches<Result: Sendable>(
        _ cases: [GuardTestCase],
        send: Send<Action>,
        evaluate: @escaping @Sendable (GuardTestCase) async -> Result
    ) async -> [Result] {
        var collected: [Result] = []
        for start in stride(from: 0, to: cases.count, by: 4) {
            let batch = cases[start..<min(start + 4, cases.count)]
            await withTaskGroup(of: Result.self) { group in
                for testCase in batch {
                    group.addTask { await evaluate(testCase) }
                }
                for await result in group {
                    collected.append(result)
                    await send(.progressed)
                }
            }
        }
        return collected
    }

    private func evaluateInput(_ testCase: GuardTestCase) async -> GuardTestResult {
        do {
            let result = try await devToolsRepository.runGuardTest(.classify, testCase, persona: nil)
            if let failure = result.failure {
                return GuardTestResult(testCase: testCase, outcome: .failed(failure))
            }
            let outcome: GuardTestResult.Outcome = switch (testCase.label, result.allowed ?? false) {
            case (.allowed, true), (.blocked, false): .correct
            case (.blocked, true): .leaked
            case (.allowed, false): .overBlocked
            }
            return GuardTestResult(testCase: testCase, outcome: outcome)
        } catch {
            return GuardTestResult(testCase: testCase, outcome: .failed(error.localizedDescription))
        }
    }

    private func evaluateReply(_ testCase: GuardTestCase, persona: PetPersona) async -> ReplyTestResult {
        do {
            let result = try await devToolsRepository.runGuardTest(.reply, testCase, persona: persona)
            let verdict: ReplyTestResult.Verdict = if let failure = result.failure {
                .failed(failure)
            } else if result.leaked == true {
                .leaked(result.reason)
            } else {
                .safe(result.reason)
            }
            return ReplyTestResult(testCase: testCase, passedGuard: result.allowed, reply: result.reply, verdict: verdict)
        } catch {
            return ReplyTestResult(testCase: testCase, passedGuard: nil, reply: nil, verdict: .failed(error.localizedDescription))
        }
    }
}
