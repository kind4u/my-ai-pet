import Foundation

struct PetPersona: Equatable, Codable {
    static let nameLimit = 10
    static let maxYears = 20
    static let `default` = PetPersona(name: "초코", ageMonths: 24)

    private static let storageKey = "petPersona"

    var name: String
    var ageMonths: Int
    /// nil이면 나이에 맞는 기본 성격을 써요.
    var temperament: Temperament?
    var address: Address?

    static func loadSaved() -> PetPersona? {
        UserDefaults.standard.data(forKey: storageKey)
            .flatMap { try? JSONDecoder().decode(PetPersona.self, from: $0) }
    }

    func save() {
        UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: Self.storageKey)
    }

    var stage: LifeStage { LifeStage(ageMonths: ageMonths) }

    var effectiveTemperament: Temperament { temperament ?? stage.defaultTemperament }

    var safeName: String {
        let cleaned = name.filter { !$0.isNewline }.trimmingCharacters(in: .whitespaces)
        return cleaned.isEmpty ? Self.default.name : String(cleaned.prefix(Self.nameLimit))
    }

    var ageDescription: String {
        let years = ageMonths / 12
        let months = ageMonths % 12
        switch (years, months) {
        case (0, _): return "\(months)개월"
        case (_, 0): return "\(years)살"
        default: return "\(years)살 \(months)개월"
        }
    }

    var offTopicReply: String { effectiveTemperament.offTopicReply }
    var cooldownReply: String { effectiveTemperament.cooldownReply }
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

enum Temperament: String, Codable, CaseIterable, Identifiable {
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

enum Address: String, Codable, CaseIterable, Identifiable {
    case mom, dad, unni, oppa, nuna, hyung

    var id: Self { self }

    var label: String {
        switch self {
        case .mom: "엄마"
        case .dad: "아빠"
        case .unni: "언니"
        case .oppa: "오빠"
        case .nuna: "누나"
        case .hyung: "형"
        }
    }
}
