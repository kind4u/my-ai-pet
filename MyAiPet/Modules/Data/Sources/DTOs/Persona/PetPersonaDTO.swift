import Core
import Domain
import Foundation

enum PetPersonaDTO {
    /// 생일은 시간대 없이 날짜만 주고받아요. UTC로 바꾸면 한국 자정이 전날로 저장돼요.
    private static let birthdayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    static func toDomain(_ json: JSONValue) -> PetPersona? {
        guard let name = json["name"]?.stringValue, let ageMonths = json["ageMonths"]?.intValue else { return nil }
        var persona = PetPersona(name: name, ageMonths: ageMonths)
        persona.birthday = json["birthday"]?.stringValue.flatMap(birthdayFormatter.date(from:))
        persona.temperamentCode = json["temperament"]?.stringValue
        persona.breedCode = json["breed"]?.stringValue
        persona.address = json["address"]?.stringValue.flatMap(Address.init(rawValue:))
        persona.favorites = Set((json["favorites"]?.arrayValue ?? []).compactMap { $0.stringValue.flatMap(Favorite.init(rawValue:)) })
        persona.fears = Set((json["fears"]?.arrayValue ?? []).compactMap { $0.stringValue.flatMap(Fear.init(rawValue:)) })
        return persona
    }

    static func request(from persona: PetPersona) -> JSONValue {
        .object([
            "name": .string(persona.name),
            "ageMonths": .int(persona.currentAgeMonths),
            "birthday": persona.birthday.map { .string(birthdayFormatter.string(from: $0)) } ?? .null,
            "temperament": persona.temperamentCode.map { .string($0) } ?? .null,
            "breed": persona.breedCode.map { .string($0) } ?? .null,
            "address": persona.address.map { .string($0.rawValue) } ?? .null,
            "favorites": .array(persona.favorites.ordered.map { .string($0.rawValue) }),
            "fears": .array(persona.fears.ordered.map { .string($0.rawValue) }),
        ])
    }
}
