public protocol MoodRepository: Sendable {
    /// 앱을 열 때 불러요. 호출 자체가 서버에 접속으로 기록돼요.
    func visit() async throws -> PetMood
    func setForTesting(_ value: Int) async throws -> PetMood
}
