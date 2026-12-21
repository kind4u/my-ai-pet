import ComposableArchitecture
import Domain
import Foundation

private enum ChatRepositoryKey: DependencyKey {
    static var liveValue: ChatRepository {
        fatalError("ChatRepository must be provided via prepareDependencies at app launch.")
    }

    static var testValue: ChatRepository { UnimplementedChatRepository() }

    static var previewValue: ChatRepository { InMemoryChatRepository() }
}

private enum ChatActivityStoreKey: DependencyKey {
    static var liveValue: ChatActivityStore {
        fatalError("ChatActivityStore must be provided via prepareDependencies at app launch.")
    }

    static var testValue: ChatActivityStore { UnimplementedChatActivityStore() }

    static var previewValue: ChatActivityStore { InMemoryChatActivityStore() }
}

private enum MoodRepositoryKey: DependencyKey {
    static var liveValue: MoodRepository {
        fatalError("MoodRepository must be provided via prepareDependencies at app launch.")
    }

    static var testValue: MoodRepository { UnimplementedMoodRepository() }

    static var previewValue: MoodRepository { InMemoryMoodRepository() }
}

extension DependencyValues {
    public var chatRepository: ChatRepository {
        get { self[ChatRepositoryKey.self] }
        set { self[ChatRepositoryKey.self] = newValue }
    }

    public var chatActivityStore: ChatActivityStore {
        get { self[ChatActivityStoreKey.self] }
        set { self[ChatActivityStoreKey.self] = newValue }
    }

    public var moodRepository: MoodRepository {
        get { self[MoodRepositoryKey.self] }
        set { self[MoodRepositoryKey.self] = newValue }
    }
}

@Reducer
public struct ChatFeature: Sendable {
    @Reducer
    public enum Destination {
        case profileEditor(ProfileEditorFeature)
        case guardTest(GuardTestFeature)
        case walkCalendar(WalkCalendarFeature)
    }

    @ObservableState
    public struct State: Equatable {
        var persona: PetPersona
        let catalog: PersonaCatalog
        var mood: PetMood?
        var messages: [ChatMessage] = []
        var input = ""
        var isSending = false
        var errorText: String?
        var situation: ChatSituation?
        @Presents var destination: Destination.State?

        public init(persona: PetPersona, catalog: PersonaCatalog, mood: PetMood? = nil) {
            self.persona = persona
            self.catalog = catalog
            self.mood = mood
        }

        var temperament: Temperament { catalog.temperament(for: persona) }

