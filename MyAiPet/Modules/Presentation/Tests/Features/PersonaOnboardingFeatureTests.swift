import ComposableArchitecture
import Domain
import Testing
@testable import Presentation

@Suite("입양 온보딩")
@MainActor
struct PersonaOnboardingFeatureTests {
    @Test("뽑아 둔 후보가 있으면 장소 선택을 건너뛰고, 장소 단계로 돌아갈 수 없다")
    func pendingCandidates_skipSourceStep() {
        let candidates = [AdoptionCandidate(slot: 1, sourceCode: "shelter", breedCode: "shiba", temperamentCode: "lively", ageMonths: 24)]
        let state = PersonaOnboardingFeature.State(catalog: .sample, candidates: candidates)

        #expect(state.step == .candidate)
        #expect(state.candidateSource?.code == "shelter")
        #expect(!state.canGoBack)
    }

    @Test("장소를 고르면 후보를 뽑아 후보 단계로 넘어간다")
    func sourceSelected_drawsCandidates() async {
        let store = TestStore(initialState: PersonaOnboardingFeature.State(catalog: .sample)) {
            PersonaOnboardingFeature()
        } withDependencies: {
            $0.personaRepository = InMemoryPersonaRepository(persona: nil)
        }

        await store.send(.sourceSelected("petShop")) { $0.sourceCode = "petShop" }
        await store.send(.advanceTapped) { $0.isLoading = true }
        await store.receive(\.candidatesResponse.success) {
            $0.isLoading = false
            $0.step = .candidate
            $0.candidates = [
                AdoptionCandidate(slot: 1, sourceCode: "petShop", breedCode: "maltese", temperamentCode: "lively", ageMonths: 3),
                AdoptionCandidate(slot: 2, sourceCode: "petShop", breedCode: "poodle", temperamentCode: "lively", ageMonths: 3),
                AdoptionCandidate(slot: 3, sourceCode: "petShop", breedCode: "shiba", temperamentCode: "lively", ageMonths: 3),
            ]
        }
    }

    @Test("입양하면 고른 후보의 견종·성격·나이로 펫이 만들어진다")
    func adopt_finishesWithCandidate() async throws {
        let candidate = AdoptionCandidate(slot: 2, sourceCode: "kennel", breedCode: "shiba", temperamentCode: "aloof", ageMonths: 12)
        var state = PersonaOnboardingFeature.State(catalog: .sample, candidates: [candidate])
        state.selectedSlot = 2
        state.step = .confirm
        state.draft.name = " 보리 "
        let repository = InMemoryPersonaRepository(persona: nil, candidates: [candidate])
        let store = TestStore(initialState: state) {
            PersonaOnboardingFeature()
        } withDependencies: {
            $0.personaRepository = repository
        }

        var expected = PetPersona(name: "보리", ageMonths: 12)
        expected.breedCode = "shiba"
        expected.temperamentCode = "aloof"
        expected.adoptionSourceCode = "kennel"

        await store.send(.advanceTapped) {
            $0.draft.name = "보리"
            $0.isLoading = true
        }
        await store.receive(\.adoptResponse.success) { $0.isLoading = false }
        await store.receive(\.delegate)
        let snapshot = try await repository.load()
        #expect(snapshot.persona == expected)
        #expect(snapshot.candidates.isEmpty)
    }

    @Test("입양이 막혔고 서버에도 펫이 없으면 안내만 보여 준다")
    func adopt_alreadyAdopted_showsError() async {
        var state = PersonaOnboardingFeature.State(
            catalog: .sample,
            candidates: [AdoptionCandidate(slot: 1, sourceCode: "petShop", breedCode: "maltese", temperamentCode: "lively", ageMonths: 3)]
        )
        state.selectedSlot = 1
        state.step = .confirm
        state.draft.name = "보리"
        let store = TestStore(initialState: state) {
            PersonaOnboardingFeature()
        } withDependencies: {
            $0.personaRepository = AlreadyAdoptedRepository()
        }

        await store.send(.advanceTapped) { $0.isLoading = true }
        await store.receive(\.adoptResponse.failure) {
            $0.errorText = "이미 함께하는 강아지가 있어요."
        }
        await store.receive(\.existingPersonaLoaded) {
            $0.isLoading = false
        }
    }

    @Test("입양이 막혔는데 서버에 펫이 있으면 그 펫으로 넘어간다")
    func adopt_conflictWithSavedPersona_finishes() async {
        let saved = PetPersona(name: "초코", ageMonths: 24)
        var state = PersonaOnboardingFeature.State(
            catalog: .sample,
            candidates: [AdoptionCandidate(slot: 1, sourceCode: "petShop", breedCode: "maltese", temperamentCode: "lively", ageMonths: 3)]
        )
        state.selectedSlot = 1
        state.step = .confirm
        state.draft.name = "보리"
        let store = TestStore(initialState: state) {
            PersonaOnboardingFeature()
        } withDependencies: {
            $0.personaRepository = AlreadyAdoptedRepository(saved: saved)
        }

        await store.send(.advanceTapped) { $0.isLoading = true }
        await store.receive(\.adoptResponse.failure) {
            $0.errorText = "이미 함께하는 강아지가 있어요."
        }
        await store.receive(\.existingPersonaLoaded) {
            $0.isLoading = false
            $0.errorText = nil
        }
        await store.receive(\.delegate)
    }
}

private struct AlreadyAdoptedRepository: PersonaRepository {
    var saved: PetPersona? = nil

    func load() async throws -> PersonaSnapshot { PersonaSnapshot(persona: saved, catalog: .sample) }
    func save(_ persona: PetPersona) async throws -> PetPersona { persona }
    func drawCandidates(source: String) async throws -> [AdoptionCandidate] { [] }
    func adopt(slot: Int, profile: PetPersona) async throws -> PetPersona { throw AdoptionError.alreadyAdopted }
    func resetForTesting() async throws {}
}
