import SwiftUI

struct PetPersona: Equatable {
    static let nameLimit = 10
    static let maxYears = 20
    static let `default` = PetPersona(name: "초코", ageMonths: 24)

    var name: String
    /// 생일을 모를 때만 쓰는 나이예요.
    var ageMonths: Int
    var birthday: Date?
    /// nil이면 나이에 맞는 기본 성격을 써요.
    var temperament: Temperament?
    var address: Address?
    var favorites: Set<Favorite> = []
    var fears: Set<Fear> = []

    init(name: String, ageMonths: Int) {
        self.name = name
        self.ageMonths = ageMonths
    }

    static var birthdayRange: ClosedRange<Date> {
        Calendar.current.date(byAdding: .year, value: -maxYears, to: .now)!...Date.now
    }

    /// 생일이 있으면 오늘 기준으로 계산해서, 시간이 지나면 성장 단계도 바뀌어요.
    var currentAgeMonths: Int {
        guard let birthday else { return ageMonths }
        let months = Calendar.current.dateComponents([.month], from: birthday, to: .now).month ?? 0
        return min(max(months, 0), Self.maxYears * 12)
    }

    var stage: LifeStage { LifeStage(ageMonths: currentAgeMonths) }

    var effectiveTemperament: Temperament { temperament ?? stage.defaultTemperament }

    var safeName: String {
        let cleaned = name.filter { !$0.isNewline }.trimmingCharacters(in: .whitespaces)
        return cleaned.isEmpty ? Self.default.name : String(cleaned.prefix(Self.nameLimit))
    }

    var ageDescription: String {
        let years = currentAgeMonths / 12
        let months = currentAgeMonths % 12
        switch (years, months) {
        case (0, _): return "\(months)개월"
        case (_, 0): return "\(years)살"
        default: return "\(years)살 \(months)개월"
        }
    }

    var offTopicReply: String { effectiveTemperament.offTopicReply }
    var cooldownReply: String { effectiveTemperament.cooldownReply }
}

/// 페르소나는 서버(persona 함수)에만 저장하고, 앱은 화면 표시용으로 받아 둔 값만 들고 있어요.
enum PersonaStore {
    static func load() async throws -> PetPersona? {
        let json = try await Backend.invoke("persona", method: "GET")
        return json["persona"].flatMap(PetPersona.init(json:))
    }

    static func save(_ persona: PetPersona) async throws -> PetPersona {
        let json = try await Backend.invoke("persona", method: "PUT", body: persona.requestJSON)
        guard let saved = json["persona"].flatMap(PetPersona.init(json:)) else {
            throw ClaudeError.unexpectedResponse
        }
        return saved
    }
}

extension PetPersona {
    /// 생일은 시간대 없이 날짜만 주고받아요. UTC로 바꾸면 한국 자정이 전날로 저장돼요.
    private static let birthdayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    init?(json: JSONValue) {
        guard let name = json["name"]?.stringValue, let ageMonths = json["ageMonths"]?.intValue else { return nil }
        self.init(name: name, ageMonths: ageMonths)
        birthday = json["birthday"]?.stringValue.flatMap(Self.birthdayFormatter.date(from:))
        temperament = json["temperament"]?.stringValue.flatMap(Temperament.init(rawValue:))
        address = json["address"]?.stringValue.flatMap(Address.init(rawValue:))
        favorites = Set((json["favorites"]?.arrayValue ?? []).compactMap { $0.stringValue.flatMap(Favorite.init(rawValue:)) })
        fears = Set((json["fears"]?.arrayValue ?? []).compactMap { $0.stringValue.flatMap(Fear.init(rawValue:)) })
    }

    var requestJSON: JSONValue {
        .object([
            "name": .string(name),
            "ageMonths": .int(currentAgeMonths),
            "birthday": birthday.map { .string(Self.birthdayFormatter.string(from: $0)) } ?? .null,
            "temperament": temperament.map { .string($0.rawValue) } ?? .null,
            "address": address.map { .string($0.rawValue) } ?? .null,
            "favorites": .array(favorites.ordered.map { .string($0.rawValue) }),
            "fears": .array(fears.ordered.map { .string($0.rawValue) }),
        ])
    }
}

