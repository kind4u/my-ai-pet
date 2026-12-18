import ComposableArchitecture
import Domain

@Reducer
public struct ProfileEditorFeature: Sendable {
    @ObservableState
    public struct State: Equatable {
        let catalog: PersonaCatalog
        var draft: PetPersona
        var isSaving = false
        var saveError: String?

        init(persona: PetPersona, catalog: PersonaCatalog) {
            draft = persona
            self.catalog = catalog
        }

        var defaultTemperament: Temperament { catalog.defaultTemperament(for: draft.stage) }

        var trimmedName: String {
            draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    public enum Action: BindableAction {
        case binding(BindingAction<State>)
        case temperamentSelected(String?)
        case cancelTapped
        case doneTapped
        case saveResponse(Result<PetPersona, any Error>)
        case delegate(Delegate)

        public enum Delegate {
            case saved(PetPersona)
        }
    }

    @Dependency(\.personaRepository) var personaRepository
    @Dependency(\.dismiss) var dismiss

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding:
                return .none

            case .temperamentSelected(let code):
                state.draft.temperamentCode = code
                return .none

            case .cancelTapped:
                return .run { _ in await dismiss() }

            case .doneTapped:
                state.draft.name = state.trimmedName
                state.saveError = nil
                state.isSaving = true
                return .run { [draft = state.draft] send in
                    await send(.saveResponse(Result { try await personaRepository.save(draft) }))
                }

            case .saveResponse(.success(let saved)):
                state.isSaving = false
                return .run { send in
                    await send(.delegate(.saved(saved)))
                    await dismiss()
                }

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
