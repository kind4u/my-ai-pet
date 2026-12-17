/// 기분의 기준값은 서버가 가져요. 앱은 받은 값을 보여 주기만 해요.
public struct PetMood: Equatable, Sendable {
    /// 0~100
    public var value: Int
    /// 이번 접속에서 미접속 때문에 깎인 양(0 이하)
    public var absenceDelta: Int

    public init(value: Int, absenceDelta: Int) {
        self.value = value
        self.absenceDelta = absenceDelta
    }
}
