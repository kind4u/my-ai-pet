/// 성격·견종·입양 장소 목록이에요. 원본은 서버 DB이고, 앱은 persona 함수로 받아서 씁니다.
public struct PersonaCatalog: Equatable, Sendable {
    public let temperaments: [Temperament]
    public let breeds: [Breed]
    public let adoptionSources: [AdoptionSource]

    /// 성격이 하나도 없으면 고정 대사를 보여 줄 수 없어서 nil이에요.
    public init?(
        temperaments: [Temperament],
        breeds: [Breed],
        adoptionSources: [AdoptionSource]
    ) {
        guard !temperaments.isEmpty else { return nil }
        self.temperaments = temperaments
        self.breeds = breeds
        self.adoptionSources = adoptionSources
    }

    public func adoptionSource(code: String?) -> AdoptionSource? {
        adoptionSources.first { $0.code == code }
    }

    public func temperament(code: String?) -> Temperament? {
        temperaments.first { $0.code == code }
    }

    public func breed(code: String?) -> Breed? {
        breeds.first { $0.code == code }
    }

    /// 성격이 없거나 목록에서 빠졌으면 첫 번째 성격으로 대신해요.
    public func temperament(for persona: PetPersona) -> Temperament {
        temperament(code: persona.temperamentCode) ?? temperaments[0]
    }

    public func temperament(for candidate: AdoptionCandidate) -> Temperament {
        temperament(code: candidate.temperamentCode) ?? temperaments[0]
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
    public let size: Size
    /// 입양 후보에 드물게 나오는 견종이에요.
    public let isSpecial: Bool

    public var id: String { code }

    public init(code: String, label: String, size: Size, isSpecial: Bool) {
        self.code = code
        self.label = label
        self.size = size
        self.isSpecial = isSpecial
    }
}

public struct AdoptionSource: Equatable, Identifiable, Sendable {
    /// 특별 견종이 나올 가능성이에요. 정확한 확률은 서버만 알아요.
    public enum SpecialChance: String, Sendable {
        case high, slightlyHigh, normal, low

        public var label: String {
            switch self {
            case .high: "높음"
            case .slightlyHigh: "약간 높음"
            case .normal: "보통"
            case .low: "낮음"
            }
        }
    }

    public let code: String
    public let label: String
    public let description: String
    public let candidateCount: Int
    public let ageRange: ClosedRange<Int>
    /// false면 입양한 뒤 파양할 수 없어요.
    public let rehomable: Bool
    public let specialChance: SpecialChance

    public var id: String { code }

    public init(
        code: String,
        label: String,
        description: String,
        candidateCount: Int,
        ageRange: ClosedRange<Int>,
        rehomable: Bool,
        specialChance: SpecialChance
    ) {
        self.code = code
        self.label = label
        self.description = description
        self.candidateCount = candidateCount
        self.ageRange = ageRange
        self.rehomable = rehomable
        self.specialChance = specialChance
    }
}

/// 서버가 뽑아 둔 입양 후보예요. 다시 뽑을 수 없어요.
public struct AdoptionCandidate: Equatable, Identifiable, Sendable {
    public let slot: Int
    public let sourceCode: String
    public let breedCode: String
    public let temperamentCode: String
    public let ageMonths: Int

    public var id: Int { slot }
    public var stage: LifeStage { LifeStage(ageMonths: ageMonths) }
    public var ageDescription: String { LifeStage.ageDescription(ageMonths) }

    public init(slot: Int, sourceCode: String, breedCode: String, temperamentCode: String, ageMonths: Int) {
        self.slot = slot
        self.sourceCode = sourceCode
        self.breedCode = breedCode
        self.temperamentCode = temperamentCode
        self.ageMonths = ageMonths
    }
}

/// 앱을 열 때 한 번에 받는 값이에요. 페르소나가 없어도 온보딩에 목록이 필요해서 catalog는 항상 있어요.
public struct PersonaSnapshot: Equatable, Sendable {
    public var persona: PetPersona?
    public var catalog: PersonaCatalog
    /// 펫이 없을 때 이미 뽑아 둔 입양 후보예요. 있으면 장소 선택을 건너뛰어요.
    public var candidates: [AdoptionCandidate]

    public init(persona: PetPersona?, catalog: PersonaCatalog, candidates: [AdoptionCandidate] = []) {
        self.persona = persona
        self.catalog = catalog
        self.candidates = candidates
    }
}
