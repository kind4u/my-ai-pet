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

    @Test("서버가 계산한 나이와 다음 성장 시각, 입양 정보를 읽는다")
    func persona_readsServerFields() throws {
        let json: JSONValue = .object([
            "name": .string("보리"), "ageMonths": .int(27), "nextGrowthAt": .string("2026-12-20T12:00:00.000Z"),
            "temperament": .string("shy"), "breed": .string("maltese"), "adoptionSource": .string("petShop"),
            "address": .string("mom"), "favorites": .array([.string("walk")]), "fears": .array([]),
        ])

        let persona = try #require(PetPersonaDTO.toDomain(json))

        #expect(persona.ageMonths == 27)
        #expect(persona.nextGrowthAt == Date(timeIntervalSince1970: 1_797_768_000))
        #expect(persona.breedCode == "maltese")
        #expect(persona.adoptionSourceCode == "petShop")
        #expect(persona.favorites == [.walk])
    }

    @Test("프로필 저장 요청에는 이름·호칭·좋아하는 것·무서워하는 것만 담는다")
    func profileRequest_sendsEditableFieldsOnly() {
        var persona = PetPersona(name: "보리", ageMonths: 30)
        persona.breedCode = "samoyed"
        persona.temperamentCode = "sweet"
        persona.address = .mom
        persona.favorites = [.ball, .walk]

        let body = PetPersonaDTO.profile(from: persona)

        #expect(Set(body.keys) == ["name", "address", "favorites", "fears"])
        #expect(body["favorites"] == .array([.string("walk"), .string("ball")]))
    }

    @Test("이미 펫이 있어 입양이 막히면 alreadyAdopted로 알려 준다")
    func adopt_conflict_mapsToAdoptionError() async {
        let repository = RemotePersonaRepository(apiClient: FailingAPIClient(
            error: ClaudeError.http(status: 409, body: #"{"error":"already_adopted"}"#)
        ))
        await #expect(throws: AdoptionError.alreadyAdopted) {
            try await repository.adopt(slot: 1, profile: PetPersona(name: "보리", ageMonths: 0))
        }
    }

    @Test("페르소나 조회 응답에서 목록과 뽑아 둔 입양 후보를 함께 읽는다")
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
                        "code": .string("shiba"), "label": .string("시바이누"),
                        "size": .string("medium"), "isSpecial": .bool(true),
                    ]),
                ]),
                "adoptionSources": .array([
                    .object([
                        "code": .string("kennel"), "label": .string("전문 켄넬"), "description": .string("희귀"),
                        "candidateCount": .int(2), "minAgeMonths": .int(12), "maxAgeMonths": .int(24),
                        "rehomable": .bool(true),
                    ]),
                ]),
                "stageDefaults": .object(["puppy": .string("lively")]),
            ]),
            "candidates": .array([
                .object([
                    "slot": .int(1), "source": .string("kennel"), "breed": .string("shiba"),
                    "temperament": .string("lively"), "ageMonths": .int(12),
                ]),
            ]),
        ])

        let snapshot = try await RemotePersonaRepository(apiClient: StubAPIClient(response: response)).load()

        #expect(snapshot.persona == nil)
        #expect(snapshot.catalog.temperaments.map(\.code) == ["lively"])
        #expect(snapshot.catalog.temperaments.first?.energy == 5)
        #expect(snapshot.catalog.breeds == [Breed(code: "shiba", label: "시바이누", size: .medium, isSpecial: true)])
        #expect(snapshot.catalog.adoptionSources.first?.ageRange == 12...24)
        #expect(snapshot.catalog.stageDefaults == [.puppy: "lively"])
        #expect(snapshot.candidates == [
            AdoptionCandidate(slot: 1, sourceCode: "kennel", breedCode: "shiba", temperamentCode: "lively", ageMonths: 12),
        ])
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

private struct FailingAPIClient: APIClientProtocol {
    let error: any Error

    func accessToken() async throws -> String { "token" }

    func invoke(_ function: String, method: String, body: JSONValue?) async throws -> JSONValue { throw error }
}
