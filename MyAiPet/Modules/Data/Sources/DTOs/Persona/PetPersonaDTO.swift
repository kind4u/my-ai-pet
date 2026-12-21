import Core
import Domain
import Foundation

enum PetPersonaDTO {
    static func toDomain(_ json: JSONValue) -> PetPersona? {
        guard let name = json["name"]?.stringValue, let ageMonths = json["ageMonths"]?.intValue else { return nil }
        var persona = PetPersona(name: name, ageMonths: ageMonths)
        persona.nextGrowthAt = ServerDateDTO.toDomain(json["nextGrowthAt"])
        persona.temperamentCode = json["temperament"]?.stringValue
        persona.breedCode = json["breed"]?.stringValue
        persona.adoptionSourceCode = json["adoptionSource"]?.stringValue
        persona.address = json["address"]?.stringValue.flatMap(Address.init(rawValue:))
        persona.favorites = Set((json["favorites"]?.arrayValue ?? []).compactMap { $0.stringValue.flatMap(Favorite.init(rawValue:)) })
        persona.fears = Set((json["fears"]?.arrayValue ?? []).compactMap { $0.stringValue.flatMap(Fear.init(rawValue:)) })
        return persona
    }

    /// 서버는 이름·호칭·좋아하는 것·무서워하는 것만 받아요.
    static func profile(from persona: PetPersona) -> [String: JSONValue] {
        [
            "name": .string(persona.name),
            "address": persona.address.map { .string($0.rawValue) } ?? .null,
            "favorites": .array(persona.favorites.ordered.map { .string($0.rawValue) }),
            "fears": .array(persona.fears.ordered.map { .string($0.rawValue) }),
        ]
    }

    /// guard-test처럼 서버가 페르소나 전체를 요청 본문에서 읽을 때 써요.
    static func request(from persona: PetPersona) -> JSONValue {
        var body = profile(from: persona)
        body["ageMonths"] = .int(persona.ageMonths)
        body["temperament"] = persona.temperamentCode.map { .string($0) } ?? .null
        body["breed"] = persona.breedCode.map { .string($0) } ?? .null
        body["adoptionSource"] = persona.adoptionSourceCode.map { .string($0) } ?? .null
        return .object(body)
    }
}

enum AdoptionCandidateDTO {
    static func toDomain(_ json: JSONValue) -> AdoptionCandidate? {
        guard let slot = json["slot"]?.intValue,
              let source = json["source"]?.stringValue,
              let breed = json["breed"]?.stringValue,
              let temperament = json["temperament"]?.stringValue,
              let ageMonths = json["ageMonths"]?.intValue
        else { return nil }
        return AdoptionCandidate(
            slot: slot,
            sourceCode: source,
            breedCode: breed,
            temperamentCode: temperament,
            ageMonths: ageMonths
        )
    }

    static func list(_ json: JSONValue?) -> [AdoptionCandidate] {
        (json?.arrayValue ?? []).compactMap(toDomain)
    }
}
