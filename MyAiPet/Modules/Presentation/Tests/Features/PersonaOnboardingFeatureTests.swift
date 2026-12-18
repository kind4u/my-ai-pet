import ComposableArchitecture
import Domain
import Testing
@testable import Presentation

@Suite("페르소나 온보딩")
@MainActor
struct PersonaOnboardingFeatureTests {
    @Test("견종을 고르면 그 견종의 기본 성격을 먼저 골라 둔다")
    func breedSelected_presetsTemperament() async {
        let shiba = PersonaCatalog.sample.breed(code: "shiba")!
        let store = TestStore(initialState: PersonaOnboardingFeature.State(catalog: .sample)) {
            PersonaOnboardingFeature()
        }

        await store.send(.breedSelected(shiba)) {
            $0.draft.breedCode = "shiba"
            $0.draft.temperamentCode = "aloof"
        }
    }

    @Test("기본 성격이 없는 견종을 고르면 이미 고른 성격을 그대로 둔다")
    func breedSelected_withoutDefault_keepsTemperament() async {
        var state = PersonaOnboardingFeature.State(catalog: .sample)
        state.draft.temperamentCode = "calm"
        let store = TestStore(initialState: state) {
            PersonaOnboardingFeature()
        }

        await store.send(.breedSelected(PersonaCatalog.sample.breed(code: "mixed"))) {
            $0.draft.breedCode = "mixed"
        }
    }
}
