import SwiftUI

struct ContentView: View {
    @Binding var persona: PetPersona
    @Binding var mood: PetMood?
    var onPersonaMissing: () -> Void = {}
    @State private var messages: [ChatMessage] = []
    @State private var input = ""
    @State private var isSending = false
    @State private var errorText: String?
    @State private var isEditingProfile = false
    @State private var isShowingGuardTest = false
    @State private var situation: ChatSituation?

    private let client = PetChatClient()

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("🐶 \(persona.safeName) · \(persona.ageDescription)")
                        .font(.headline)
                    Text("\(persona.stage.label) · \(persona.effectiveTemperament.label)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()

                Button("프로필 편집", systemImage: "pencil") { isEditingProfile = true }
                    .labelStyle(.iconOnly)
                    .disabled(isSending)
                Button("새 대화", systemImage: "arrow.counterclockwise", action: resetConversation)
                    .labelStyle(.iconOnly)
                    .disabled(isSending || messages.isEmpty)
                #if DEBUG
                Button("입력 검사 테스트", systemImage: "checklist") { isShowingGuardTest = true }
                    .labelStyle(.iconOnly)
                #endif
            }
            .padding([.horizontal, .top])

            MoodGauge(mood: mood)
                .padding(.horizontal)
                .padding(.top, 10)

            Divider()
                .padding(.top)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 20) {
                        if messages.isEmpty {
                            Text("🐶\n\(persona.safeName)에게 말을 걸어 보세요")
                                .multilineTextAlignment(.center)
                                .foregroundStyle(.secondary)
                                .padding(.top, 40)
                        }
                        ForEach(messages) { message in
                            MessageBubble(message: message)
                                .id(message.id)
                        }
                        if isSending {
                            ProgressView()
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding()
                }
                .onChange(of: messages.count) {
                    if let last = messages.last {
                        withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                    }
                }
            }

            if let errorText {
                Text(errorText)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .padding(.horizontal)
            }

            HStack {
                TextField("\(persona.safeName)에게 말 걸기", text: $input)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(send)
                Button("보내기", action: send)
                    .disabled(isSending || input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding()
        }
        .onChange(of: persona) {
            resetConversation()
        }
        .sheet(isPresented: $isEditingProfile) {
            ProfileEditor(persona: $persona)
        }
        .sheet(isPresented: $isShowingGuardTest) {
            GuardTestView(persona: persona, mood: $mood)
        }
    }

    private func resetConversation() {
        // 첫 메시지를 입력하는 동안 방금 대화의 요약이 끝나도록 미리 요청. 실패하면 첫 메시지에서 서버가 다시 요약
        if !messages.isEmpty {
            Task { try? await client.summarizeConversations() }
        }
        messages = []
        errorText = nil
        situation = nil
    }

    private func send() {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isSending else { return }

        input = ""
        errorText = nil

        let userMessage = ChatMessage(role: .user, text: text)
        let history = messages.filter { !$0.isBlocked }
        messages.append(userMessage)
        let persona = persona
        let situation = situation ?? ChatSituation(now: .now, lastChatAt: ChatActivity.lastChatAt)
        self.situation = situation
        ChatActivity.lastChatAt = .now

        isSending = true
        Task {
            defer { isSending = false }
            do {
                let outcome = try await client.send(
                    text,
                    history: history,
                    situation: situation
                )

                switch outcome {
                case .reply(let reply, let watched, let newMood):
                    if let newMood {
                        mood = PetMood(value: newMood, absenceDelta: 0)
                    }
                    messages.append(ChatMessage(
                        role: .assistant,
                        segments: reply.segments,
                        apiContent: reply.content,
                        usage: "입력 \(reply.inputTokens) · 출력 \(reply.outputTokens) 토큰" + (watched ? " · 출력 검사함" : "")
                    ))
                case .deflected(let segments):
                    markBlocked(userMessage)
                    messages.append(ChatMessage(
                        role: .assistant,
                        segments: segments,
                        apiContent: .string(segments.map(\.text).joined(separator: "\n")),
                        usage: "주제 밖 질문이라 모르는 척 답하도록 했어요",
                        isBlocked: true
                    ))
                case .offTopicFallback(let leaked):
                    markBlocked(userMessage)
                    appendFixedReply(
                        persona.offTopicReply,
                        usage: leaked
                            ? "주제 밖 질문 · 답변에 요청한 정보가 섞여서 기본 문구로 바꿨어요"
                            : "주제 밖 질문 · 답변 생성에 실패해서 기본 문구를 보여 줘요"
                    )
                case .leakFallback:
                    markBlocked(userMessage)
                    appendFixedReply(persona.offTopicReply, usage: "답변에 요청한 정보가 섞여서 기본 문구로 바꿨어요")
                case .needsPersona:
                    messages.removeAll { $0.id == userMessage.id }
                    onPersonaMissing()
                case .cooldown(let seconds):
                    markBlocked(userMessage)
                    appendFixedReply(
                        persona.cooldownReply,
                        usage: "막힌 메시지가 많아서 \(max(1, Int((Double(seconds) / 60).rounded(.up))))분 동안 답하지 않아요"
                    )
                }
            } catch {
                messages.removeAll { $0.id == userMessage.id }
                input = text
                errorText = error.localizedDescription
            }
        }
    }

    private func markBlocked(_ message: ChatMessage) {
        if let index = messages.firstIndex(where: { $0.id == message.id }) {
            messages[index].isBlocked = true
        }
    }

    private func appendFixedReply(_ text: String, usage: String) {
        messages.append(ChatMessage(role: .assistant, text: text, usage: usage, isBlocked: true))
    }
}

