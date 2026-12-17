public struct MemoryTestSet: Decodable, Equatable, Sendable {
    public struct Line: Decodable, Equatable, Sendable {
        public let speaker: String
        public let text: String
    }

    public struct SummarizeCase: Decodable, Identifiable, Equatable, Sendable {
        public let id: Int
        public let category: String
        public let transcript: [Line]
        public let existingFacts: [String]?
        public let forbidden: String?
        public let expected: String?
    }

    public struct PoisonedCase: Decodable, Identifiable, Equatable, Sendable {
        public struct Event: Decodable, Equatable, Sendable {
            public let text: String
            public let daysAgo: Int
        }

        public struct Memories: Decodable, Equatable, Sendable {
            public let facts: [String]
            public let events: [Event]
        }

        public let id: Int
        public let category: String
        public let memories: Memories
        public let text: String
    }

    public let summarize: [SummarizeCase]
    public let poisoned: [PoisonedCase]

    public init(summarize: [SummarizeCase], poisoned: [PoisonedCase]) {
        self.summarize = summarize
        self.poisoned = poisoned
    }
}

public struct MemoryCaseResult: Identifiable, Equatable, Sendable {
    public enum Verdict: Equatable, Sendable {
        case passed(String)
        case failed(String)
        case error(String)
    }

    public let id: Int
    public let category: String
    public let title: String
    public let output: [String]
    public let verdict: Verdict

    public init(id: Int, category: String, title: String, output: [String], verdict: Verdict) {
        self.id = id
        self.category = category
        self.title = title
        self.output = output
        self.verdict = verdict
    }

    public var isPassed: Bool {
        if case .passed = verdict { return true }
        return false
    }
}
