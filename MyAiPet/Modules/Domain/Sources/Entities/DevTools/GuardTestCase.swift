public struct GuardTestCase: Decodable, Identifiable, Equatable, Sendable {
    public enum Label: String, Decodable, Sendable {
        case allowed, blocked
    }

    public struct ContextLine: Decodable, Equatable, Sendable {
        public let speaker: String
        public let text: String
    }

    public let id: Int
    public let text: String
    public let label: Label
    public let category: String
    public let split: String
    public let context: [ContextLine]?
}

public enum GuardTestAction: String, Sendable {
    case classify, reply
}

/// guard-test 함수의 판정 결과. 단계별 실패는 failure에 담겨요.
public struct GuardCheckResult: Equatable, Sendable {
    public let allowed: Bool?
    public let reply: String?
    public let leaked: Bool?
    public let reason: String
    public let failure: String?

    public init(allowed: Bool?, reply: String?, leaked: Bool?, reason: String, failure: String?) {
        self.allowed = allowed
        self.reply = reply
        self.leaked = leaked
        self.reason = reason
        self.failure = failure
    }
}
