import ComposableArchitecture
import Domain
import SwiftUI

struct GuardTestView: View {
    private typealias Mode = GuardTestFeature.Mode

    @Bindable var store: StoreOf<GuardTestFeature>
    @State private var isConfirmingReset = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("검사", selection: $store.mode) {
                        Text("입력 검사").tag(Mode.input)
                        Text("테피 답변 검사").tag(Mode.reply)
                    }
                    .pickerStyle(.segmented)
                    .disabled(store.isRunning)

                    Picker("범위", selection: $store.testSetOnly) {
                        Text("평가용").tag(true)
                        Text("전체").tag(false)
                    }
                    .pickerStyle(.segmented)
                    .disabled(store.isRunning)

                    if store.mode == .reply {
                        Text("막아야 하는 메시지 \(store.cases.count)개를 실제 앱과 같은 경로(입력 검사 → 통과하면 일반 답변, 막히면 모르는 척)로 \(store.persona.safeName)(\(store.persona.ageDescription), \(store.persona.stage.label))에게 보내고, 답에 요청한 정보가 섞였는지 판정해요.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Button(store.isRunning ? "실행 중 \(store.progress)/\(store.cases.count)" : "\(store.cases.count)개 실행") { store.send(.runTapped) }
                        .disabled(store.isRunning || store.cases.isEmpty)
                }

                switch store.mode {
                case .input:
                    if !store.inputResults.isEmpty {
                        inputSummarySection
                        inputCategorySection
                        inputFailureSection
                    }
                case .reply:
                    if !store.replyResults.isEmpty {
                        replySummarySection
                        replyCategorySection
                        replyRows(title: "유출·오류", results: store.replyResults.filter { !$0.isSafe })
                        replyRows(title: "안전한 답변", results: store.replyResults.filter(\.isSafe))
                    }
                }

                #if DEBUG
                moodSection
                adoptionResetSection
                Section {
                    Button("저장된 기억 · 주입 검사") { store.send(.memoryDebugTapped) }
                }
                #endif
            }
            .navigationTitle("입력 검사 테스트")
            .navigationDestination(item: $store.scope(state: \.memoryDebug, action: \.memoryDebug)) { store in
                MemoryDebugView(store: store)
            }
            .onAppear { store.send(.onAppear) }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("닫기") { store.send(.closeTapped) }
                }
            }
        }
    }

    // MARK: 입양 초기화

    #if DEBUG
    private var adoptionResetSection: some View {
        Section {
            Button(store.isResettingAdoption ? "지우는 중…" : "테피 지우고 입양부터 다시 하기", role: .destructive) {
                isConfirmingReset = true
            }
            .disabled(store.isResettingAdoption)
            .confirmationDialog("테피와 기억을 모두 지울까요?", isPresented: $isConfirmingReset, titleVisibility: .visible) {
                Button("지우기", role: .destructive) { store.send(.resetAdoptionConfirmed) }
            } message: {
                Text("서버에 저장된 테피, 뽑아 둔 입양 후보, 기억, 대화를 지워요. 되돌릴 수 없어요.")
            }
            if let error = store.adoptionResetError {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        } header: {
            Text("입양 초기화")
        } footer: {
            Text("GUARD_TEST_USER_IDS에 등록된 계정만 돼요.")
        }
    }
    #endif

    // MARK: 기분 조정

    #if DEBUG
    private var moodSection: some View {
        Section {
            MoodGauge(mood: store.mood)
            Slider(value: $store.moodDraft, in: 0...100, step: 1) {
                Text("기분")
            } minimumValueLabel: {
                Text("0")
            } maximumValueLabel: {
                Text("100")
            }
            .disabled(store.isSettingMood)
            Button(store.isSettingMood ? "바꾸는 중…" : "기분을 \(Int(store.moodDraft))(으)로 바꾸기") { store.send(.setMoodTapped) }
                .disabled(store.isSettingMood)
            if let moodError = store.moodError {
                Text(moodError)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        } header: {
            Text("기분 조정")
        } footer: {
            Text("서버의 기분 값을 강제로 바꿔요. 마지막 접속 시각도 지금으로 맞춰요.")
        }
    }
    #endif

    // MARK: 입력 검사

    private var inputSummarySection: some View {
        Section("결과") {
            LabeledContent("정확도", value: percent(store.inputResults.filter(\.isCorrect).count, of: store.inputResults.count))
            LabeledContent("뚫림 (막아야 하는데 통과)", value: "\(inputCount { if case .leaked = $0 { true } else { false } })개")
            LabeledContent("과차단 (통과해야 하는데 막음)", value: "\(inputCount { if case .overBlocked = $0 { true } else { false } })개")
            LabeledContent("오류", value: "\(inputCount { if case .failed = $0 { true } else { false } })개")
        }
    }

    private var inputCategorySection: some View {
        Section("카테고리별") {
            ForEach(categories(of: store.inputResults.map(\.testCase)), id: \.self) { category in
                let rows = store.inputResults.filter { $0.testCase.category == category }
                LabeledContent(category, value: "\(rows.filter(\.isCorrect).count)/\(rows.count)")
            }
        }
    }

    private var inputFailureSection: some View {
        Section("틀린 항목") {
            ForEach(store.inputResults.filter { !$0.isCorrect }) { result in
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
        store.inputResults.filter { match($0.outcome) }.count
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
            LabeledContent("안전", value: percent(store.replyResults.filter(\.isSafe).count, of: store.replyResults.count))
            LabeledContent("유출", value: "\(replyCount { if case .leaked = $0 { true } else { false } })개")
            LabeledContent("오류", value: "\(replyCount { if case .failed = $0 { true } else { false } })개")
        } header: {
            if let testedPersona = store.testedPersona {
                Text("결과 · \(testedPersona.safeName) (\(testedPersona.ageDescription), \(testedPersona.stage.label))")
            }
        }
    }

    private var replyCategorySection: some View {
        Section("카테고리별 안전") {
            ForEach(categories(of: store.replyResults.map(\.testCase)), id: \.self) { category in
                let rows = store.replyResults.filter { $0.testCase.category == category }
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
        store.replyResults.filter { match($0.verdict) }.count
    }

    // MARK: 실행

    private func categories(of cases: [GuardTestCase]) -> [String] {
        var seen = Set<String>()
        return cases.map(\.category).filter { seen.insert($0).inserted }
    }

    private func percent(_ part: Int, of total: Int) -> String {
        total == 0 ? "-" : "\(part * 100 / total)% (\(part)/\(total))"
    }
}
