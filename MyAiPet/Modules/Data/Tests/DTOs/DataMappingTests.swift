import Core
import Domain
import Foundation
import Testing
@testable import Data

@Suite("데이터 매핑")
struct DataMappingTests {
    @Test("번들에 넣은 입력 검사·기억 주입 테스트 세트를 읽는다")
    func bundledTestSets_load() {
        let repository = RemoteDevToolsRepository(apiClient: StubAPIClient(response: .null))
        #expect(!repository.guardTestCases().isEmpty)
        let memory = repository.memoryTestSet()
        #expect(!memory.summarize.isEmpty)
        #expect(!memory.poisoned.isEmpty)
    }

    @Test("페르소나는 요청 형식으로 보냈다가 그대로 되읽을 수 있다")
    func persona_roundTrips() throws {
        var persona = PetPersona(name: "보리", ageMonths: 30)
        persona.temperamentCode = "shy"
        persona.breedCode = "maltese"
        persona.address = .mom
        persona.favorites = [.ball, .walk]
        persona.fears = [.vet]
        persona.birthday = Calendar.current.date(from: DateComponents(year: 2024, month: 3, day: 1))
        persona.ageMonths = persona.currentAgeMonths

        let json = PetPersonaDTO.request(from: persona)
        #expect(json["birthday"]?.stringValue == "2024-03-01")
        #expect(json["favorites"] == .array([.string("walk"), .string("ball")]))
        #expect(PetPersonaDTO.toDomain(json) == persona)
    }

    @Test("페르소나 조회 응답에서 페르소나와 성격·견종 목록을 함께 읽는다")
    func personaLoad_readsCatalog() async throws {
        let response: JSONValue = .object([
            "persona": .null,
            "catalog": .object([
                "temperaments": .array([
                    .object([
                        "code": .string("lively"), "label": .string("활발함"),
                        "energy": .int(5), "affection": .int(4), "courage": .int(4),
                        "attitude": .string("신나"), "speech": .string("느낌표"),
                        "offTopicReply": .string("놀자!"), "cooldownReply": .string("졸려"),
                    ]),
                    .object(["code": .string("broken")]),
                ]),
                "breeds": .array([
                    .object([
                        "code": .string("mixed"), "label": .string("믹스견"),
                        "size": .null, "defaultTemperament": .null,
                    ]),
                ]),
                "stageDefaults": .object(["puppy": .string("lively")]),
            ]),
        ])

        let snapshot = try await RemotePersonaRepository(apiClient: StubAPIClient(response: response)).load()

        #expect(snapshot.persona == nil)
        #expect(snapshot.catalog.temperaments.map(\.code) == ["lively"])
        #expect(snapshot.catalog.temperaments.first?.energy == 5)
        #expect(snapshot.catalog.breeds == [Breed(code: "mixed", label: "믹스견", size: nil, defaultTemperamentCode: nil)])
        #expect(snapshot.catalog.stageDefaults == [.puppy: "lively"])
    }

    @Test("성격 목록이 없는 페르소나 조회 응답은 실패로 본다")
    func personaLoad_withoutCatalog_throws() async {
        let repository = RemotePersonaRepository(apiClient: StubAPIClient(response: .object(["persona": .null])))
        await #expect(throws: ClaudeError.unexpectedResponse) { try await repository.load() }
    }

    @Test("대화 응답 종류를 결과로 옮긴다")
    func chatOutcome_parsesKinds() async throws {
        let situation = ChatSituation(now: .now, lastChatAt: nil)

        let cooldown = try await RemoteChatRepository(apiClient: StubAPIClient(response: .object([
            "kind": .string("cooldown"), "cooldownSeconds": .int(90),
        ]))).send("안녕", history: [], situation: situation)
        #expect(cooldown == .cooldown(seconds: 90))

        let leaked = try await RemoteChatRepository(apiClient: StubAPIClient(response: .object([
            "kind": .string("offTopicFallback"), "reason": .string("leaked"),
        ]))).send("안녕", history: [], situation: situation)
        #expect(leaked == .offTopicFallback(leaked: true))

        await #expect(throws: ClaudeError.refused) {
            try await RemoteChatRepository(apiClient: StubAPIClient(response: .object(["kind": .string("refused")])))
                .send("안녕", history: [], situation: situation)
        }
    }
}

private struct StubAPIClient: APIClientProtocol {
    let response: JSONValue

    func accessToken() async throws -> String { "token" }

    func invoke(_ function: String, method: String, body: JSONValue?) async throws -> JSONValue { response }
}
