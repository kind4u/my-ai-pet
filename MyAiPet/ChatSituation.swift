import Foundation

/// 마지막 대화 시각. 대화 시작 상황 프롬프트와 이후 알림 예약의 기준으로 써요.
enum ChatActivity {
    private static let key = "lastChatAt"

    static var lastChatAt: Date? {
        get { UserDefaults.standard.object(forKey: key) as? Date }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }
}

/// 대화를 시작한 시점의 상황. 한 대화 안에서는 고정해서 시스템 프롬프트가 바뀌지 않게 해요.
struct ChatSituation: Equatable {
    let now: Date
    let lastChatAt: Date?

    var promptText: String {
        var parts = ["지금은 \(timeOfDay)이야."]
        if let gapText { parts.append(gapText) }
        parts.append("이 상황은 대화를 시작할 때 자연스럽게 한 번 반영하고, 매번 언급하지는 마.")
        return "상황: " + parts.joined(separator: " ")
    }

    private var timeOfDay: String {
        switch Calendar.current.component(.hour, from: now) {
        case 0..<6: "새벽"
        case 6..<11: "아침"
        case 11..<17: "낮"
        case 17..<21: "저녁"
        default: "밤"
        }
    }

    private var gapText: String? {
        guard let lastChatAt else { return "사용자와 처음 이야기하는 날이야." }
        let hours = now.timeIntervalSince(lastChatAt) / 3600
        switch hours {
        case ..<3: return nil
        case ..<24: return "몇 시간 만에 사용자를 다시 만났어."
        case ..<48: return "하루 만에 사용자를 다시 만났어."
        default: return "\(Int(hours / 24))일 만에 사용자를 다시 만났어. 그동안 많이 보고 싶었어."
        }
    }
}
