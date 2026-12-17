import ComposableArchitecture
import SwiftUI

public struct RootView: View {
    let store: StoreOf<RootFeature>

    public init(store: StoreOf<RootFeature>) {
        self.store = store
    }

    public var body: some View {
        switch store.state {
        case .loading:
            ProgressView()
                .task { await store.send(.task).finish() }

        case .failed:
            ContentUnavailableView {
                Label("연결하지 못했어요", systemImage: "wifi.exclamationmark")
            } description: {
                Text("인터넷 연결을 확인하고 다시 시도해 주세요.")
            } actions: {
                Button("다시 시도") { store.send(.retryTapped) }
            }

        case .onboarding:
            if let store = store.scope(state: \.onboarding, action: \.onboarding) {
                PersonaOnboardingView(store: store)
            }

        case .chat:
            if let store = store.scope(state: \.chat, action: \.chat) {
                ChatView(store: store)
            }
        }
    }
}
