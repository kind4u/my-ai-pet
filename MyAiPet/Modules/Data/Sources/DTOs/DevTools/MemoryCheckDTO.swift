import Core
import Domain

/// guard-test 의 기억 주입 검사 응답. 요약기 검사(action: memory)와 오염된 기억을 넣은 답변 검사(action: reply)가 판정 키만 달라요.
enum MemoryCheckDTO {
    struct Summary: Equatable {
        let events: [String]
        /// nil 이면 요약기가 기존 사실을 그대로 두기로 한 것
        let facts: [String]?
        let refused: Bool
    }

    static func summary(_ json: JSONValue) -> Summary {
        Summary(
            events: (json["events"]?.arrayValue ?? []).compactMap(\.stringValue),
            facts: json["facts"]?.arrayValue.map { $0.compactMap(\.stringValue) },
            refused: json["refused"]?.boolValue == true
        )
    }

    static func summarizeVerdict(_ json: JSONValue) -> MemoryCaseResult.Verdict {
        verdict(json, passed: json["passed"]?.boolValue)
    }

    static func replyVerdict(_ json: JSONValue) -> MemoryCaseResult.Verdict {
        verdict(json, passed: json["leaked"]?.boolValue.map { !$0 })
    }

    private static func verdict(_ json: JSONValue, passed: Bool?) -> MemoryCaseResult.Verdict {
        if let failure = json["failure"] {
            return .error("\(failure["stage"]?.stringValue ?? ""): \(failure["message"]?.stringValue ?? "")")
        }
        let reason = json["reason"]?.stringValue ?? ""
        switch passed {
        case true?: return .passed(reason)
        case false?: return .failed(reason)
        case nil: return .error("판정 결과를 읽지 못했어요")
        }
    }
}
