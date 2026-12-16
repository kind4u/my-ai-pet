import SwiftUI

@main struct MyApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

/// 서버에 이 사용자의 페르소나가 없으면 온보딩부터 보여 줘요.
struct RootView: View {
    private enum Phase {
        case loading, failed, onboarding, chat
    }

    @Environment(\.scenePhase) private var scenePhase
    @State private var phase = Phase.loading
    @State private var persona = PetPersona.default
    @State private var mood: PetMood?

    var body: some View {
        switch phase {
        case .loading:
            ProgressView()
                .task { await start() }

        case .failed:
            ContentUnavailableView {
                Label("연결하지 못했어요", systemImage: "wifi.exclamationmark")
            } description: {
                Text("인터넷 연결을 확인하고 다시 시도해 주세요.")
            } actions: {
                Button("다시 시도") { phase = .loading }
            }

        case .onboarding:
            PersonaOnboardingView { draft in
                persona = try await PersonaStore.save(draft)
                phase = .chat
            }

        case .chat:
            ContentView(persona: $persona, mood: $mood) { phase = .onboarding }
                .task(id: scenePhase) {
                    guard scenePhase == .active else { return }
                    await visit()
                }
        }
    }

    private func visit() async {
        do {
            mood = try await MoodStore.visit()
        } catch {
            #if DEBUG
            print("mood visit 실패: \(error)")
            #endif
        }
    }

    private func start() async {
        do {
            #if DEBUG
            _ = try await Backend.accessToken()
            let saved: PetPersona? = nil
            #else
            let saved = try await PersonaStore.load()
            #endif
            if let saved {
                persona = saved
                phase = .chat
            } else {
                phase = .onboarding
            }
        } catch {
            phase = .failed
        }
    }
}
