import Foundation

public enum StepAccess: Equatable, Sendable {
    case authorized
    /// 사용자가 거부했거나 기기 제한으로 막힘. 설정 앱에서 다시 켤 수 있어요.
    case denied
    case unavailable
}

/// 걸음 수는 기기에서만 읽고 저장하며 서버로 보내지 않아요.
public protocol StepRepository: Sendable {
    /// 아직 묻지 않았으면 권한 창을 띄우고, 응답 뒤의 상태를 돌려줘요.
    func requestAccess() async -> StepAccess
    /// 이미 허용된 경우에만 최근 걸음을 기기에 저장해 둬요. 권한 창은 띄우지 않아요.
    func syncRecentDays() async throws
    /// 걸음이 기록된 날만 돌려줘요.
    func dailySteps(in interval: DateInterval) async throws -> [DailySteps]
}
