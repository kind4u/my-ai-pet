public protocol SessionRepository: Sendable {
    /// 익명 로그인 세션이 없으면 만들어요.
    func ensureSignedIn() async throws
}
