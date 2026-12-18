import ComposableArchitecture
import Domain

@Reducer
public struct PersonaOnboardingFeature: Sendable {
    @ObservableState
    public struct State: Equatable {
        let catalog: PersonaCatalog
        var draft = PetPersona(name: "", ageMonths: PetPersona.default.ageMonths)
        var step = Step.name
        var isSaving = false
        var saveError: String?

        public init(catalog: PersonaCatalog) {
            self.catalog = catalog
        }

        var defaultTemperament: Temperament { catalog.defaultTemperament(for: draft.stage) }

        var trimmedName: String {
            draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        var canAdvance: Bool {
            step != .name || !trimmedName.isEmpty
        }

        var nextTitle: String {
            switch step {
            case .confirm: "시작하기"
            case .breed where draft.breedCode == nil,
                 .favorites where draft.favorites.isEmpty,
                 .fears where draft.fears.isEmpty: "건너뛰기"
            default: "다음"
            }
        }
    }

    enum Step: Int, CaseIterable {
        case name, breed, age, temperament, favorites, fears, address, confirm

        var title: String {
            switch self {
            case .name: "우리 강아지 이름이 뭐예요?"
            case .breed: "어떤 견종이에요?"
            case .age: "몇 살이에요?"
            case .temperament: "어떤 성격이에요?"
            case .favorites: "좋아하는 게 있어요?"
            case .fears: "무서워하는 게 있어요?"
            case .address: "나를 뭐라고 부르면 좋을까요?"
            case .confirm: "이렇게 소개할게요"
            }
        }
    }

    public enum Action: BindableAction {
        case binding(BindingAction<State>)
        case backTapped
        case breedSelected(Breed?)
        case temperamentSelected(String?)
        case addressSelected(Address?)
        case advanceTapped
        case saveResponse(Result<PetPersona, any Error>)
        case delegate(Delegate)

        public enum Delegate {
            case finished(PetPersona, PersonaCatalog)
        }
    }

    @Dependency(\.personaRepository) var personaRepository

    public init() {}

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding:
                return .none

            case .backTapped:
                state.move(by: -1)
                return .none

            case .breedSelected(let breed):
                state.draft.breedCode = breed?.code
                if let code = breed?.defaultTemperamentCode {
                    state.draft.temperamentCode = code
                }
                return .none

            case .temperamentSelected(let code):
                state.draft.temperamentCode = code
                return .none

            case .addressSelected(let address):
                state.draft.address = address
                return .none

            case .advanceTapped:
                guard state.canAdvance, !state.isSaving else { return .none }
                guard state.step == .confirm else {
                    state.move(by: 1)
                    return .none
                }
                state.draft.name = state.trimmedName
                state.saveError = nil
                state.isSaving = true
                return .run { [draft = state.draft] send in
                    await send(.saveResponse(Result { try await personaRepository.save(draft) }))
                }

            case .saveResponse(.success(let saved)):
                state.isSaving = false
                return .send(.delegate(.finished(saved, state.catalog)))

            case .saveResponse(.failure):
                state.isSaving = false
                state.saveError = "저장하지 못했어요. 잠시 후 다시 시도해 주세요."
                return .none

            case .delegate:
                return .none
            }
        }
    }
}

extension PersonaOnboardingFeature.State {
    fileprivate mutating func move(by offset: Int) {
        guard let next = PersonaOnboardingFeature.Step(rawValue: step.rawValue + offset) else { return }
        step = next
    }
}
