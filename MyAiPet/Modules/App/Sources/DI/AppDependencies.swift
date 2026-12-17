import Data
import Domain

enum AppDependencies {
    private static let apiClient: APIClientProtocol = SupabaseAPIClient()

    static let sessionRepository: SessionRepository = RemoteSessionRepository(apiClient: apiClient)

    static let personaRepository: PersonaRepository = RemotePersonaRepository(apiClient: apiClient)

    static let moodRepository: MoodRepository = RemoteMoodRepository(apiClient: apiClient)

    static let chatRepository: ChatRepository = RemoteChatRepository(apiClient: apiClient)

    static let chatActivityStore: ChatActivityStore = UserDefaultsChatActivityStore()

    static let stepRepository: StepRepository = CoreMotionStepRepository()

    static let devToolsRepository: DevToolsRepository = RemoteDevToolsRepository(apiClient: apiClient)
}
