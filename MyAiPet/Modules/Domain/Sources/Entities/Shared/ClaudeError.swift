import Foundation

public enum ClaudeError: LocalizedError, Equatable {
    case http(status: Int, body: String)
    case refused
    case unexpectedResponse

    public var errorDescription: String? {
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