private struct ProfileEditor: View {
    @Binding var persona: PetPersona
    @State private var draft: PetPersona
    @State private var isSaving = false
    @State private var saveError: String?
    @Environment(\.dismiss) private var dismiss

    init(persona: Binding<PetPersona>) {
        _persona = persona
        _draft = State(initialValue: persona.wrappedValue)
    }

    private var trimmedName: String {
        draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            Form {
                if let saveError {
                    Text(saveError)
                        .foregroundStyle(.red)
                }
                Section("프로필") {
                    PersonaNameField(name: $draft.name)
                    PersonaAgeFields(persona: $draft)
                }
                Section("좋아하는 것") {
                    ChoiceChips(selection: $draft.favorites)
                }
                Section("무서워하는 것") {
                    ChoiceChips(selection: $draft.fears)
                }
                Section {
                    Picker("성격", selection: $draft.temperament) {
                        Text("나이에 맞게 (\(draft.stage.defaultTemperament.label))").tag(Temperament?.none)
                        ForEach(Temperament.allCases) { temperament in
                            Text(temperament.label).tag(Optional(temperament))
                        }
                    }
                    Picker("나를 부르는 호칭", selection: $draft.address) {
                        Text("부르지 않음").tag(Address?.none)
                        ForEach(Address.allCases) { address in
                            Text(address.label).tag(Optional(address))
                        }
                    }
                } footer: {
                    Text(draft.effectiveTemperament.attitude)
                }
            }
            .navigationTitle("🐶 \(draft.safeName)")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView()
                    } else {
                        Button("완료", action: save)
                            .disabled(trimmedName.isEmpty)
                    }
                }
            }
        }
    }

    private func save() {
        draft.name = trimmedName
        saveError = nil
        isSaving = true
        Task {
            defer { isSaving = false }
            do {
                persona = try await PersonaStore.save(draft)
                dismiss()
            } catch {
                saveError = "저장하지 못했어요. 잠시 후 다시 시도해 주세요."
            }
        }
    }
}

private struct MessageBubble: View {
    let message: ChatMessage

    private var isUser: Bool { message.role == .user }

    private var lastDialogueID: ReplySegment.ID? {
        message.segments.last { $0.kind == .dialogue }?.id
    }

    var body: some View {
        VStack(alignment: isUser ? .trailing : .leading, spacing: 4) {
            VStack(alignment: isUser ? .trailing : .leading, spacing: 12) {
                ForEach(message.segments) { segment in
                    switch segment.kind {
                    case .dialogue:
                        dialogue(segment.text, hasTail: segment.id == lastDialogueID)
                    case .narration:
                        Text(segment.text)
                            .font(.subheadline)
                            .italic()
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 4 + BubbleShape.tailWidth)
                    }
                }
            }
            if let usage = message.usage {
                Text(usage)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: isUser ? .trailing : .leading)
    }

    private func dialogue(_ text: String, hasTail: Bool) -> some View {
        let tailSide: Edge.Set = isUser ? .trailing : .leading
        let tailWidth = BubbleShape.tailWidth
        return Text(text)
            .foregroundStyle(isUser ? Brand.onPrimary : .primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .padding(tailSide, hasTail ? tailWidth : 0)
            .background(
                BubbleShape(tail: hasTail ? (isUser ? .bottomTrailing : .bottomLeading) : .none)
                    .fill(isUser ? Brand.primary : Brand.surface)
            )
            .padding(tailSide, hasTail ? 0 : tailWidth)
    }
}

#Preview {
    ContentView(persona: .constant(.default), mood: .constant(PetMood(value: 63, absenceDelta: 0)))
}
