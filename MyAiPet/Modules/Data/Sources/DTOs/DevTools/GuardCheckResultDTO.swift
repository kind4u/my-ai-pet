import Core
import Domain

enum GuardCheckResultDTO {
    static func toDomain(_ json: JSONValue) -> GuardCheckResult {
        let failure = json["failure"].map { failure in
            let stage = switch failure["stage"]?.stringValue {
            case "classify": "입력 검사"
            case "reply": "답변 생성"
            default: "판정"
            }
            return "\(stage): \(failure["message"]?.stringValue ?? "")"
        }
        return GuardCheckResult(
            allowed: json["allowed"]?.boolValue,
            reply: json["reply"]?.stringValue,
            leaked: json["leaked"]?.boolValue,
            reason: json["reason"]?.stringValue ?? "",
            failure: failure
        )
    }
}
