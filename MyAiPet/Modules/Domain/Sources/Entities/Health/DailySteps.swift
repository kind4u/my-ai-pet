import Foundation

public struct DailySteps: Equatable, Sendable {
    /// 그날 0시
    public var day: Date
    public var count: Int

    public init(day: Date, count: Int) {
        self.day = day
        self.count = count
    }
}
