import ComposableArchitecture
import Domain
import Foundation
import Synchronization
import Testing
@testable import Presentation

@Suite("걸음 캘린더")
@MainActor
struct WalkCalendarFeatureTests {
    nonisolated private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        calendar.locale = Locale(identifier: "ko_KR")
        return calendar
    }()

    nonisolated private static func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private let now = date(2026, 12, 17, hour: 15)

    @Test("처음 열면 권한을 확인하고 이번 달 걸음을 불러와 오늘을 선택한다")
    func task_requestsAccessAndLoadsThisMonth() async {
        let asked = Mutex(false)
        let requested = Mutex<DateInterval?>(nil)
        let store = makeStore(
            access: {
                asked.withLock { $0 = true }
                return .authorized
            },
            steps: { interval in
                requested.withLock { $0 = interval }
                return [
                    DailySteps(day: Self.date(2026, 12, 1), count: 4_000),
                    DailySteps(day: Self.date(2026, 12, 17), count: 8_123),
                ]
            }
        )

        await store.send(.task) {
            $0.today = Self.date(2026, 12, 17)
            $0.currentMonth = Self.date(2026, 12, 1)
            $0.month = Self.date(2026, 12, 1)
            $0.selectedDay = Self.date(2026, 12, 17)
            $0.monthTitle = "2026년 12월"
            $0.days = WalkCalendarFeature.days(of: Self.date(2026, 12, 1), calendar: Self.calendar)
            $0.isLoading = true
        }
        await store.receive(\.loaded) {
            $0.access = .authorized
            $0.isLoading = false
            $0.steps = [Self.date(2026, 12, 1): 4_000, Self.date(2026, 12, 17): 8_123]
        }
        #expect(asked.withLock { $0 })
        #expect(requested.withLock { $0 } == DateInterval(start: Self.date(2026, 12, 1), end: Self.date(2027, 1, 1)))
    }

    @Test("이전 달로 가면 그 달을 다시 불러오고, 이번 달 이후로는 넘어가지 않는다")
    func navigation_reloadsAndStopsAtCurrentMonth() async {
        let store = makeStore(steps: { _ in [] })
        store.exhaustivity = .off

        await store.send(.task)
        await store.receive(\.loaded)
        #expect(!store.state.canGoNext)

        await store.send(.nextMonthTapped)
        #expect(store.state.month == Self.date(2026, 12, 1))

        await store.send(.previousMonthTapped) {
            $0.month = Self.date(2026, 11, 1)
            $0.monthTitle = "2026년 11월"
            $0.selectedDay = nil
            $0.isLoading = true
        }
        await store.receive(\.loaded)
        #expect(store.state.canGoNext)
        #expect(store.state.isEmpty)

        await store.send(.nextMonthTapped) {
            $0.month = Self.date(2026, 12, 1)
            $0.selectedDay = Self.date(2026, 12, 17)
        }
        await store.receive(\.loaded)
    }

    @Test("불러오기에 실패하면 오류를 보여 준다")
    func load_whenFailed_showsError() async {
        let store = makeStore(steps: { _ in throw ClaudeError.refused })
        store.exhaustivity = .off

        await store.send(.task)
        await store.receive(\.loaded) {
            $0.isLoading = false
            $0.errorText = ClaudeError.refused.errorDescription
        }
    }

    @Test("권한이 거부되면 걸음을 읽지 않고, 설정에서 돌아와 허용됐으면 다시 불러온다")
    func access_whenDenied_rechecksOnReturn() async {
        let access = Mutex(StepAccess.denied)
        let store = makeStore(access: { access.withLock { $0 } }, steps: { _ in
            [DailySteps(day: Self.date(2026, 12, 17), count: 3_000)]
        })
        store.exhaustivity = .off

        await store.send(.task)
        await store.receive(\.accessChecked) {
            $0.access = .denied
            $0.isLoading = false
        }
        #expect(store.state.steps.isEmpty)
        #expect(!store.state.isEmpty)

        access.withLock { $0 = .authorized }
        await store.send(.sceneBecameActive)
        await store.receive(\.loaded) {
            $0.access = .authorized
            $0.steps = [Self.date(2026, 12, 17): 3_000]
        }
    }

    @Test("허용된 상태에서는 앱으로 돌아와도 다시 불러오지 않는다")
    func sceneBecameActive_whenAuthorized_doesNothing() async {
        let store = makeStore()
        store.exhaustivity = .off
        await store.send(.task)
        await store.receive(\.loaded)

        await store.send(.sceneBecameActive)
    }

    @Test("미래 날짜는 선택하지 않는다")
    func dayTapped_ignoresFuture() async {
        let store = makeStore(steps: { _ in [] })
        store.exhaustivity = .off
        await store.send(.task)
        await store.receive(\.loaded)

        await store.send(.dayTapped(Self.date(2026, 12, 18)))
        #expect(store.state.selectedDay == Self.date(2026, 12, 17))
        await store.send(.dayTapped(Self.date(2026, 12, 3))) {
            $0.selectedDay = Self.date(2026, 12, 3)
        }
    }

    @Test("달력은 1일의 요일만큼 앞을 비우고 그 달의 날수만큼 채운다")
    func days_layout() {
        let november = WalkCalendarFeature.days(of: Self.date(2026, 11, 1), calendar: Self.calendar)
        #expect(november.prefix(while: { $0 == nil }).count == 0)
        #expect(november.compactMap(\.self).count == 30)

        let december = WalkCalendarFeature.days(of: Self.date(2026, 12, 1), calendar: Self.calendar)
        #expect(december.prefix(while: { $0 == nil }).count == 2)
        #expect(december.compactMap(\.self).count == 31)
        #expect(december.last == Self.date(2026, 12, 31))

        let february = WalkCalendarFeature.days(of: Self.date(2028, 2, 1), calendar: Self.calendar)
        #expect(february.prefix(while: { $0 == nil }).count == 2)
        #expect(february.compactMap(\.self).count == 29)
    }

    private func makeStore(
        access: @escaping @Sendable () async -> StepAccess = { .authorized },
        steps: @escaping @Sendable (DateInterval) async throws -> [DailySteps] = { _ in [] }
    ) -> TestStoreOf<WalkCalendarFeature> {
        TestStore(initialState: WalkCalendarFeature.State()) {
            WalkCalendarFeature()
        } withDependencies: {
            $0.calendar = Self.calendar
            $0.date.now = now
            $0.stepRepository = StubStepRepository(access: access, steps: steps)
        }
    }
}

private struct StubStepRepository: StepRepository {
    let access: @Sendable () async -> StepAccess
    let steps: @Sendable (DateInterval) async throws -> [DailySteps]

    func requestAccess() async -> StepAccess { await access() }

    func syncRecentDays() async throws {}

    func dailySteps(in interval: DateInterval) async throws -> [DailySteps] { try await steps(interval) }
}
