import Foundation

/// 마지막 대화 시각. 대화 시작 상황 프롬프트와 이후 알림 예약의 기준으로 써요.
public protocol ChatActivityStore: Sendable {
    func lastChatAt() -> Date?
    func setLastChatAt(_ date: Date)
}
