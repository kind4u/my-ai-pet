import BackgroundTasks
import Domain
import Foundation

/// 기기는 최근 7일 걸음만 보관하므로, 앱을 안 여는 동안에도 7일이 지나기 전에 한 번은 저장해야 기록이 끊기지 않아요.
enum StepSync {
    static let taskID = "dev.parksihyoung.MyAiPet.stepSync"

    /// `earliestBeginDate` 는 "이 시각 전에는 실행하지 않음"일 뿐이고 실제 시각은 iOS 가 정해요.
    /// 6일로 잡으면 iOS 가 조금만 미뤄도 7일을 넘기므로, 하루 간격으로 자주 요청해 7일 안에 한 번은 걸리게 해요.
    static let interval: TimeInterval = 24 * 60 * 60

    static func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: taskID)
        request.earliestBeginDate = .now.addingTimeInterval(interval)
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            #if DEBUG
            print("걸음 백그라운드 작업 예약 실패: \(error)")
            #endif
        }
    }

    static func run() async {
        do {
            try await AppDependencies.stepRepository.syncRecentDays()
        } catch {
            #if DEBUG
            print("걸음 저장 실패: \(error)")
            #endif
        }
    }
}
