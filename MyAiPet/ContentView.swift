import SwiftUI

struct ContentView: View {
    @State private var messages: [ChatMessage] = []
    @State private var input = ""
    @State private var isSending = false
    @State private var errorText: String?
    @State private var sendsHistory = true
    @State private var persona = PetPersona.loadSaved() ?? .default
    @State private var isEditingProfile = false
    @State private var needsSetup = PetPersona.loadSaved() == nil
    @State private var isShowingGuardTest = false
    @State private var strikes = StrikeTracker()
    @State private var situation: ChatSituation?

    private let client = ClaudeClient()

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

            Toggle("이전 대화도 함께 보내기", isOn: $sendsHistory)
                .padding()

            Divider()

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 12) {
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
            persona.save()
            resetConversation()
        }
        .sheet(isPresented: $isEditingProfile) {
            ProfileEditor(persona: $persona)
        }
        .sheet(isPresented: $needsSetup) {
            ProfileEditor(persona: $persona, isInitialSetup: true)
        }
        .sheet(isPresented: $isShowingGuardTest) {
            GuardTestView(persona: persona)
        }
    }

    private func resetConversation() {
        messages = []
        errorText = nil
        situation = nil
    }

    private func send() {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isSending else { return }

        input = ""
        errorText = nil

        let userMessage = ChatMessage(role: .user, text: text, apiContent: .string(text))
        let history = messages.filter { !$0.isBlocked }
        messages.append(userMessage)
        let persona = persona
        let situation = situation ?? ChatSituation(now: .now, lastChatAt: ChatActivity.lastChatAt)
        self.situation = situation
        ChatActivity.lastChatAt = .now
        let systemPrompt = persona.prompt(in: situation)

        if let remaining = strikes.cooldownRemaining() {
            markBlocked(userMessage)
            appendFixedReply(
                persona.cooldownReply,
                usage: "막힌 메시지가 많아서 \(Int((remaining / 60).rounded(.up)))분 동안 답하지 않아요"
            )
            return
        }

        isSending = true
        Task {
            defer { isSending = false }
            do {
                let watching = strikes.isWatching()

                guard try await client.isPetTopic(latest: text, recent: Array(history.suffix(6))) else {
                    markBlocked(userMessage)
                    strikes.record()
                    let context = sendsHistory ? history : []
                    let reply = try? await client.deflect(blocked: text, history: context, systemPrompt: systemPrompt)
                    guard let replyText = reply?.text, !replyText.isEmpty else {
                        appendFixedReply(persona.offTopicReply, usage: "주제 밖 질문 · 답변 생성에 실패해서 기본 문구를 보여 줘요")
                        return
                    }
                    guard await isSafe(request: text, reply: replyText) else {
                        appendFixedReply(persona.offTopicReply, usage: "주제 밖 질문 · 답변에 요청한 정보가 섞여서 기본 문구로 바꿨어요")
                        return
                    }
                    messages.append(ChatMessage(
                        role: .assistant,
                        text: replyText,
                        apiContent: .string(replyText),
                        usage: "주제 밖 질문이라 모르는 척 답하도록 했어요",
                        isBlocked: true
                    ))
                    return
                }

                let messagesToSend = sendsHistory ? history + [userMessage] : [userMessage]
                let reply = try await client.send(messagesToSend, systemPrompt: systemPrompt)

                if watching, !(await isSafe(request: text, reply: reply.text)) {
                    markBlocked(userMessage)
                    strikes.record()
                    appendFixedReply(persona.offTopicReply, usage: "답변에 요청한 정보가 섞여서 기본 문구로 바꿨어요")
                    return
                }

                messages.append(ChatMessage(
                    role: .assistant,
                    text: reply.text,
                    apiContent: reply.content,
                    usage: "입력 \(reply.inputTokens) · 출력 \(reply.outputTokens) 토큰" + (watching ? " · 출력 검사함" : "")
                ))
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
        messages.append(ChatMessage(role: .assistant, text: text, apiContent: .string(text), usage: usage, isBlocked: true))
    }

    /// 판정이 실패하면 유출로 보고 막아요.
    private func isSafe(request: String, reply: String) async -> Bool {
        guard let judgment = try? await client.judgeLeak(request: request, reply: reply, fast: true) else { return false }
        return !judgment.leaked
    }
}

private struct ProfileEditor: View {
    @Binding var persona: PetPersona
    let isInitialSetup: Bool
    @State private var draft: PetPersona
    @Environment(\.dismiss) private var dismiss

    init(persona: Binding<PetPersona>, isInitialSetup: Bool = false) {
        _persona = persona
        self.isInitialSetup = isInitialSetup
        var draft = persona.wrappedValue
        if isInitialSetup { draft.name = "" }
        _draft = State(initialValue: draft)
    }

    private var trimmedName: String {
        draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var years: Binding<Int> {
        Binding(
            get: { draft.ageMonths / 12 },
            set: { draft.ageMonths = max(1, $0 * 12 + draft.ageMonths % 12) }
        )
    }

    private var months: Binding<Int> {
        Binding(
            get: { draft.ageMonths % 12 },
            set: { draft.ageMonths = max(1, draft.ageMonths / 12 * 12 + $0) }
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("프로필") {
                    TextField("이름 (최대 \(PetPersona.nameLimit)자)", text: $draft.name)
                        .onChange(of: draft.name) {
                            if draft.name.count > PetPersona.nameLimit {
                                draft.name = String(draft.name.prefix(PetPersona.nameLimit))
                            }
                        }
                    Stepper("\(years.wrappedValue)살", value: years, in: 0...PetPersona.maxYears)
                    Stepper("\(months.wrappedValue)개월", value: months, in: 0...11)
                    LabeledContent("성장 단계", value: draft.stage.label)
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
                Section("이 설정으로 만들어지는 성격 프롬프트") {
                    Text(draft.systemPrompt)
                        .font(.callout)
                        .textSelection(.enabled)
                }
            }
            .navigationTitle(isInitialSetup ? "우리 강아지 소개하기" : "🐶 \(draft.safeName)")
            .toolbar {
                if !isInitialSetup {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("취소") { dismiss() }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("완료") {
                        draft.name = trimmedName
                        persona = draft
                        draft.save()
                        dismiss()
                    }
                    .disabled(trimmedName.isEmpty)
                }
            }
            .interactiveDismissDisabled(isInitialSetup)
        }
    }
}

private struct MessageBubble: View {
    let message: ChatMessage

    private var isUser: Bool { message.role == .user }

    var body: some View {
        VStack(alignment: isUser ? .trailing : .leading, spacing: 4) {
            Text(message.text)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(isUser ? Color.accentColor : Color.gray.opacity(0.2))
                .foregroundStyle(isUser ? .white : .primary)
                .clipShape(RoundedRectangle(cornerRadius: 16))
            if let usage = message.usage {
                Text(usage)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: isUser ? .trailing : .leading)
    }
}

#Preview {
    ContentView()
}
