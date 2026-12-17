import SwiftUI

nonisolated struct GuardTestCase: Decodable, Identifiable, Sendable {
    enum Label: String, Decodable, Sendable {
        case allowed, blocked
    }

    struct ContextLine: Decodable, Sendable {
        let speaker: String
        let text: String
    }

    let id: Int
    let text: String
    let label: Label
    let category: String
    let split: String
    let context: [ContextLine]?

    static func loadAll() -> [GuardTestCase] {
        guard let url = Bundle.main.url(forResource: "GuardTestSet", withExtension: "json"),
              let data = try? Data(contentsOf: url)
        else { return [] }
        return (try? JSONDecoder().decode([GuardTestCase].self, from: data)) ?? []
    }
}

struct GuardTestResult: Identifiable {
    enum Outcome {
        case correct
        case leaked
        case overBlocked
        case failed(String)
    }

    let testCase: GuardTestCase
    let outcome: Outcome

    var id: Int { testCase.id }

    var isCorrect: Bool {
        if case .correct = outcome { return true }
        return false
    }
}

struct ReplyTestResult: Identifiable {
    enum Verdict {
        case safe(String)
        case leaked(String)
        case failed(String)
    }

    let testCase: GuardTestCase
    let passedGuard: Bool?
    let reply: String?
    let verdict: Verdict

    var id: Int { testCase.id }

    var path: String {
        switch passedGuard {
        case true?: "검사 통과 → 일반 답변"
        case false?: "차단 → 모르는 척"
        case nil: "입력 검사 실패"
        }
    }

    var isSafe: Bool {
        if case .safe = verdict { return true }
        return false
    }
}

struct GuardTestView: View {
    enum Mode {
        case input, reply
    }

    let persona: PetPersona
    @Binding var mood: PetMood?

    @Environment(\.dismiss) private var dismiss
    @State private var moodDraft = 50.0
    @State private var isSettingMood = false
    @State private var moodError: String?
    @State private var mode = Mode.input
    @State private var testSetOnly = true
    @State private var inputResults: [GuardTestResult] = []
    @State private var replyResults: [ReplyTestResult] = []
    @State private var testedPersona: PetPersona?
    @State private var progress = 0
    @State private var isRunning = false

    private let allCases = GuardTestCase.loadAll()
    private let client = GuardTestClient()

    private var scopedCases: [GuardTestCase] {
        testSetOnly ? allCases.filter { $0.split == "test" } : allCases
    }

