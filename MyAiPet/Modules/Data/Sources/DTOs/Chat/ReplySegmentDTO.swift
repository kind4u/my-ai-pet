import Core
import Domain

enum ReplySegmentDTO {
    static func toDomain(_ json: JSONValue) -> ReplySegment? {
        guard let kind = json["type"]?.stringValue.flatMap(ReplySegment.Kind.init(rawValue:)),
              let text = json["text"]?.stringValue, !text.isEmpty
        else { return nil }
        return ReplySegment(kind: kind, text: text)
    }
}