        var canSend: Bool {
            !isSending && !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    public enum Action: BindableAction {
        case binding(BindingAction<State>)
        case sceneBecameActive
        case moodVisited(PetMood)
        case personaRefreshed(PetPersona)
        case sendTapped
        case sendResponse(userMessageID: UUID, text: String, Result<ChatOutcome, any Error>)
        case resetTapped
        case profileEditTapped
        case guardTestTapped
        case walkCalendarTapped
        case destination(PresentationAction<Destination.Action>)
        case delegate(Delegate)

        public enum Delegate {
            case personaMissing
        }
    }

    @Dependency(\.chatRepository) var chatRepository
    @Dependency(\.chatActivityStore) var chatActivityStore
    @Dependency(\.moodRepository) var moodRepository
    @Dependency(\.personaRepository) var personaRepository
    @Dependency(\.date.now) var now
    @Dependency(\.uuid) var uuid

    public init() {}

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding:
                return .none

            case .sceneBecameActive:
                let hasGrown = state.persona.nextGrowthAt.map { $0 <= now } ?? false
                return .merge(
                    .run { send in
                        do {
                            await send(.moodVisited(try await moodRepository.visit()))
                        } catch {
                            #if DEBUG
                            print("mood visit 실패: \(error)")
                            #endif
                        }
                    },
                    hasGrown ? .run { send in
                        if let persona = try? await personaRepository.load().persona {
                            await send(.personaRefreshed(persona))
                        }
                    } : .none
                )

            case .moodVisited(let mood):
                state.mood = mood
                return .none

            case .personaRefreshed(let persona):
                state.persona = persona
                return .none

            case .sendTapped:
                return send(&state)

            case let .sendResponse(userMessageID, text, result):
                state.isSending = false
                return handle(result, userMessageID: userMessageID, text: text, state: &state)

            case .resetTapped:
                return resetConversation(&state)

            case .profileEditTapped:
                state.destination = .profileEditor(ProfileEditorFeature.State(persona: state.persona, catalog: state.catalog))
                return .none

            case .guardTestTapped:
                state.destination = .guardTest(GuardTestFeature.State(persona: state.persona, mood: state.mood))
                return .none

            case .walkCalendarTapped:
                state.destination = .walkCalendar(WalkCalendarFeature.State())
                return .none

            case .destination(.presented(.profileEditor(.delegate(.saved(let persona))))):
                guard persona != state.persona else { return .none }
                state.persona = persona
                return resetConversation(&state)

            case .destination(.presented(.guardTest(.delegate(.moodChanged(let mood))))):
                state.mood = mood
                return .none

            case .destination(.presented(.guardTest(.delegate(.adoptionReset)))):
                state.destination = nil
                return .send(.delegate(.personaMissing))

            case .destination, .delegate:
                return .none
            }
        }
        .ifLet(\.$destination, action: \.destination)
    }

    /// 첫 메시지를 입력하는 동안 방금 대화의 요약이 끝나도록 미리 요청. 실패하면 첫 메시지에서 서버가 다시 요약
    private func resetConversation(_ state: inout State) -> Effect<Action> {
        let hadMessages = !state.messages.isEmpty
        state.messages = []
        state.errorText = nil
        state.situation = nil
        guard hadMessages else { return .none }
        return .run { _ in
            _ = try? await chatRepository.summarizeConversations()
        }
    }

    private func send(_ state: inout State) -> Effect<Action> {
        let text = state.input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !state.isSending else { return .none }

        state.input = ""
        state.errorText = nil

        let userMessage = ChatMessage(id: uuid(), role: .user, text: text)
        let history = state.messages.filter { !$0.isBlocked }
        state.messages.append(userMessage)
        let sentAt = now
        let situation = state.situation
            ?? ChatSituation(conversationId: uuid(), now: sentAt, lastChatAt: chatActivityStore.lastChatAt())
        state.situation = situation
        state.isSending = true

        return .run { send in
            chatActivityStore.setLastChatAt(sentAt)
            let result = await Result { try await chatRepository.send(text, history: history, situation: situation) }
            await send(.sendResponse(userMessageID: userMessage.id, text: text, result))
        }
    }

    private func handle(
        _ result: Result<ChatOutcome, any Error>,
        userMessageID: UUID,
        text: String,
        state: inout State
    ) -> Effect<Action> {
        let outcome: ChatOutcome
        switch result {
        case .success(let value):
            outcome = value
        case .failure(let error):
            state.messages.removeAll { $0.id == userMessageID }
            state.input = text
            state.errorText = error.localizedDescription
            return .none
        }

        func markBlocked() {
            if let index = state.messages.firstIndex(where: { $0.id == userMessageID }) {
                state.messages[index].isBlocked = true
            }
        }

        func appendFixedReply(_ text: String, usage: String) {
            state.messages.append(ChatMessage(id: uuid(), role: .assistant, text: text, usage: usage, isBlocked: true))
        }

        switch outcome {
        case .reply(let reply, let watched, let newMood):
            if let newMood {
                state.mood = PetMood(value: newMood, absenceDelta: 0)
            }
            state.messages.append(ChatMessage(
                id: uuid(),
                role: .assistant,
                segments: reply.segments,
                apiContent: reply.content,
                usage: "입력 \(reply.inputTokens) · 출력 \(reply.outputTokens) 토큰" + (watched ? " · 출력 검사함" : "")
            ))
        case .deflected(let segments):
            markBlocked()
            state.messages.append(ChatMessage(
                id: uuid(),
                role: .assistant,
                segments: segments,
                apiContent: .string(segments.map(\.text).joined(separator: "\n")),
                usage: "주제 밖 질문이라 모르는 척 답하도록 했어요",
                isBlocked: true
            ))
        case .offTopicFallback(let leaked):
            markBlocked()
            appendFixedReply(
                state.temperament.offTopicReply,
                usage: leaked
                    ? "주제 밖 질문 · 답변에 요청한 정보가 섞여서 기본 문구로 바꿨어요"
                    : "주제 밖 질문 · 답변 생성에 실패해서 기본 문구를 보여 줘요"
            )
        case .leakFallback:
            markBlocked()
            appendFixedReply(state.temperament.offTopicReply, usage: "답변에 요청한 정보가 섞여서 기본 문구로 바꿨어요")
        case .needsPersona:
            state.messages.removeAll { $0.id == userMessageID }
            return .send(.delegate(.personaMissing))
        case .cooldown(let seconds):
            markBlocked()
            appendFixedReply(
                state.temperament.cooldownReply,
                usage: "막힌 메시지가 많아서 \(max(1, Int((Double(seconds) / 60).rounded(.up))))분 동안 답하지 않아요"
            )
        }
        return .none
    }
}

extension ChatFeature.Destination.State: Equatable {}
