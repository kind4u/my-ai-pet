import Foundation

struct ChatMessage: Identifiable {
    enum Role: String {
        case user, assistant
    }

    let id = UUID()
    let role: Role
    let segments: [ReplySegment]
    /// thinking 블록까지 수정 없이 다시 보내야 해서 응답 원본을 그대로 보관해요.
    let apiContent: JSONValue
    var usage: String? = nil
    var isBlocked = false

    init(role: Role, segments: [ReplySegment], apiContent: JSONValue, usage: String? = nil, isBlocked: Bool = false) {
        self.role = role
        self.segments = segments
        self.apiContent = apiContent
        self.usage = usage
        self.isBlocked = isBlocked
    }

    init(role: Role, text: String, usage: String? = nil, isBlocked: Bool = false) {
        self.init(role: role, segments: [ReplySegment(kind: .dialogue, text: text)], apiContent: .string(text), usage: usage, isBlocked: isBlocked)
    }
}

struct ReplySegment: Identifiable {
    enum Kind: String {
        case dialogue, narration
    }

    let id = UUID()
    let kind: Kind
    let text: String

    init(kind: Kind, text: String) {
        self.kind = kind
        self.text = text
    }

    init?(json: JSONValue) {
        guard let kind = json["type"]?.stringValue.flatMap(Kind.init(rawValue:)),
              let text = json["text"]?.stringValue, !text.isEmpty
        else { return nil }
        self.init(kind: kind, text: text)
    }
}

enum ClaudeError: LocalizedError {
    case http(status: Int, body: String)
    case refused
    case unexpectedResponse

    var errorDescription: String? {
        switch self {
        case .http(let status, let body):
            "API 오류 (\(status)): \(body)"
        case .refused:
            "Claude가 이 요청에 답하지 않기로 했어요."
        case .unexpectedResponse:
            "서버 응답을 이해하지 못했어요."
        }
    }
}

struct ClaudeReply {
    let segments: [ReplySegment]
    let content: JSONValue
    let inputTokens: Int
    let outputTokens: Int
}

nonisolated enum JSONValue: Codable, Sendable {
    case string(String)
    case int(Int)
    case double(Double)
    case bool(Bool)
    case object([String: JSONValue])
    case array([JSONValue])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Int.self) {
            self = .int(value)
        } else if let value = try? container.decode(Double.self) {
            self = .double(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([JSONValue].self) {
            self = .array(value)
        } else {
            self = .object(try container.decode([String: JSONValue].self))
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value): try container.encode(value)
        case .int(let value): try container.encode(value)
        case .double(let value): try container.encode(value)
        case .bool(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .null: try container.encodeNil()
        }
    }

    subscript(key: String) -> JSONValue? {
        if case .object(let object) = self { return object[key] }
        return nil
    }

    var stringValue: String? {
        if case .string(let value) = self { return value }
        return nil
    }

    var boolValue: Bool? {
        if case .bool(let value) = self { return value }
        return nil
    }

    var intValue: Int? {
        if case .int(let value) = self { return value }
        return nil
    }

    var arrayValue: [JSONValue]? {
        if case .array(let value) = self { return value }
        return nil
    }

    var prettyPrinted: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        guard let data = try? encoder.encode(self) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }
}
