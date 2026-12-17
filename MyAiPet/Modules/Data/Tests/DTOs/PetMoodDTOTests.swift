import Core
import Domain
import Testing
@testable import Data

@Suite("PetMoodDTO")
struct PetMoodDTOTests {
    @Test("기분 값과 미접속 감소량을 옮기고, 감소량이 없으면 0 으로 둔다")
    func toDomain_mapsMood() throws {
        #expect(try PetMoodDTO.toDomain(.object(["mood": .int(40), "absenceDelta": .int(-5)])) == PetMood(value: 40, absenceDelta: -5))
        #expect(try PetMoodDTO.toDomain(.object(["mood": .int(70)])) == PetMood(value: 70, absenceDelta: 0))
    }

    @Test("기분 값이 없으면 알 수 없는 응답으로 본다")
    func toDomain_withoutMood_throws() {
        #expect(throws: ClaudeError.unexpectedResponse) {
            try PetMoodDTO.toDomain(.object([:]))
        }
    }
}
