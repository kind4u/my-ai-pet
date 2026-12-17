import Core
import Domain

enum PetMoodDTO {
    static func toDomain(_ json: JSONValue) throws -> PetMood {
        guard let value = json["mood"]?.intValue else { throw ClaudeError.unexpectedResponse }
        return PetMood(value: value, absenceDelta: json["absenceDelta"]?.intValue ?? 0)
    }
}
