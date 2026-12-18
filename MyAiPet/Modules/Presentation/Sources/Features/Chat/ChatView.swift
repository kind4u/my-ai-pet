import ComposableArchitecture
import DesignSystem
import Domain
import SwiftUI

struct ChatView: View {
    @Bindable var store: StoreOf<ChatFeature>
    @Environment(\.scenePhase) private var scenePhase
    @FocusState private var isInputFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("🐶 \(store.persona.safeName) · \(store.persona.ageDescription)")
                        .font(.headline)
                    Text(headerDetail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()

                Button("걸음 기록", systemImage: "figure.walk") { presentSheet(.walkCalendarTapped) }
                    .labelStyle(.iconOnly)
                Button("프로필 편집", systemImage: "pencil") { presentSheet(.profileEditTapped) }
                    .labelStyle(.iconOnly)
                    .disabled(store.isSending)
                Button("새 대화", systemImage: "arrow.counterclockwise") { store.send(.resetTapped) }
                    .labelStyle(.iconOnly)
                    .disabled(store.isSending || store.messages.isEmpty)
                #if DEBUG
                Button("입력 검사 테스트", systemImage: "checklist") { presentSheet(.guardTestTapped) }
                    .labelStyle(.iconOnly)
                #endif
            }
            .padding([.horizontal, .top])

            MoodGauge(mood: store.mood)
                .padding(.horizontal)
                .padding(.top, 10)

            Divider()
                .padding(.top)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 20) {
                        if store.messages.isEmpty {
                            Text("🐶\n\(store.persona.safeName)에게 말을 걸어 보세요")
                                .multilineTextAlignment(.center)
                                .foregroundStyle(.secondary)
                                .padding(.top, 40)
                        }
                        ForEach(store.messages) { message in
                            MessageBubble(message: message)
                                .id(message.id)
                        }
                        if store.isSending {
                            ProgressView()
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding()
                }
                .onChange(of: store.messages.count) {
                    if let last = store.messages.last {
                        withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                    }
                }
            }

            if let errorText = store.errorText {
                Text(errorText)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .padding(.horizontal)
            }

            HStack {
                TextField("\(store.persona.safeName)에게 말 걸기", text: $store.input)
                    .textFieldStyle(.roundedBorder)
                    .focused($isInputFocused)
                    .onSubmit { store.send(.sendTapped) }
                Button("보내기") { store.send(.sendTapped) }
                    .disabled(!store.canSend)
            }
            .padding()
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            await store.send(.sceneBecameActive).finish()
        }
        .sheet(item: $store.scope(state: \.destination?.profileEditor, action: \.destination.profileEditor)) { store in
            ProfileEditorView(store: store)
        }
        .sheet(item: $store.scope(state: \.destination?.guardTest, action: \.destination.guardTest)) { store in
            GuardTestView(store: store)
        }
        .sheet(item: $store.scope(state: \.destination?.walkCalendar, action: \.destination.walkCalendar)) { store in
            WalkCalendarView(store: store)
        }
    }

    private var headerDetail: String {
        [store.catalog.breed(code: store.persona.breedCode)?.label, store.persona.stage.label, store.temperament.label]
            .compactMap { $0 }
            .joined(separator: " · ")
    }

    private func presentSheet(_ action: ChatFeature.Action) {
        isInputFocused = false
        store.send(action)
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
    ChatView(store: Store(initialState: ChatFeature.State(persona: .default, catalog: .sample, mood: PetMood(value: 63, absenceDelta: 0))) {
        ChatFeature()
    })
}
