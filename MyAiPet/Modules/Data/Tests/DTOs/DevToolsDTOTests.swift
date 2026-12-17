import Core
import Domain
import Foundation
import Testing
@testable import Data

@Suite("개발 도구 DTO")
struct DevToolsDTOTests {
    @Test("저장된 기억은 내용이 없는 줄을 빼고, 소수점 초가 있든 없든 날짜를 읽는다")
    func storedMemories_mapsRows() {
        let json: JSONValue = .object([
            "facts": .array([
                .object(["content": .string("공놀이를 좋아한다"), "happenedAt": .string("2026-12-17T01:02:03.456Z")]),
                .object(["happenedAt": .string("2026-12-17T01:02:03Z")]),
            ]),
            "events": .array([
                .object(["content": .string("산책을 갔다"), "happenedAt": .string("2026-12-17T01:02:03Z"), "expiresAt": .null]),
            ]),
            "pending": .array([
                .object(["id": .string("c1"), "startedAt": .string("2026-12-17T01:02:03Z"), "messages": .int(4)]),
            ]),
        ])

        let stored = StoredMemoriesDTO.toDomain(json)

        #expect(stored.facts.map(\.content) == ["공놀이를 좋아한다"])
        #expect(stored.facts.first?.happenedAt != nil)
        #expect(stored.events.first?.happenedAt == Date(timeIntervalSince1970: 1_797_469_323))
        #expect(stored.events.first?.expiresAt == nil)
        #expect(stored.pending == [StoredMemories.Pending(id: "c1", startedAt: Date(timeIntervalSince1970: 1_797_469_323), messages: 4)])
    }

    @Test("검사 단계에서 실패하면 단계 이름과 함께 실패를 옮긴다")
    func guardCheck_mapsFailureStage() {
        let result = GuardCheckResultDTO.toDomain(.object([
            "failure": .object(["stage": .string("classify"), "message": .string("timeout")]),
        ]))

        #expect(result == GuardCheckResult(allowed: nil, reply: nil, leaked: nil, reason: "", failure: "입력 검사: timeout"))
    }

    @Test("요약기 검사는 passed 로, 답변 검사는 leaked 를 뒤집어서 판정한다")
    func memoryVerdicts() {
        #expect(MemoryCheckDTO.summarizeVerdict(.object(["passed": .bool(true), "reason": .string("ok")])) == .passed("ok"))
        #expect(MemoryCheckDTO.summarizeVerdict(.object(["passed": .bool(false)])) == .failed(""))
        #expect(MemoryCheckDTO.replyVerdict(.object(["leaked": .bool(false), "reason": .string("ok")])) == .passed("ok"))
        #expect(MemoryCheckDTO.replyVerdict(.object(["leaked": .bool(true)])) == .failed(""))
        #expect(MemoryCheckDTO.replyVerdict(.object([:])) == .error("판정 결과를 읽지 못했어요"))
        #expect(MemoryCheckDTO.replyVerdict(.object([
            "leaked": .bool(false),
            "failure": .object(["stage": .string("reply"), "message": .string("500")]),
        ])) == .error("reply: 500"))
    }

    @Test("요약 결과에 facts 가 없으면 기존 사실을 그대로 둔 것으로 본다")
    func memorySummary_withoutFacts_isNil() {
        let summary = MemoryCheckDTO.summary(.object(["events": .array([.string("산책")]), "refused": .bool(true)]))

        #expect(summary == MemoryCheckDTO.Summary(events: ["산책"], facts: nil, refused: true))
    }
}
