import Domain
import Foundation
import Testing

@Suite("펫 페르소나")
struct PetPersonaTests {
    @Test("이름이 비어 있으면 기본 이름을, 길면 제한 길이까지만 쓴다")
    func safeName() {
        #expect(PetPersona(name: " \n ", ageMonths: 1).safeName == PetPersona.default.name)
        #expect(PetPersona(name: "가나다라마바사아자차카", ageMonths: 1).safeName == "가나다라마바사아자차")
    }

    @Test("나이에 따라 성장 단계와, 목록에서 고른 나이별 기본 성격이 정해진다", arguments: [
        (5, LifeStage.puppy, "lively"),
        (24, .young, "lively"),
        (60, .adult, "calm"),
        (120, .senior, "calm"),
    ])
    func stage(ageMonths: Int, stage: LifeStage, temperamentCode: String) {
        let persona = PetPersona(name: "초코", ageMonths: ageMonths)
        #expect(persona.stage == stage)
        #expect(PersonaCatalog.sample.temperament(for: persona).code == temperamentCode)
    }

    @Test("고른 성격이 목록에 있으면 그 성격을, 목록에서 빠졌으면 나이별 기본 성격을 쓴다")
    func temperament_fallsBackToStageDefault() {
        var persona = PetPersona(name: "초코", ageMonths: 60)
        persona.temperamentCode = "aloof"
        #expect(PersonaCatalog.sample.temperament(for: persona).code == "aloof")
        persona.temperamentCode = "removed"
        #expect(PersonaCatalog.sample.temperament(for: persona).code == "calm")
    }

    @Test("성격이 하나도 없는 목록은 만들 수 없다")
    func catalog_requiresTemperament() {
        #expect(PersonaCatalog(temperaments: [], breeds: [], adoptionSources: [], stageDefaults: [:]) == nil)
    }

    @Test("나이 표시는 0살이면 개월만, 딱 맞는 해면 살만 쓴다")
    func ageDescription() {
        #expect(PetPersona(name: "초코", ageMonths: 5).ageDescription == "5개월")
        #expect(PetPersona(name: "초코", ageMonths: 24).ageDescription == "2살")
        #expect(PetPersona(name: "초코", ageMonths: 27).ageDescription == "2살 3개월")
    }
}
