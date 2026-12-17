import ComposableArchitecture
import Domain

private enum PersonaRepositoryKey: DependencyKey {
    static var liveValue: PersonaRepository {
        fatalError("PersonaRepository must be provided via prepareDependencies at app launch.")
    }

    static var testValue: PersonaRepository { UnimplementedPersonaRepository() }

    static var previewValue: PersonaRepository { InMemoryPersonaRepository() }
}

extension DependencyValues {
    public var personaRepository: PersonaRepository {
        get { self[PersonaRepositoryKey.self] }
        set { self[PersonaRepositoryKey.self] = newValue }
    }
}

/// 서버에 이 사용자의 페르소나가 없으면 온보딩부터 보여 줘요.
@Reducer
public struct RootFeature: Sendable {
    @ObservableState
    @CasePathable
    @dynamicMemberLookup
    public enum State: Equatable {
        case loading
        case failed
        case onboarding(PersonaOnboardingFeature.State)
        case chat(ChatFeature.State)

        public init() {
            self = .loading
        }
    }

    public enum Action {
        case task
        case retryTapped
        case loaded(Result<PetPersona?, any Error>)
        case onboarding(PersonaOnboardingFeature.Action)
        case chat(ChatFeature.Action)
    }

    @Dependency(\.personaRepository) var personaRepository

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .task:
                return .run { send in
                    await send(.loaded(Result { try await personaRepository.load() }))
                }

            case .retryTapped:
                state = .loading
                return .none

            case .loaded(.success(let persona?)):
                state = .chat(ChatFeature.State(persona: persona))
                return .none

            case .loaded(.success(nil)):
                state = .onboarding(PersonaOnboardingFeature.State())
                return .none

            case .loaded(.failure):
                state = .failed
                return .none

            case .onboarding(.delegate(.finished(let persona))):
                state = .chat(ChatFeature.State(persona: persona))
                return .none

            case .chat(.delegate(.personaMissing)):
                state = .onboarding(PersonaOnboardingFeature.State())
                return .none

            case .onboarding, .chat:
                return .none
            }
        }
        .ifCaseLet(\.onboarding, action: \.onboarding) {
            PersonaOnboardingFeature()
        }
        .ifCaseLet(\.chat, action: \.chat) {
            ChatFeature()
        }
    }
}
