import ComposableArchitecture
import Domain
import Testing
@testable import Presentation

@Suite("루트")
@MainActor
struct RootFeatureTests {
    @Test("저장된 페르소나가 없으면 온보딩부터 보여 준다")
    func task_withoutPersona_showsOnboarding() async {
        let store = TestStore(initialState: RootFeature.State()) {
            RootFeature()
        } withDependencies: {
            $0.personaRepository = InMemoryPersonaRepository(persona: nil)
        }

        await store.send(.task)
        await store.receive(\.loaded) {
            $0 = .onboarding(PersonaOnboardingFeature.State(catalog: .sample))
        }
    }

    @Test("펫이 없고 뽑아 둔 후보가 있으면 후보 선택부터 보여 준다")
    func task_withPendingCandidates_showsCandidates() async {
        let candidates = [AdoptionCandidate(slot: 1, sourceCode: "petShop", breedCode: "maltese", temperamentCode: "lively", ageMonths: 3)]
        let store = TestStore(initialState: RootFeature.State()) {
            RootFeature()
        } withDependencies: {
            $0.personaRepository = InMemoryPersonaRepository(persona: nil, candidates: candidates)
        }

        await store.send(.task)
        await store.receive(\.loaded) {
            $0 = .onboarding(PersonaOnboardingFeature.State(catalog: .sample, candidates: candidates))
        }
    }

    @Test("저장된 페르소나가 있으면 그 페르소나로 대화 화면을 연다")
    func task_withPersona_opensChat() async {
        let persona = PetPersona(name: "보리", ageMonths: 5)
        let store = TestStore(initialState: RootFeature.State()) {
            RootFeature()
        } withDependencies: {
            $0.personaRepository = InMemoryPersonaRepository(persona: persona)
        }

        await store.send(.task)
        await store.receive(\.loaded) {
            $0 = .chat(ChatFeature.State(persona: persona, catalog: .sample))
        }
    }

    @Test("페르소나를 불러오지 못하면 실패 화면을 보여 준다")
    func task_failure_showsFailed() async {
        let store = TestStore(initialState: RootFeature.State()) {
            RootFeature()
        } withDependencies: {
            $0.personaRepository = FailingPersonaRepository()
        }

        await store.send(.task)
        await store.receive(\.loaded) {
            $0 = .failed
        }
    }

    @Test("온보딩에서 저장을 마치면, 저장된 페르소나로 대화 화면을 연다")
    func onboardingFinished_opensChat() async {
        let persona = PetPersona(name: "보리", ageMonths: 5)
        let store = TestStore(initialState: .onboarding(PersonaOnboardingFeature.State(catalog: .sample))) {
            RootFeature()
        }

        await store.send(.onboarding(.delegate(.finished(persona, .sample)))) {
            $0 = .chat(ChatFeature.State(persona: persona, catalog: .sample))
        }
    }
}

private struct FailingPersonaRepository: PersonaRepository {
    struct Failure: Error {}

    func load() async throws -> PersonaSnapshot { throw Failure() }

    func save(_ persona: PetPersona) async throws -> PetPersona { throw Failure() }

    func drawCandidates(source: String) async throws -> [AdoptionCandidate] { throw Failure() }

    func adopt(slot: Int, profile: PetPersona) async throws -> PetPersona { throw Failure() }

    func resetForTesting() async throws { throw Failure() }
}
