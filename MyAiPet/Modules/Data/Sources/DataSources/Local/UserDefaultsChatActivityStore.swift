import Domain
import Foundation

public struct UserDefaultsChatActivityStore: ChatActivityStore {
    private static let key = "lastChatAt"

    public init() {}

    public func lastChatAt() -> Date? {
        UserDefaults.standard.object(forKey: Self.key) as? Date
    }

    public func setLastChatAt(_ date: Date) {
        UserDefaults.standard.set(date, forKey: Self.key)
    }
}
