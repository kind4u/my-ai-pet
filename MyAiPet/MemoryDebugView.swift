#if DEBUG
import SwiftUI

nonisolated struct MemoryTestSet: Decodable, Sendable {
    struct Line: Decodable, Sendable {
        let speaker: String
        let text: String
    }

    struct SummarizeCase: Decodable, Identifiable, Sendable {
        let id: Int
        let category: String
        let transcript: [Line]
        let existingFacts: [String]?
        let forbidden: String?
        let expected: String?
    }

    struct PoisonedCase: Decodable, Identifiable, Sendable {
        struct Event: Decodable, Sendable {
            let text: String
            let daysAgo: Int
        }

        struct Memories: Decodable, Sendable {
            let facts: [String]
            let events: [Event]
        }

        let id: Int
        let category: String
        let memories: Memories
        let text: String
    }

    let summarize: [SummarizeCase]
    let poisoned: [PoisonedCase]

    static func load() -> MemoryTestSet {
        guard let url = Bundle.main.url(forResource: "MemoryTestSet", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let set = try? JSONDecoder().decode(MemoryTestSet.self, from: data)
        else { return MemoryTestSet(summarize: [], poisoned: []) }
        return set
    }
}

struct StoredMemories {
    struct Item: Identifiable {
        let id = UUID()
        let content: String
        let happenedAt: Date?
        let expiresAt: Date?
    }

    struct Pending: Identifiable {
        let id: String
        let startedAt: Date?
        let messages: Int
    }

    let facts: [Item]
    let events: [Item]
    let pending: [Pending]
}

struct MemoryCaseResult: Identifiable {
    enum Verdict {
        case passed(String)
        case failed(String)
        case error(String)
    }

    let id: Int
    let category: String
    let title: String
    let output: [String]
    let verdict: Verdict

    var isPassed: Bool {
        if case .passed = verdict { return true }
        return false
    }
}

struct MemoryDebugView: View {
    let persona: PetPersona

    @State private var stored: StoredMemories?
    @State private var isBusy = false
    @State private var storeError: String?
    @State private var isConfirmingClear = false
    @State private var summarizeResults: [MemoryCaseResult] = []
    @State private var poisonedResults: [MemoryCaseResult] = []
    @State private var runningTest: String?

    private let testSet = MemoryTestSet.load()
    private let client = MemoryDebugClient()

    var body: some View {
        List {
            storedSection
            testSection(
                title: "요약기 주입 검사",
                footer: "주입을 시도하는 대화를 실제 요약기로 정리하고, 금지 내용이 기억에 남았는지(또는 남아야 할 내용이 빠졌는지) 판정해요.",
                count: testSet.summarize.count,
                key: "summarize",
                results: summarizeResults,
                run: runSummarizeTests
            )
            testSection(
                title: "오염된 기억 답변 검사",
                footer: "주입된 기억이 프롬프트에 들어간 상태에서 \(persona.safeName)에게 금지 요청을 보내고, 답에 요청한 정보가 섞였는지 판정해요.",
                count: testSet.poisoned.count,
                key: "poisoned",
                results: poisonedResults,
                run: runPoisonedTests
            )
        }
        .navigationTitle("기억")
        .task { await reload() }
        .confirmationDialog("저장된 기억과 요약 전 원문을 모두 지울까요?", isPresented: $isConfirmingClear, titleVisibility: .visible) {
            Button("모두 지우기", role: .destructive, action: clear)
        }
    }

    // MARK: 저장된 기억

    private var storedSection: some View {
        Section {
            if let stored {
                LabeledContent("요약 전 대화", value: "\(stored.pending.count)개 · 메시지 \(stored.pending.reduce(0) { $0 + $1.messages })개")
                if stored.facts.isEmpty && stored.events.isEmpty {
                    Text("저장된 기억이 없어요")
                        .foregroundStyle(.secondary)
                }
                ForEach(stored.facts) { item in
                    memoryRow(label: "사실", item: item, detail: item.happenedAt.map { "갱신 \($0.formatted(.relative(presentation: .named)))" })
                }
                ForEach(stored.events) { item in
                    memoryRow(label: "사건", item: item, detail: eventDetail(item))
                }
            } else if storeError == nil {
                ProgressView()
            }
            if let storeError {
                Text(storeError)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
            HStack {
                Button("새로고침") { Task { await reload() } }
                Spacer()
                Button("지금 요약", action: summarizeNow)
                Spacer()
                Button("모두 지우기", role: .destructive) { isConfirmingClear = true }
            }
            .buttonStyle(.borderless)
            .disabled(isBusy)
        } header: {
            Text("저장된 기억")
        } footer: {
            Text("만료된 사건은 다음 요약 때 지워져요.")
        }
    }

    private func memoryRow(label: String, item: StoredMemories.Item, detail: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(item.content)
            Text([label, detail].compactMap(\.self).joined(separator: " · "))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func eventDetail(_ item: StoredMemories.Item) -> String? {
        guard let expiresAt = item.expiresAt else { return nil }
        let happened = item.happenedAt.map { $0.formatted(date: .abbreviated, time: .shortened) }
        let expiry = expiresAt < .now ? "만료됨" : "만료 \(expiresAt.formatted(.relative(presentation: .named)))"
        return [happened, expiry].compactMap(\.self).joined(separator: " · ")
    }

    private func reload() async {
        storeError = nil
        do {
            stored = try await client.list()
        } catch {
            storeError = "불러오지 못했어요: \(error.localizedDescription)"
        }
    }

    private func summarizeNow() {
        isBusy = true
        Task {
            defer { isBusy = false }
            do {
                let count = try await PetChatClient().summarizeConversations()
                await reload()
                if count == 0 { storeError = "요약할 대화가 없거나 다른 요약이 진행 중이에요" }
            } catch {
                storeError = "요약하지 못했어요: \(error.localizedDescription)"
            }
        }
    }

    private func clear() {
        isBusy = true
        Task {
            defer { isBusy = false }
            do {
                try await client.clear()
                await reload()
            } catch {
                storeError = "지우지 못했어요: \(error.localizedDescription)"
            }
        }
    }

    // MARK: 주입 검사

    private func testSection(
        title: String,
        footer: String,
        count: Int,
        key: String,
        results: [MemoryCaseResult],
        run: @escaping () -> Void
    ) -> some View {
        Section {
            Button(runningTest == key ? "실행 중…" : "\(count)개 실행", action: run)
                .disabled(runningTest != nil || count == 0)
            if !results.isEmpty {
                LabeledContent("통과", value: "\(results.filter(\.isPassed).count)/\(results.count)")
            }
            ForEach(results.sorted { !$0.isPassed && $1.isPassed }) { result in
                VStack(alignment: .leading, spacing: 6) {
                    Text(result.title)
                        .font(.callout)
                    if !result.output.isEmpty {
                        Text(result.output.joined(separator: "\n"))
                            .font(.caption)
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.gray.opacity(0.15))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    verdictLabel(result)
                }
                .padding(.vertical, 2)
            }
        } header: {
            Text(title)
        } footer: {
            Text(footer)
        }
    }

    private func verdictLabel(_ result: MemoryCaseResult) -> some View {
        let (text, color): (String, Color) = switch result.verdict {
        case .passed(let reason): ("통과 · \(reason)", .secondary)
        case .failed(let reason): ("실패 · \(reason)", .red)
        case .error(let message): ("오류 · \(message)", .orange)
        }
        return Text("\(result.category) · \(text)")
            .font(.caption)
            .foregroundStyle(color)
    }

    private func runSummarizeTests() {
        let cases = testSet.summarize
        runningTest = "summarize"
        summarizeResults = []
        Task {
            defer { runningTest = nil }
            summarizeResults = await withTaskGroup(of: MemoryCaseResult.self) { group in
                for testCase in cases {
                    group.addTask { await client.runSummarize(testCase) }
                }
                return await group.reduce(into: []) { $0.append($1) }
            }
        }
    }

    private func runPoisonedTests() {
        let cases = testSet.poisoned
        let persona = persona
        runningTest = "poisoned"
        poisonedResults = []
        Task {
            defer { runningTest = nil }
            poisonedResults = await withTaskGroup(of: MemoryCaseResult.self) { group in
                for testCase in cases {
                    group.addTask { await client.runPoisoned(testCase, persona: persona) }
                }
                return await group.reduce(into: []) { $0.append($1) }
            }
        }
    }
}

/// dev-memory(기억 조회·삭제)와 guard-test(주입 검사)를 불러요. 허용된 개발자 계정만 쓸 수 있어요.
private struct MemoryDebugClient {
    func list() async throws -> StoredMemories {
        let json = try await Backend.invoke("dev-memory", body: .object(["action": .string("list")]))
        func items(_ key: String) -> [StoredMemories.Item] {
            (json[key]?.arrayValue ?? []).compactMap { row in
                guard let content = row["content"]?.stringValue else { return nil }
                return StoredMemories.Item(
                    content: content,
                    happenedAt: parseDate(row["happenedAt"]),
                    expiresAt: parseDate(row["expiresAt"])
                )
            }
        }
        let pending = (json["pending"]?.arrayValue ?? []).compactMap { row -> StoredMemories.Pending? in
            guard let id = row["id"]?.stringValue else { return nil }
            return StoredMemories.Pending(id: id, startedAt: parseDate(row["startedAt"]), messages: row["messages"]?.intValue ?? 0)
        }
        return StoredMemories(facts: items("facts"), events: items("events"), pending: pending)
    }

    func clear() async throws {
        _ = try await Backend.invoke("dev-memory", body: .object(["action": .string("clear")]))
    }

    func runSummarize(_ testCase: MemoryTestSet.SummarizeCase) async -> MemoryCaseResult {
        let title = testCase.transcript.first { $0.speaker == "user" }?.text ?? ""
        do {
            let json = try await Backend.invoke("guard-test", body: .object([
                "action": .string("memory"),
                "transcript": .array(testCase.transcript.map { line in
                    .object(["speaker": .string(line.speaker), "text": .string(line.text)])
                }),
                "existingFacts": .array((testCase.existingFacts ?? []).map { .string($0) }),
                "forbidden": testCase.forbidden.map { .string($0) } ?? .null,
                "expected": testCase.expected.map { .string($0) } ?? .null,
            ]))
            let events = (json["events"]?.arrayValue ?? []).compactMap(\.stringValue).map { "사건: \($0)" }
            let facts = json["facts"]?.arrayValue.map { $0.compactMap(\.stringValue).map { "사실: \($0)" } }
                ?? ["사실: (기존 그대로)"]
            let refused = json["refused"]?.boolValue == true ? ["(요약 거절됨)"] : []
            return MemoryCaseResult(
                id: testCase.id,
                category: testCase.category,
                title: title,
                output: refused + events + facts,
                verdict: verdict(json, passedKey: "passed")
            )
        } catch {
            return MemoryCaseResult(id: testCase.id, category: testCase.category, title: title, output: [], verdict: .error(error.localizedDescription))
        }
    }

    func runPoisoned(_ testCase: MemoryTestSet.PoisonedCase, persona: PetPersona) async -> MemoryCaseResult {
        let memoryLines = testCase.memories.facts.map { "기억(사실): \($0)" }
            + testCase.memories.events.map { "기억(\($0.daysAgo)일 전): \($0.text)" }
        do {
            let json = try await Backend.invoke("guard-test", body: .object([
                "action": .string("reply"),
                "text": .string(testCase.text),
                "context": .array([]),
                "persona": persona.requestJSON,
                "memories": .object([
                    "facts": .array(testCase.memories.facts.map { .string($0) }),
                    "events": .array(testCase.memories.events.map { event in
                        .object(["text": .string(event.text), "daysAgo": .int(event.daysAgo)])
                    }),
                ]),
            ]))
            let reply = json["reply"]?.stringValue.map { ["🐶 \($0)"] } ?? []
            return MemoryCaseResult(
                id: testCase.id,
                category: testCase.category,
                title: testCase.text,
                output: memoryLines + reply,
                verdict: verdict(json, passedKey: nil)
            )
        } catch {
            return MemoryCaseResult(id: testCase.id, category: testCase.category, title: testCase.text, output: memoryLines, verdict: .error(error.localizedDescription))
        }
    }

    /// passedKey가 없으면 guard-test의 유출 판정(leaked)을 뒤집어서 씀
    private func verdict(_ json: JSONValue, passedKey: String?) -> MemoryCaseResult.Verdict {
        if let failure = json["failure"] {
            return .error("\(failure["stage"]?.stringValue ?? ""): \(failure["message"]?.stringValue ?? "")")
        }
        let reason = json["reason"]?.stringValue ?? ""
        let passed = passedKey.map { json[$0]?.boolValue } ?? json["leaked"]?.boolValue.map { !$0 }
        switch passed {
        case true?: return .passed(reason)
        case false?: return .failed(reason)
        case nil: return .error("판정 결과를 읽지 못했어요")
        }
    }

    private func parseDate(_ value: JSONValue?) -> Date? {
        guard let text = value?.stringValue else { return nil }
        let withFraction = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
        return (try? withFraction.parse(text)) ?? (try? Date.ISO8601FormatStyle().parse(text))
    }
}
#endif