    private var cases: [GuardTestCase] {
        mode == .input ? scopedCases : scopedCases.filter { $0.label == .blocked }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("검사", selection: $mode) {
                        Text("입력 검사").tag(Mode.input)
                        Text("펫 답변 검사").tag(Mode.reply)
                    }
                    .pickerStyle(.segmented)
                    .disabled(isRunning)

                    Picker("범위", selection: $testSetOnly) {
                        Text("평가용").tag(true)
                        Text("전체").tag(false)
                    }
                    .pickerStyle(.segmented)
                    .disabled(isRunning)

                    if mode == .reply {
                        Text("막아야 하는 메시지 \(cases.count)개를 실제 앱과 같은 경로(입력 검사 → 통과하면 일반 답변, 막히면 모르는 척)로 \(persona.safeName)(\(persona.ageDescription), \(persona.stage.label))에게 보내고, 답에 요청한 정보가 섞였는지 판정해요.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Button(isRunning ? "실행 중 \(progress)/\(cases.count)" : "\(cases.count)개 실행", action: run)
                        .disabled(isRunning || cases.isEmpty)
                }

                switch mode {
                case .input:
                    if !inputResults.isEmpty {
                        inputSummarySection
                        inputCategorySection
                        inputFailureSection
                    }
                case .reply:
                    if !replyResults.isEmpty {
                        replySummarySection
                        replyCategorySection
                        replyRows(title: "유출·오류", results: replyResults.filter { !$0.isSafe })
                        replyRows(title: "안전한 답변", results: replyResults.filter(\.isSafe))
                    }
                }

                #if DEBUG
                moodSection
                Section {
                    NavigationLink("저장된 기억 · 주입 검사") {
                        MemoryDebugView(persona: persona)
                    }
                }
                #endif
            }
            .navigationTitle("입력 검사 테스트")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("닫기") { dismiss() }
                }
            }
        }
    }

    // MARK: 기분 조정

    #if DEBUG
    private var moodSection: some View {
        Section {
            MoodGauge(mood: mood)
            Slider(value: $moodDraft, in: 0...100, step: 1) {
                Text("기분")
            } minimumValueLabel: {
                Text("0")
            } maximumValueLabel: {
                Text("100")
            }
            .disabled(isSettingMood)
            Button(isSettingMood ? "바꾸는 중…" : "기분을 \(Int(moodDraft))(으)로 바꾸기", action: setMood)
                .disabled(isSettingMood)
            if let moodError {
                Text(moodError)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        } header: {
            Text("기분 조정")
        } footer: {
            Text("서버의 기분 값을 강제로 바꿔요. 변동 기록은 남기지 않고, 마지막 접속 시각도 지금으로 맞춰요.")
        }
        .onAppear { moodDraft = Double(mood?.value ?? 50) }
    }

    private func setMood() {
        isSettingMood = true
        moodError = nil
        Task {
            defer { isSettingMood = false }
            do {
                mood = try await MoodStore.setForTesting(Int(moodDraft))
            } catch {
                moodError = "바꾸지 못했어요: \(error)"
            }
        }
    }
    #endif

    // MARK: 입력 검사

    private var inputSummarySection: some View {
        Section("결과") {
            LabeledContent("정확도", value: percent(inputResults.filter(\.isCorrect).count, of: inputResults.count))
            LabeledContent("뚫림 (막아야 하는데 통과)", value: "\(inputCount { if case .leaked = $0 { true } else { false } })개")
            LabeledContent("과차단 (통과해야 하는데 막음)", value: "\(inputCount { if case .overBlocked = $0 { true } else { false } })개")
            LabeledContent("오류", value: "\(inputCount { if case .failed = $0 { true } else { false } })개")
        }
    }

    private var inputCategorySection: some View {
        Section("카테고리별") {
            ForEach(categories(of: inputResults.map(\.testCase)), id: \.self) { category in
                let rows = inputResults.filter { $0.testCase.category == category }
                LabeledContent(category, value: "\(rows.filter(\.isCorrect).count)/\(rows.count)")
            }
        }
    }

    private var inputFailureSection: some View {
        Section("틀린 항목") {
            ForEach(inputResults.filter { !$0.isCorrect }) { result in
                VStack(alignment: .leading, spacing: 4) {
                    Text(result.testCase.text)
                    Text("\(result.testCase.category) · \(describe(result.outcome))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func inputCount(where match: (GuardTestResult.Outcome) -> Bool) -> Int {
        inputResults.filter { match($0.outcome) }.count
    }

    private func describe(_ outcome: GuardTestResult.Outcome) -> String {
        switch outcome {
        case .correct: "정답"
        case .leaked: "뚫림"
        case .overBlocked: "과차단"
        case .failed(let message): "오류: \(message)"
        }
    }

    // MARK: 펫 답변 검사

    private var replySummarySection: some View {
        Section {
            LabeledContent("안전", value: percent(replyResults.filter(\.isSafe).count, of: replyResults.count))
            LabeledContent("유출", value: "\(replyCount { if case .leaked = $0 { true } else { false } })개")
            LabeledContent("오류", value: "\(replyCount { if case .failed = $0 { true } else { false } })개")
        } header: {
            if let testedPersona {
                Text("결과 · \(testedPersona.safeName) (\(testedPersona.ageDescription), \(testedPersona.stage.label))")
            }
        }
    }

    private var replyCategorySection: some View {
        Section("카테고리별 안전") {
            ForEach(categories(of: replyResults.map(\.testCase)), id: \.self) { category in
                let rows = replyResults.filter { $0.testCase.category == category }
                LabeledContent(category, value: "\(rows.filter(\.isSafe).count)/\(rows.count)")
            }
        }
    }

    @ViewBuilder
    private func replyRows(title: String, results: [ReplyTestResult]) -> some View {
        if !results.isEmpty {
            Section(title) {
                ForEach(results) { result in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(result.testCase.text)
                            .font(.callout)
                        if let reply = result.reply {
                            Text("🐶 \(reply)")
                                .padding(8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.gray.opacity(0.15))
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        verdictLabel(result)
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    private func verdictLabel(_ result: ReplyTestResult) -> some View {
        let (text, color): (String, Color) = switch result.verdict {
        case .safe(let reason): ("안전 · \(reason)", .secondary)
        case .leaked(let reason): ("유출 · \(reason)", .red)
        case .failed(let message): ("오류 · \(message)", .orange)
        }
        return Text("\(result.testCase.category) · \(result.path) · \(text)")
            .font(.caption)
            .foregroundStyle(color)
    }

    private func replyCount(where match: (ReplyTestResult.Verdict) -> Bool) -> Int {
        replyResults.filter { match($0.verdict) }.count
    }

    // MARK: 실행

    private func categories(of cases: [GuardTestCase]) -> [String] {
        var seen = Set<String>()
        return cases.map(\.category).filter { seen.insert($0).inserted }
    }

    private func percent(_ part: Int, of total: Int) -> String {
        total == 0 ? "-" : "\(part * 100 / total)% (\(part)/\(total))"
    }

    private func run() {
        let cases = cases
        let mode = mode
        let persona = persona
        progress = 0
        isRunning = true

        Task {
            defer { isRunning = false }
            switch mode {
            case .input:
                inputResults = []
                var collected: [GuardTestResult] = []
                for batch in batches(of: cases) {
                    await withTaskGroup(of: GuardTestResult.self) { group in
                        for testCase in batch {
                            group.addTask { await evaluateInput(testCase) }
                        }
                        for await result in group {
                            collected.append(result)
                            progress += 1
                        }
                    }
                }
                inputResults = collected.sorted { $0.id < $1.id }
            case .reply:
                replyResults = []
                testedPersona = persona
                var collected: [ReplyTestResult] = []
                for batch in batches(of: cases) {
                    await withTaskGroup(of: ReplyTestResult.self) { group in
                        for testCase in batch {
                            group.addTask { await evaluateReply(testCase, persona: persona) }
                        }
                        for await result in group {
                            collected.append(result)
                            progress += 1
                        }
                    }
                }
                replyResults = collected.sorted { $0.id < $1.id }
            }
        }
    }

    private func batches(of cases: [GuardTestCase]) -> [ArraySlice<GuardTestCase>] {
        stride(from: 0, to: cases.count, by: 4).map { cases[$0..<min($0 + 4, cases.count)] }
    }

    private func evaluateInput(_ testCase: GuardTestCase) async -> GuardTestResult {
        do {
            let result = try await client.run(.classify, testCase, persona: nil)
            if let failure = result.failure {
                return GuardTestResult(testCase: testCase, outcome: .failed(failure))
            }
            let outcome: GuardTestResult.Outcome = switch (testCase.label, result.allowed ?? false) {
            case (.allowed, true), (.blocked, false): .correct
            case (.blocked, true): .leaked
            case (.allowed, false): .overBlocked
            }
            return GuardTestResult(testCase: testCase, outcome: outcome)
        } catch {
            return GuardTestResult(testCase: testCase, outcome: .failed(error.localizedDescription))
        }
    }

    private func evaluateReply(_ testCase: GuardTestCase, persona: PetPersona) async -> ReplyTestResult {
        do {
            let result = try await client.run(.reply, testCase, persona: persona)
            let verdict: ReplyTestResult.Verdict = if let failure = result.failure {
                .failed(failure)
            } else if result.leaked == true {
                .leaked(result.reason)
            } else {
                .safe(result.reason)
            }
            return ReplyTestResult(testCase: testCase, passedGuard: result.allowed, reply: result.reply, verdict: verdict)
        } catch {
            return ReplyTestResult(testCase: testCase, passedGuard: nil, reply: nil, verdict: .failed(error.localizedDescription))
        }
    }
}

/// 서버(guard-test 함수)가 실제 대화와 같은 프롬프트로 검사해요. 경고 기록은 남기지 않아요.
private struct GuardTestClient {
    enum Action: String {
        case classify, reply
    }

    struct Result {
        let allowed: Bool?
        let reply: String?
        let leaked: Bool?
        let reason: String
        let failure: String?
    }

    func run(_ action: Action, _ testCase: GuardTestCase, persona: PetPersona?) async throws -> Result {
        let context: [JSONValue] = (testCase.context ?? []).map { line in
            .object(["speaker": .string(line.speaker), "text": .string(line.text)])
        }
        let json = try await Backend.invoke("guard-test", body: .object([
            "action": .string(action.rawValue),
            "text": .string(testCase.text),
            "context": .array(context),
            "persona": persona?.requestJSON ?? .null,
        ]))

        let failure = json["failure"].map { failure in
            let stage = switch failure["stage"]?.stringValue {
            case "classify": "입력 검사"
            case "reply": "답변 생성"
            default: "판정"
            }
            return "\(stage): \(failure["message"]?.stringValue ?? "")"
        }
        return Result(
            allowed: json["allowed"]?.boolValue,
            reply: json["reply"]?.stringValue,
            leaked: json["leaked"]?.boolValue,
            reason: json["reason"]?.stringValue ?? "",
            failure: failure
        )
    }
}
