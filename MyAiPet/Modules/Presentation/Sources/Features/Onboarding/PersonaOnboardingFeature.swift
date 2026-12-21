import ComposableArchitecture
import Domain

@Reducer
public struct PersonaOnboardingFeature: Sendable {
    @ObservableState
    public struct State: Equatable {
        let catalog: PersonaCatalog
        var step: Step
        var sourceCode: String?
        var candidates: [AdoptionCandidate]
        var selectedSlot: Int?
        var draft = PetPersona(name: "", ageMonths: 0)
        var isLoading = false
        var errorText: String?

        /// 이미 뽑아 둔 후보가 있으면 장소 선택을 건너뛰어요. 장소는 한 번 고르면 바꿀 수 없어요.
        public init(catalog: PersonaCatalog, candidates: [AdoptionCandidate] = []) {
            self.catalog = catalog
            self.candidates = candidates
            step = candidates.isEmpty ? .source : .candidate
        }

        var trimmedName: String {
            draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        var selectedCandidate: AdoptionCandidate? {
            candidates.first { $0.slot == selectedSlot }
        }

        /// 서버가 돌려준 세트의 장소예요. 고른 장소와 다를 수 있어요.
        var candidateSource: AdoptionSource? {
            catalog.adoptionSource(code: candidates.first?.sourceCode)
        }

        var canGoBack: Bool {
            step.rawValue > Step.candidate.rawValue
        }

        var canAdvance: Bool {
            switch step {
            case .source: sourceCode != nil
            case .candidate: selectedSlot != nil
            case .name: !trimmedName.isEmpty
            default: true
            }
        }

        var nextTitle: String {
            switch step {
            case .source: "이곳에서 만나기"
            case .confirm: "입양하기"
            case .favorites where draft.favorites.isEmpty,
                 .fears where draft.fears.isEmpty: "건너뛰기"
            default: "다음"
            }
        }
    }

    enum Step: Int, CaseIterable {
        case source, candidate, name, favorites, fears, address, confirm

        var title: String {
            switch self {
            case .source: "어디서 강아지를 만날까요?"
            case .candidate: "함께할 아이를 골라 주세요"
            case .name: "이름을 지어 주세요"
            case .favorites: "좋아하는 게 있어요?"
            case .fears: "무서워하는 게 있어요?"
            case .address: "나를 뭐라고 부르면 좋을까요?"
            case .confirm: "이 아이를 입양할게요"
            }
        }
    }

    public enum Action: BindableAction {
        case binding(BindingAction<State>)
        case backTapped
        case sourceSelected(String)
        case candidateSelected(Int)
        case addressSelected(Address?)
        case advanceTapped
        case candidatesResponse(Result<[AdoptionCandidate], any Error>)
        case adoptResponse(Result<PetPersona, any Error>)
        case existingPersonaLoaded(PetPersona?)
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
                guard state.canGoBack else { return .none }
                state.move(by: -1)
                return .none

            case .sourceSelected(let code):
                state.sourceCode = code
                return .none

            case .candidateSelected(let slot):
                state.selectedSlot = slot
                return .none

            case .addressSelected(let address):
                state.draft.address = address
                return .none

            case .advanceTapped:
                guard state.canAdvance, !state.isLoading else { return .none }
                switch state.step {
                case .source:
                    guard let source = state.sourceCode else { return .none }
                    state.errorText = nil
                    state.isLoading = true
                    return .run { send in
                        await send(.candidatesResponse(Result { try await personaRepository.drawCandidates(source: source) }))
                    }

                case .confirm:
                    guard let slot = state.selectedSlot else { return .none }
                    state.draft.name = state.trimmedName
                    state.errorText = nil
                    state.isLoading = true
                    return .run { [draft = state.draft] send in
                        await send(.adoptResponse(Result { try await personaRepository.adopt(slot: slot, profile: draft) }))
                    }

                default:
                    state.move(by: 1)
                    return .none
                }

            case .candidatesResponse(.success(let candidates)):
                state.isLoading = false
                state.candidates = candidates
                state.step = .candidate
                return .none

            case .candidatesResponse(.failure(let error as AdoptionError)),
                 .adoptResponse(.failure(let error as AdoptionError)):
                // 응답을 못 받고 다시 시도했거나 이미 입양을 마친 경우라, 저장된 펫이 있으면 그 펫으로 넘어가요.
                state.errorText = error == .alreadyAdopted ? "이미 함께하는 강아지가 있어요." : "고른 아이를 찾지 못했어요. 앱을 다시 열어 주세요."
                return .run { send in
                    await send(.existingPersonaLoaded(try? await personaRepository.load().persona))
                }

            case .existingPersonaLoaded(let persona):
                state.isLoading = false
                guard let persona else { return .none }
                state.errorText = nil
                return .send(.delegate(.finished(persona, state.catalog)))

            case .candidatesResponse(.failure):
                state.isLoading = false
                state.errorText = "강아지들을 불러오지 못했어요. 잠시 후 다시 시도해 주세요."
                return .none

            case .adoptResponse(.success(let persona)):
                state.isLoading = false
                return .send(.delegate(.finished(persona, state.catalog)))

            case .adoptResponse(.failure):
                state.isLoading = false
                state.errorText = "입양하지 못했어요. 잠시 후 다시 시도해 주세요."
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
