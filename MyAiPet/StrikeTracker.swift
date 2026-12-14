import Foundation

/// 막힌 메시지 기록. 짧은 시간에 여러 번 막히면 쿨다운을 걸고, 최근에 막힌 적이 있으면 답변 출력 검사를 켜요.
struct StrikeTracker {
    static let limit = 3
    static let window: TimeInterval = 5 * 60
    static let cooldown: TimeInterval = 2 * 60
    static let watchWindow: TimeInterval = 10 * 60

    private var strikes: [Date] = []
    private var cooldownUntil: Date?

    func cooldownRemaining(at now: Date = .now) -> TimeInterval? {
        guard let cooldownUntil, cooldownUntil > now else { return nil }
        return cooldownUntil.timeIntervalSince(now)
    }

    func isWatching(at now: Date = .now) -> Bool {
        strikes.contains { now.timeIntervalSince($0) < Self.watchWindow }
    }

    mutating func record(at now: Date = .now) {
        strikes = strikes.filter { now.timeIntervalSince($0) < Self.watchWindow } + [now]
        if strikes.filter({ now.timeIntervalSince($0) < Self.window }).count >= Self.limit {
            cooldownUntil = now.addingTimeInterval(Self.cooldown)
        }
    }
}
