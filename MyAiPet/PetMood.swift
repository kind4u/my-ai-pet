import Foundation

/// 기분의 기준값은 서버가 가져요. 앱은 받은 값을 보여 주기만 해요.
struct PetMood: Equatable {
    /// 0~100
    var value: Int
    /// 이번 접속에서 미접속 때문에 깎인 양(0 이하)
    var absenceDelta: Int
}

enum MoodStore {
    /// 앱을 열 때 불러요. 호출 자체가 서버에 접속으로 기록돼요.
    static func visit() async throws -> PetMood {
        let json = try await Backend.invoke("mood")
        guard let value = json["mood"]?.intValue else { throw ClaudeError.unexpectedResponse }
        return PetMood(value: value, absenceDelta: json["absenceDelta"]?.intValue ?? 0)
    }

    #if DEBUG
    static func setForTesting(_ value: Int) async throws -> PetMood {
        let json = try await Backend.invoke("dev-mood", body: .object(["mood": .int(value)]))
        guard let value = json["mood"]?.intValue else { throw ClaudeError.unexpectedResponse }
        return PetMood(value: value, absenceDelta: 0)
    }
    #endif
}
