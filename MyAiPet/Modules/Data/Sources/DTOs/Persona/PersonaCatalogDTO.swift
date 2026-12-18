import Core
import Domain

enum PersonaCatalogDTO {
    static func toDomain(_ json: JSONValue) -> PersonaCatalog? {
        let temperaments = (json["temperaments"]?.arrayValue ?? []).compactMap(temperament)
        let breeds = (json["breeds"]?.arrayValue ?? []).compactMap(breed)
        var stageDefaults: [LifeStage: String] = [:]
        for stage in LifeStage.allCases {
            stageDefaults[stage] = json["stageDefaults"]?[stage.rawValue]?.stringValue
        }
        return PersonaCatalog(temperaments: temperaments, breeds: breeds, stageDefaults: stageDefaults)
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
        guard let code = json["code"]?.stringValue, let label = json["label"]?.stringValue else { return nil }
        return Breed(
            code: code,
            label: label,
            size: json["size"]?.stringValue.flatMap(Breed.Size.init(rawValue:)),
            defaultTemperamentCode: json["defaultTemperament"]?.stringValue
        )
    }
}
