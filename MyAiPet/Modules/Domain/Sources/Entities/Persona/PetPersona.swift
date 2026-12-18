import Foundation

public struct PetPersona: Equatable, Sendable {
    public static let nameLimit = 10
    public static let maxYears = 20
    public static let `default` = PetPersona(name: "초코", ageMonths: 24)

    public var name: String
    /// 생일을 모를 때만 쓰는 나이예요.
    public var ageMonths: Int
    public var birthday: Date?
    /// `PersonaCatalog`의 성격 코드예요. nil이면 나이에 맞는 기본 성격을 써요.
    public var temperamentCode: String?
    public var breedCode: String?
    public var address: Address?
    public var favorites: Set<Favorite> = []
    public var fears: Set<Fear> = []

    public init(name: String, ageMonths: Int) {
        self.name = name
        self.ageMonths = ageMonths
    }

    public static var birthdayRange: ClosedRange<Date> {
        Calendar.current.date(byAdding: .year, value: -maxYears, to: .now)!...Date.now
    }

    /// 생일이 있으면 오늘 기준으로 계산해서, 시간이 지나면 성장 단계도 바뀌어요.
    public var currentAgeMonths: Int {
        guard let birthday else { return ageMonths }
        let months = Calendar.current.dateComponents([.month], from: birthday, to: .now).month ?? 0
        return min(max(months, 0), Self.maxYears * 12)
    }

    public var stage: LifeStage { LifeStage(ageMonths: currentAgeMonths) }

    public var safeName: String {
        let cleaned = name.filter { !$0.isNewline }.trimmingCharacters(in: .whitespaces)
        return cleaned.isEmpty ? Self.default.name : String(cleaned.prefix(Self.nameLimit))
    }

    public var ageDescription: String {
        let years = currentAgeMonths / 12
        let months = currentAgeMonths % 12
        switch (years, months) {
        case (0, _): return "\(months)개월"
        case (_, 0): return "\(years)살"
        default: return "\(years)살 \(months)개월"
        }
    }
}

/// 나이는 몸과 경험만 정해요. 태도와 말투는 Temperament가 맡아요.
public enum LifeStage: String, CaseIterable, Sendable {
    case puppy, young, adult, senior

    public init(ageMonths: Int) {
        switch ageMonths {
        case ..<12: self = .puppy
        case ..<36: self = .young
        case ..<96: self = .adult
        default: self = .senior
        }
    }

    public var label: String {
        switch self {
        case .puppy: "아기 강아지"
        case .young: "청년 강아지"
        case .adult: "어른 강아지"
        case .senior: "노견"
        }
    }
}

public protocol PersonaChoice: CaseIterable, Identifiable, Hashable, Sendable where AllCases: RandomAccessCollection {
    var label: String { get }
}

public enum Favorite: String, PersonaChoice {
    case walk, ball, treats, tug, sniffing, nap, cuddle, drive, water, friends

    public var id: Self { self }

    public var label: String {
        switch self {
        case .walk: "산책"
        case .ball: "공놀이"
        case .treats: "간식"
        case .tug: "터그놀이"
        case .sniffing: "냄새 맡기"
        case .nap: "낮잠"
        case .cuddle: "쓰다듬기"
        case .drive: "드라이브"
        case .water: "물놀이"
        case .friends: "강아지 친구"
        }
    }
}

public enum Fear: String, PersonaChoice {
    case thunder, vacuum, vet, bath, nailTrim, dryer, strangers, alone, fireworks, cars

    public var id: Self { self }

    public var label: String {
        switch self {
        case .thunder: "천둥"
        case .vacuum: "청소기"
        case .vet: "동물병원"
        case .bath: "목욕"
        case .nailTrim: "발톱 깎기"
        case .dryer: "드라이기"
        case .strangers: "낯선 사람"
        case .alone: "혼자 있기"
        case .fireworks: "불꽃놀이"
        case .cars: "큰 차 소리"
        }
    }
}

extension Set where Element: CaseIterable & Hashable {
    /// 고른 순서와 상관없이 목록 순서대로 보여 줘요.
    public var ordered: [Element] { Element.allCases.filter(contains) }
}

public enum Address: String, CaseIterable, Identifiable, Sendable {
    case mom, dad, olderSisterF, olderBrotherF, olderSisterM, olderBrotherM

    public var id: Self { self }

    public var label: String {
        switch self {
        case .mom: "엄마"
        case .dad: "아빠"
        case .olderSisterF: "언니"
        case .olderBrotherF: "오빠"
        case .olderSisterM: "누나"
        case .olderBrotherM: "형"
        }
    }
}
