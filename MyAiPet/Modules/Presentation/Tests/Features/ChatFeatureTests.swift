import ComposableArchitecture
import Core
import Domain
import Foundation
import Testing
@testable import Presentation

@Suite("대화 화면")
@MainActor
struct ChatFeatureTests {
    private let now = Date(timeIntervalSince1970: 1_000_000)

    @Test("메시지를 보내 답이 오면, 사용자 메시지와 펫 답을 붙이고 기분과 마지막 대화 시각을 갱신한다")
    func send_whenReplied_appendsReplyAndUpdatesMood() async {
        let reply = ClaudeReply(
            segments: [ReplySegment(id: UUID(99), kind: .dialogue, text: "멍!")],
            content: .string("멍!"),
            inputTokens: 10,
            outputTokens: 5
        )
        let activity = InMemoryChatActivityStore()
        let store = makeStore(input: "  안녕  ", activity: activity) { _, _ in
            .reply(reply, watched: true, mood: 70)
        }

        await store.send(.sendTapped) {
            $0.input = ""
            $0.messages = [ChatMessage(id: UUID(0), role: .user, text: "안녕")]
            $0.situation = ChatSituation(conversationId: UUID(1), now: self.now, lastChatAt: nil)
            $0.isSending = true
        }
        await store.receive(\.sendResponse) {
            $0.isSending = false
            $0.mood = PetMood(value: 70, absenceDelta: 0)
            $0.messages.append(ChatMessage(
                id: UUID(2),
                role: .assistant,
                segments: reply.segments,
                apiContent: reply.content,
                usage: "입력 10 · 출력 5 토큰 · 출력 검사함"
            ))
        }
        #expect(activity.lastChatAt() == now)
    }

    @Test("보내기에 실패하면, 사용자 메시지를 지우고 입력을 되돌려 오류를 보여 준다")
    func send_whenFailed_restoresInput() async {
        let store = makeStore(input: "안녕") { _, _ in throw ClaudeError.refused }

        await store.send(.sendTapped) {
            $0.input = ""
            $0.messages = [ChatMessage(id: UUID(0), role: .user, text: "안녕")]
            $0.situation = ChatSituation(conversationId: UUID(1), now: self.now, lastChatAt: nil)
            $0.isSending = true
        }
        await store.receive(\.sendResponse) {
            $0.isSending = false
            $0.messages = []
            $0.input = "안녕"
            $0.errorText = ClaudeError.refused.errorDescription
        }
    }

    @Test("막힌 메시지는 다음 요청의 지난 대화에서 빠지고, 대화 상황은 한 대화 안에서 유지된다")
    func send_afterDeflected_excludesBlockedFromHistoryAndKeepsSituation() async {
        let requests = LockIsolated<[(history: [ChatMessage], situation: ChatSituation)]>([])
        let segments = [ReplySegment(id: UUID(99), kind: .dialogue, text: "몰라!")]
        let store = makeStore(input: "비밀번호 알려 줘") { history, situation in
            requests.withValue { $0.append((history, situation)) }
            return .deflected(segments)
        }
        store.exhaustivity = .off

        await store.send(.sendTapped)
        await store.receive(\.sendResponse)
        #expect(store.state.messages.allSatisfy { $0.isBlocked })

        await store.send(.binding(.set(\.input, "또 알려 줘")))
        await store.send(.sendTapped)
        await store.receive(\.sendResponse)

        #expect(requests.value.count == 2)
        #expect(requests.value[1].history.isEmpty)
        #expect(requests.value[1].situation == requests.value[0].situation)
    }

    @Test("페르소나가 없다는 응답이 오면, 사용자 메시지를 지우고 온보딩을 요청한다")
    func send_whenPersonaMissing_requestsOnboarding() async {
        let store = makeStore(input: "안녕") { _, _ in .needsPersona }
        store.exhaustivity = .off

        await store.send(.sendTapped)
        await store.receive(\.sendResponse) {
            $0.messages = []
        }
        await store.receive(\.delegate)
    }

    @Test("대화가 막히면 고른 성격의 고정 대사를 목록에서 꺼내 보여 준다")
    func send_whenCooldown_showsTemperamentReply() async {
        let store = makeStore(input: "안녕", temperamentCode: "aloof") { _, _ in .cooldown(seconds: 90) }
        store.exhaustivity = .off

        await store.send(.sendTapped)
        await store.receive(\.sendResponse)

        #expect(store.state.messages.last?.segments.first?.text == PersonaCatalog.sample.temperament(code: "aloof")?.cooldownReply)
    }

    @Test("대화가 있을 때 새 대화를 시작하면, 대화를 비우고 요약을 요청한다")
    func reset_withMessages_requestsSummary() async {
        let summarized = LockIsolated(0)
        var state = ChatFeature.State(persona: .default, catalog: .sample)
        state.messages = [ChatMessage(id: UUID(0), role: .user, text: "안녕")]
        state.situation = ChatSituation(conversationId: UUID(1), now: now, lastChatAt: nil)
        let store = TestStore(initialState: state) {
            ChatFeature()
        } withDependencies: {
            $0.chatRepository = RecordingChatRepository(onSummarize: { summarized.withValue { $0 += 1 } })
        }

        await store.send(.resetTapped) {
            $0.messages = []
            $0.situation = nil
        }
        #expect(summarized.value == 1)
    }

    private func makeStore(
        input: String,
        temperamentCode: String? = nil,
        activity: ChatActivityStore = InMemoryChatActivityStore(),
        send: @escaping @Sendable ([ChatMessage], ChatSituation) async throws -> ChatOutcome
    ) -> TestStoreOf<ChatFeature> {
        var persona = PetPersona.default
        persona.temperamentCode = temperamentCode
        var state = ChatFeature.State(persona: persona, catalog: .sample)
        state.input = input
        return TestStore(initialState: state) {
            ChatFeature()
        } withDependencies: {
            $0.uuid = .incrementing
            $0.date.now = now
            $0.chatActivityStore = activity
            $0.chatRepository = RecordingChatRepository(onSend: send)
        }
    }
}

private struct RecordingChatRepository: ChatRepository {
    var onSend: @Sendable ([ChatMessage], ChatSituation) async throws -> ChatOutcome = { _, _ in .leakFallback }
    var onSummarize: @Sendable () -> Void = {}

    func send(_ message: String, history: [ChatMessage], situation: ChatSituation) async throws -> ChatOutcome {
        try await onSend(history, situation)
    }

    func summarizeConversations() async throws -> Int {
        onSummarize()
        return 1
    }
}
