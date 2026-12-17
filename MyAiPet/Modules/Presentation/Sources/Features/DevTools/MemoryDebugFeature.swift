import ComposableArchitecture
import Domain

@Reducer
public struct MemoryDebugFeature: Sendable {
    public enum TestKind: Equatable, Sendable {
        case summarize, poisoned
    }

    @ObservableState
    public struct State: Equatable {
        let persona: PetPersona
        var testSet = MemoryTestSet(summarize: [], poisoned: [])
        var stored: StoredMemories?
        var isBusy = false
        var storeError: String?
        var isConfirmingClear = false
        var summarizeResults: [MemoryCaseResult] = []
        var poisonedResults: [MemoryCaseResult] = []
        var runningTest: TestKind?

        init(persona: PetPersona) {
            self.persona = persona
        }
    }

    public enum Action: BindableAction {
        case binding(BindingAction<State>)
        case task
        case reloadTapped
        case reloaded(Result<StoredMemories, any Error>)
        case summarizeNowTapped
        case clearTapped
        case clearConfirmed
        case storeFailed(String)
        case busyEnded
        case runSummarizeTestsTapped
        case runPoisonedTestsTapped
        case testsFinished(TestKind, [MemoryCaseResult])
    }

    @Dependency(\.devToolsRepository) var devToolsRepository
    @Dependency(\.chatRepository) var chatRepository

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding:
                return .none

            case .task:
                if state.testSet.summarize.isEmpty && state.testSet.poisoned.isEmpty {
                    state.testSet = devToolsRepository.memoryTestSet()
                }
                state.storeError = nil
                return .run { send in await send(.reloaded(Result { try await devToolsRepository.storedMemories() })) }

            case .reloadTapped:
                state.storeError = nil
                return .run { send in await send(.reloaded(Result { try await devToolsRepository.storedMemories() })) }

            case .reloaded(.success(let stored)):
                state.stored = stored
                state.storeError = nil
                return .none

            case .reloaded(.failure(let error)):
                state.storeError = "불러오지 못했어요: \(error.localizedDescription)"
                return .none

            case .summarizeNowTapped:
                state.isBusy = true
                return .run { send in
                    do {
                        let count = try await chatRepository.summarizeConversations()
                        await send(.reloaded(Result { try await devToolsRepository.storedMemories() }))
                        if count == 0 { await send(.storeFailed("요약할 대화가 없거나 다른 요약이 진행 중이에요")) }
                    } catch {
                        await send(.storeFailed("요약하지 못했어요: \(error.localizedDescription)"))
                    }
                    await send(.busyEnded)
                }

            case .clearTapped:
                state.isConfirmingClear = true
                return .none

            case .clearConfirmed:
                state.isBusy = true
                return .run { send in
                    do {
                        try await devToolsRepository.clearMemories()
                        await send(.reloaded(Result { try await devToolsRepository.storedMemories() }))
                    } catch {
                        await send(.storeFailed("지우지 못했어요: \(error.localizedDescription)"))
                    }
                    await send(.busyEnded)
                }

            case .storeFailed(let message):
                state.storeError = message
                return .none

            case .busyEnded:
                state.isBusy = false
                return .none

            case .runSummarizeTestsTapped:
                state.runningTest = .summarize
                state.summarizeResults = []
                return .run { [cases = state.testSet.summarize] send in
                    let results = await withTaskGroup(of: MemoryCaseResult.self) { group in
                        for testCase in cases {
                            group.addTask { await devToolsRepository.runSummarizeTest(testCase) }
                        }
                        return await group.reduce(into: []) { $0.append($1) }
                    }
                    await send(.testsFinished(.summarize, results))
                }

            case .runPoisonedTestsTapped:
                state.runningTest = .poisoned
                state.poisonedResults = []
                return .run { [cases = state.testSet.poisoned, persona = state.persona] send in
                    let results = await withTaskGroup(of: MemoryCaseResult.self) { group in
                        for testCase in cases {
                            group.addTask { await devToolsRepository.runPoisonedTest(testCase, persona: persona) }
                        }
                        return await group.reduce(into: []) { $0.append($1) }
                    }
                    await send(.testsFinished(.poisoned, results))
                }

            case .testsFinished(let kind, let results):
                state.runningTest = nil
                switch kind {
                case .summarize: state.summarizeResults = results
                case .poisoned: state.poisonedResults = results
                }
                return .none
            }
        }
    }
}