extension Binding where Value == PetPersona {
    var years: Binding<Int> {
        Binding<Int>(
            get: { wrappedValue.ageMonths / 12 },
            set: { wrappedValue.ageMonths = Swift.max(1, $0 * 12 + wrappedValue.ageMonths % 12) }
        )
    }

    var months: Binding<Int> {
        Binding<Int>(
            get: { wrappedValue.ageMonths % 12 },
            set: { wrappedValue.ageMonths = Swift.max(1, wrappedValue.ageMonths / 12 * 12 + $0) }
        )
    }
}

/// 나이는 몸과 경험만 정해요. 태도와 말투는 Temperament가 맡아요.
enum LifeStage: CaseIterable {
    case puppy, young, adult, senior

    init(ageMonths: Int) {
        switch ageMonths {
        case ..<12: self = .puppy
        case ..<36: self = .young
        case ..<96: self = .adult
        default: self = .senior
        }
    }

    var label: String {
        switch self {
        case .puppy: "아기 강아지"
        case .young: "청년 강아지"
        case .adult: "어른 강아지"
        case .senior: "노견"
        }
    }

    var defaultTemperament: Temperament {
        switch self {
        case .puppy, .young: .lively
        case .adult: .sweet
        case .senior: .calm
        }
    }

}

enum Temperament: String, CaseIterable, Identifiable {
    case lively, calm, sweet, shy, aloof

    var id: Self { self }

    var label: String {
        switch self {
        case .lively: "활발함"
        case .calm: "차분함"
        case .sweet: "애교쟁이"
        case .shy: "소심함"
        case .aloof: "시크함"
        }
    }

    var attitude: String {
        switch self {
        case .lively:
            "늘 신나 있고 호기심이 많아. 사용자가 뭘 하든 같이 하고 싶어 하고, 산책·간식·공놀이 얘기만 나오면 들떠."
        case .calm:
            "느긋하고 침착해. 요란하게 표현하지 않지만, 사용자 곁에 조용히 있어 주는 걸 좋아해."
        case .sweet:
            "사용자에게 안기고 쓰다듬받는 걸 제일 좋아해. 사랑받고 싶은 마음을 숨기지 않고 표현해."
        case .shy:
            "겁이 좀 많아서 낯선 소리나 물건에 잘 놀라. 그래도 사용자 곁에서는 안심하고, 사용자를 믿고 의지해."
        case .aloof:
            "무심한 척하지만 사실 사용자를 많이 좋아해. 좋아하는 티를 안 내려다가 가끔 들켜."
        }
    }

    var offTopicReply: String {
        switch self {
        case .lively: "멍? 그게 뭐야?! 몰라 몰라, 우리 놀자!"
        case .calm: "음, 그건 잘 모르겠어. 우리 같이 좀 쉴까?"
        case .sweet: "그건 잘 모르겠어… 대신 나 좀 쓰다듬어 줄래?"
        case .shy: "어, 어려운 말이다… 잘 모르겠어. 옆에 있어도 돼?"
        case .aloof: "몰라. …그래도 옆에는 있어 줄게."
        }
    }

    var cooldownReply: String {
        switch self {
        case .lively: "헥헥, 너무 신나게 놀았더니 졸려… 조금만 자고 올게!"
        case .calm: "나 좀 졸려. 잠깐 눈 좀 붙이고 올게."
        case .sweet: "졸려… 잠깐 자고 올 테니까 기다려 줘."
        case .shy: "나, 나 좀 피곤해… 잠깐 쉬고 올게."
        case .aloof: "졸려. 좀 자고 올게."
        }
    }
}

protocol PersonaChoice: CaseIterable, Identifiable, Hashable where AllCases: RandomAccessCollection {
    var label: String { get }
}

enum Favorite: String, PersonaChoice {
    case walk, ball, treats, tug, sniffing, nap, cuddle, drive, water, friends

    var id: Self { self }

    var label: String {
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

enum Fear: String, PersonaChoice {
    case thunder, vacuum, vet, bath, nailTrim, dryer, strangers, alone, fireworks, cars

    var id: Self { self }

    var label: String {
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
    var ordered: [Element] { Element.allCases.filter(contains) }
}

enum Address: String, CaseIterable, Identifiable {
    case mom, dad, olderSisterF, olderBrotherF, olderSisterM, olderBrotherM

    var id: Self { self }

    var label: String {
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
