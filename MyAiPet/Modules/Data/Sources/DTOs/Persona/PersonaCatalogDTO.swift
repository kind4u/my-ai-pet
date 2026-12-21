import Core
import Domain

enum PersonaCatalogDTO {
    static func toDomain(_ json: JSONValue) -> PersonaCatalog? {
        let temperaments = (json["temperaments"]?.arrayValue ?? []).compactMap(temperament)
        let breeds = (json["breeds"]?.arrayValue ?? []).compactMap(breed)
        let sources = (json["adoptionSources"]?.arrayValue ?? []).compactMap(adoptionSource)
        return PersonaCatalog(temperaments: temperaments, breeds: breeds, adoptionSources: sources)
    }

    private static func temperament(_ json: JSONValue) -> Temperament? {
        guard let code = json["code"]?.stringValue,
              let label = json["label"]?.stringValue,
              let energy = json["energy"]?.intValue,
              let affection = json["affection"]?.intValue,
              let courage = json["courage"]?.intValue,
              let attitude = json["attitude"]?.stringValue,
              let offTopicReply = json["offTopicReply"]?.stringValue,
              let cooldownReply = json["cooldownReply"]?.stringValue
        else { return nil }
        return Temperament(
            code: code,
            label: label,
            energy: energy,
            affection: affection,
            courage: courage,
            attitude: attitude,
            offTopicReply: offTopicReply,
            cooldownReply: cooldownReply
        )
    }

    private static func breed(_ json: JSONValue) -> Breed? {
        guard let code = json["code"]?.stringValue,
              let label = json["label"]?.stringValue,
              let size = json["size"]?.stringValue.flatMap(Breed.Size.init(rawValue:))
        else { return nil }
        return Breed(code: code, label: label, size: size, isSpecial: json["isSpecial"]?.boolValue ?? false)
    }

    private static func adoptionSource(_ json: JSONValue) -> AdoptionSource? {
        guard let code = json["code"]?.stringValue,
              let label = json["label"]?.stringValue,
              let count = json["candidateCount"]?.intValue,
              let minAge = json["minAgeMonths"]?.intValue,
              let maxAge = json["maxAgeMonths"]?.intValue,
              minAge <= maxAge
        else { return nil }
        return AdoptionSource(
            code: code,
            label: label,
            description: json["description"]?.stringValue ?? "",
            candidateCount: count,
            ageRange: minAge...maxAge,
            rehomable: json["rehomable"]?.boolValue ?? true,
            specialChance: json["specialChance"]?.stringValue.flatMap(AdoptionSource.SpecialChance.init(rawValue:)) ?? .normal
        )
    }
}
