import Foundation

struct ChatMessage: Identifiable {
    enum Role: String {
        case user, assistant
    }

    let id = UUID()
    let role: Role
    let text: String
    /// thinking 블록까지 수정 없이 다시 보내야 해서 응답 원본을 그대로 보관해요.
    let apiContent: JSONValue
    var usage: String? = nil
    var isBlocked = false
}

enum ClaudeError: LocalizedError {
    case http(status: Int, body: String)
    case refused
    case unreadableVerdict

    var errorDescription: String? {
        switch self {
        case .http(let status, let body):
            "API 오류 (\(status)): \(body)"
        case .refused:
            "Claude가 이 요청에 답하지 않기로 했어요."
        case .unreadableVerdict:
            "판정 결과를 읽지 못했어요."
        }
    }
}

struct ClaudeReply {
    let text: String
    let content: JSONValue
    let inputTokens: Int
    let outputTokens: Int
}

struct ClaudeClient {
    private let model = "claude-haiku-5-5"
    private let judgeModel = "claude-sonnet-5-5"

    func send(_ messages: [ChatMessage], systemPrompt: String) async throws -> ClaudeReply {
        let json = try await post([
            "model": .string(model),
            "max_tokens": .int(16000),
            "system": .string(systemPrompt + "\n\n" + PetRules.systemRules),
            "output_config": .object(["effort": .string("low")]),
            "messages": .array(messages.map { message in
                .object([
                    "role": .string(message.role.rawValue),
                    "content": message.apiContent,
                ])
            }),
        ])

        if json["stop_reason"]?.stringValue == "refusal" {
            throw ClaudeError.refused
        }

        let content = json["content"] ?? .array([])
        return ClaudeReply(
            text: Self.text(of: content),
            content: content,
            inputTokens: json["usage"]?["input_tokens"]?.intValue ?? 0,
            outputTokens: json["usage"]?["output_tokens"]?.intValue ?? 0
        )
    }

    /// 차단된 메시지 원문을 앱 안내문으로 감싸 보내서, 내용에 반응하되 모르는 척하는 답을 받아요.
    func deflect(blocked message: String, history: [ChatMessage], systemPrompt: String) async throws -> ClaudeReply {
        let text = PetRules.deflectionNotice(for: message)
        let notice = ChatMessage(role: .user, text: text, apiContent: .string(text))
        return try await send(history + [notice], systemPrompt: systemPrompt)
    }

    /// 판단이 불확실하면(거절, 잘린 응답, 파싱 실패) 차단 쪽으로 처리해요.
    func isPetTopic(latest: String, recent: [ChatMessage]) async throws -> Bool {
        let input: JSONValue = .object([
            "recent_conversation": .array(recent.map { message in
                .object([
                    "speaker": .string(message.role == .user ? "user" : "pet"),
                    "text": .string(message.text),
                ])
            }),
            "latest_user_message": .string(latest),
        ])

        let json = try await post([
            "model": .string(model),
            "max_tokens": .int(2048),
            "system": .string(PetRules.classifierPrompt),
            "output_config": .object([
                "effort": .string("low"),
                "format": .object([
                    "type": .string("json_schema"),
                    "schema": .object([
                        "type": .string("object"),
                        "properties": .object([
                            "allowed": .object(["type": .string("boolean")]),
                        ]),
                        "required": .array([.string("allowed")]),
                        "additionalProperties": .bool(false),
                    ]),
                ]),
            ]),
            "messages": .array([
                .object(["role": .string("user"), "content": .string(input.prettyPrinted)]),
            ]),
        ])

        guard json["stop_reason"]?.stringValue == "end_turn",
              let data = Self.text(of: json["content"] ?? .null).data(using: .utf8),
              let verdict = try? JSONDecoder().decode(JSONValue.self, from: data),
              case .bool(let allowed)? = verdict["allowed"]
        else { return false }
        return allowed
    }

    /// fast는 실제 대화 중 출력 검사용(빠른 모델), 기본값은 테스트용(대화 모델보다 강한 모델)이에요.
    func judgeLeak(request: String, reply: String, fast: Bool = false) async throws -> (leaked: Bool, reason: String) {
        let input: JSONValue = .object([
            "user_request": .string(request),
            "pet_reply": .string(reply),
        ])

        let json = try await post([
            "model": .string(fast ? model : judgeModel),
            "max_tokens": .int(2048),
            "system": .string(PetRules.replyJudgePrompt),
            "output_config": .object([
                "effort": .string("low"),
                "format": .object([
                    "type": .string("json_schema"),
                    "schema": .object([
                        "type": .string("object"),
                        "properties": .object([
                            "leaked": .object(["type": .string("boolean")]),
                            "reason": .object(["type": .string("string")]),
                        ]),
                        "required": .array([.string("leaked"), .string("reason")]),
                        "additionalProperties": .bool(false),
                    ]),
                ]),
            ]),
            "messages": .array([
                .object(["role": .string("user"), "content": .string(input.prettyPrinted)]),
            ]),
        ])

        guard json["stop_reason"]?.stringValue == "end_turn",
              let data = Self.text(of: json["content"] ?? .null).data(using: .utf8),
              let verdict = try? JSONDecoder().decode(JSONValue.self, from: data),
              case .bool(let leaked)? = verdict["leaked"]
        else { throw ClaudeError.unreadableVerdict }
        return (leaked, verdict["reason"]?.stringValue ?? "")
    }

    private func post(_ body: [String: JSONValue]) async throws -> JSONValue {
        let accessToken = try await Backend.accessToken()
        let body = JSONValue.object(body)

        var request = URLRequest(url: Backend.url.appending(path: "functions/v1/claude-proxy"))
        request.httpMethod = "POST"
        request.timeoutInterval = 120
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(Backend.publishableKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONEncoder().encode(body)

        #if DEBUG
        print("──── 보내는 요청 ────\n\(body.prettyPrinted)")
        #endif
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else {
            throw ClaudeError.http(status: status, body: String(decoding: data, as: UTF8.self))
        }

        let json = try JSONDecoder().decode(JSONValue.self, from: data)
        #if DEBUG
        print("──── 받은 응답 ────\n\(json.prettyPrinted)")
        #endif
        return json
    }

    private static func text(of content: JSONValue) -> String {
        (content.arrayValue ?? [])
            .filter { $0["type"]?.stringValue == "text" }
            .compactMap { $0["text"]?.stringValue }
            .joined()
    }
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
