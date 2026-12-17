/// 주제 판정, 경고 누적, 출력 검사는 서버(chat 함수)가 하고, 앱은 결과에 맞는 말풍선만 골라요.
public protocol ChatRepository: Sendable {
    func send(_ message: String, history: [ChatMessage], situation: ChatSituation) async throws -> ChatOutcome
    /// 지난 대화를 요약해 펫의 기억으로 저장해요. 앱이 기다리다 끊어도 서버는 요약을 끝까지 진행해요.
    @discardableResult
    func summarizeConversations() async throws -> Int
}
