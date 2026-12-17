import ComposableArchitecture
import Presentation
import SwiftUI

@main
struct MyAiPetApp: App {
    @Environment(\.scenePhase) private var scenePhase

    init() {
        prepareDependencies {
            #if DEBUG
            $0.personaRepository = DebugPersonaRepository(
                base: AppDependencies.personaRepository,
                sessionRepository: AppDependencies.sessionRepository
            )
            #else
            $0.personaRepository = AppDependencies.personaRepository
            #endif
            $0.moodRepository = AppDependencies.moodRepository
            $0.chatRepository = AppDependencies.chatRepository
            $0.chatActivityStore = AppDependencies.chatActivityStore
            $0.devToolsRepository = AppDependencies.devToolsRepository
            $0.stepRepository = AppDependencies.stepRepository
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView(store: Store(initialState: RootFeature.State()) {
                RootFeature()
            })
        }
        .onChange(of: scenePhase, initial: true) {
            switch scenePhase {
            case .active:
                Task { await StepSync.run() }
            case .background:
                StepSync.schedule()
            default:
                break
            }
        }
        .backgroundTask(.appRefresh(StepSync.taskID)) {
            await StepSync.schedule()
            await StepSync.run()
        }
    }
}
