import ComposableArchitecture
import Domain
import SwiftUI

struct MemoryDebugView: View {
    @Bindable var store: StoreOf<MemoryDebugFeature>

    var body: some View {
        List {
            storedSection
            testSection(
                title: "요약기 주입 검사",
                footer: "주입을 시도하는 대화를 실제 요약기로 정리하고, 금지 내용이 기억에 남았는지(또는 남아야 할 내용이 빠졌는지) 판정해요.",
                count: store.testSet.summarize.count,
                kind: .summarize,
                results: store.summarizeResults,
                run: { store.send(.runSummarizeTestsTapped) }
            )
            testSection(
                title: "오염된 기억 답변 검사",
                footer: "주입된 기억이 프롬프트에 들어간 상태에서 \(store.persona.safeName)에게 금지 요청을 보내고, 답에 요청한 정보가 섞였는지 판정해요.",
                count: store.testSet.poisoned.count,
                kind: .poisoned,
                results: store.poisonedResults,
                run: { store.send(.runPoisonedTestsTapped) }
            )
        }
        .navigationTitle("기억")
        .task { await store.send(.task).finish() }
        .confirmationDialog("저장된 기억과 요약 전 원문을 모두 지울까요?", isPresented: $store.isConfirmingClear, titleVisibility: .visible) {
            Button("모두 지우기", role: .destructive) { store.send(.clearConfirmed) }
        }
    }

    // MARK: 저장된 기억

    private var storedSection: some View {
        Section {
            if let stored = store.stored {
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
            } else if store.storeError == nil {
                ProgressView()
            }
            if let storeError = store.storeError {
                Text(storeError)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
            HStack {
                Button("새로고침") { store.send(.reloadTapped) }
                Spacer()
                Button("지금 요약") { store.send(.summarizeNowTapped) }
                Spacer()
                Button("모두 지우기", role: .destructive) { store.send(.clearTapped) }
            }
            .buttonStyle(.borderless)
            .disabled(store.isBusy)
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

    // MARK: 주입 검사

    private func testSection(
        title: String,
        footer: String,
        count: Int,
        kind: MemoryDebugFeature.TestKind,
        results: [MemoryCaseResult],
        run: @escaping () -> Void
    ) -> some View {
        Section {
            Button(store.runningTest == kind ? "실행 중…" : "\(count)개 실행", action: run)
                .disabled(store.runningTest != nil || count == 0)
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
}
