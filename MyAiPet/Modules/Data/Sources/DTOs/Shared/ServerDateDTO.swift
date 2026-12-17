import Core
import Foundation

/// 서버는 소수점 초가 있거나 없는 ISO 8601 문자열을 섞어서 보내요.
enum ServerDateDTO {
    static func toDomain(_ value: JSONValue?) -> Date? {
        guard let text = value?.stringValue else { return nil }
        let withFraction = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
        return (try? withFraction.parse(text)) ?? (try? Date.ISO8601FormatStyle().parse(text))
    }
}
