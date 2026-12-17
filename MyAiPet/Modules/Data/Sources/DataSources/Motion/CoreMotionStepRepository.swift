import CoreMotion
import Domain
import Foundation

/// 기기는 최근 7일 걸음만 돌려주므로, 읽을 때마다 그날 합계를 기기에 저장해 두고 그 이전은 저장본으로 채워요.
public struct CoreMotionStepRepository: StepRepository {
    private static let historyDays = 7
    private static let storeKey = "dailySteps"

    public init() {}

    public func requestAccess() async -> StepAccess {
        guard CMPedometer.isStepCountingAvailable() else { return .unavailable }
        if CMPedometer.authorizationStatus() == .notDetermined {
            let now = Date.now
            _ = try? await steps(from: now.addingTimeInterval(-60), to: now)
        }
        switch CMPedometer.authorizationStatus() {
        case .authorized: return .authorized
        case .notDetermined, .denied, .restricted: return .denied
        @unknown default: return .denied
        }
    }

    public func dailySteps(in interval: DateInterval) async throws -> [DailySteps] {
        try await saveRecentDays()
        return stored()
            .map { DailySteps(day: Date(timeIntervalSince1970: $0.key), count: $0.value) }
            .filter { interval.contains($0.day) && $0.day < interval.end }
            .sorted { $0.day < $1.day }
    }

    public func syncRecentDays() async throws {
        guard CMPedometer.isStepCountingAvailable(),
              CMPedometer.authorizationStatus() == .authorized
        else { return }
        try await saveRecentDays()
    }

    private func saveRecentDays() async throws {
        let calendar = Calendar.current
        let now = Date.now
        let today = calendar.startOfDay(for: now)
        var history = stored()
        for offset in 0..<Self.historyDays {
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today),
                  let next = calendar.date(byAdding: .day, value: 1, to: day)
            else { continue }
            let count = try await steps(from: day, to: min(next, now))
            if count > 0 {
                history[day.timeIntervalSince1970] = count
            }
        }
        UserDefaults.standard.set(
            Dictionary(uniqueKeysWithValues: history.map { (String(Int($0.key)), $0.value) }),
            forKey: Self.storeKey
        )
    }

    private func stored() -> [TimeInterval: Int] {
        let raw = UserDefaults.standard.dictionary(forKey: Self.storeKey) as? [String: Int] ?? [:]
        return Dictionary(uniqueKeysWithValues: raw.compactMap { key, value in
            TimeInterval(key).map { ($0, value) }
        })
    }

    private func steps(from start: Date, to end: Date) async throws -> Int {
        try await withCheckedThrowingContinuation { continuation in
            let pedometer = CMPedometer()
            pedometer.queryPedometerData(from: start, to: end) { data, error in
                _ = pedometer
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: data?.numberOfSteps.intValue ?? 0)
                }
            }
        }
    }
}
