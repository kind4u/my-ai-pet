import Foundation

/// 마지막 대화 시각. 대화 시작 상황 프롬프트와 이후 알림 예약의 기준으로 써요.
enum ChatActivity {
    private static let key = "lastChatAt"

    static var lastChatAt: Date? {
        get { UserDefaults.standard.object(forKey: key) as? Date }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }
}

/// 대화를 시작한 시점의 상황. 한 대화 안에서는 고정해서 서버가 만드는 시스템 프롬프트가 바뀌지 않게 하고, conversationId로 서버가 대화를 묶어 요약해요.
struct ChatSituation: Equatable {
    let conversationId = UUID()
    let now: Date
    let lastChatAt: Date?
}
