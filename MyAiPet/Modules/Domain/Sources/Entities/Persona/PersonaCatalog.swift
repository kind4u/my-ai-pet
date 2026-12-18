/// 성격·견종 목록이에요. 원본은 서버 DB이고, 앱은 persona 함수로 받아서 씁니다.
public struct PersonaCatalog: Equatable, Sendable {
    public let temperaments: [Temperament]
    public let breeds: [Breed]
    public let stageDefaults: [LifeStage: String]

    /// 성격이 하나도 없으면 고정 대사를 보여 줄 수 없어서 nil이에요.
    public init?(temperaments: [Temperament], breeds: [Breed], stageDefaults: [LifeStage: String]) {
        guard !temperaments.isEmpty else { return nil }
        self.temperaments = temperaments
        self.breeds = breeds
        self.stageDefaults = stageDefaults
    }

    public func temperament(code: String?) -> Temperament? {
        temperaments.first { $0.code == code }
    }

    public func breed(code: String?) -> Breed? {
        breeds.first { $0.code == code }
    }

    public func defaultTemperament(for stage: LifeStage) -> Temperament {
        temperament(code: stageDefaults[stage]) ?? temperaments[0]
    }

    /// 고른 성격이 목록에서 빠졌으면 나이별 기본 성격으로 대신해요.
    public func temperament(for persona: PetPersona) -> Temperament {
        temperament(code: persona.temperamentCode) ?? defaultTemperament(for: persona.stage)
    }
}

public struct Temperament: Equatable, Identifiable, Sendable {
    public let code: String
    public let label: String
    public let energy: Int
    public let affection: Int
    public let courage: Int
    public let attitude: String
    public let offTopicReply: String
    public let cooldownReply: String

    public var id: String { code }

    public init(
        code: String,
        label: String,
        energy: Int,
        affection: Int,
        courage: Int,
        attitude: String,
        offTopicReply: String,
        cooldownReply: String
    ) {
        self.code = code
        self.label = label
        self.energy = energy
        self.affection = affection
        self.courage = courage
        self.attitude = attitude
        self.offTopicReply = offTopicReply
        self.cooldownReply = cooldownReply
    }

    public func value(of stat: TemperamentStat) -> Int {
        switch stat {
        case .energy: energy
        case .affection: affection
        case .courage: courage
        }
    }
}

public enum TemperamentStat: CaseIterable, Identifiable, Sendable {
    case energy, affection, courage

    public static let range = 1...5

    public var id: Self { self }

    public var label: String {
        switch self {
        case .energy: "활발함"
        case .affection: "애교"
        case .courage: "용기"
        }
    }
}

public struct Breed: Equatable, Identifiable, Sendable {
    public enum Size: String, Sendable {
        case small, medium, large
    }

    public let code: String
    public let label: String
    public let size: Size?
    /// 견종을 고르면 먼저 골라 두는 성격 코드예요.
    public let defaultTemperamentCode: String?

    public var id: String { code }

    public init(code: String, label: String, size: Size?, defaultTemperamentCode: String?) {
        self.code = code
        self.label = label
        self.size = size
        self.defaultTemperamentCode = defaultTemperamentCode
    }
}

/// 앱을 열 때 한 번에 받는 값이에요. 페르소나가 없어도 온보딩에 목록이 필요해서 catalog는 항상 있어요.
public struct PersonaSnapshot: Equatable, Sendable {
    public var persona: PetPersona?
    public var catalog: PersonaCatalog

    public init(persona: PetPersona?, catalog: PersonaCatalog) {
        self.persona = persona
        self.catalog = catalog
    }
}
