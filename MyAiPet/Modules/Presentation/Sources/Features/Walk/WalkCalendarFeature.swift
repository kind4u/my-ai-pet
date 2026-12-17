import ComposableArchitecture
import Domain
import Foundation
import UIKit

private enum StepRepositoryKey: DependencyKey {
    static var liveValue: StepRepository {
        fatalError("StepRepository must be provided via prepareDependencies at app launch.")
    }

    static var testValue: StepRepository { UnimplementedStepRepository() }

    static var previewValue: StepRepository { InMemoryStepRepository() }
}

extension DependencyValues {
    public var stepRepository: StepRepository {
        get { self[StepRepositoryKey.self] }
        set { self[StepRepositoryKey.self] = newValue }
    }
}

@Reducer
public struct WalkCalendarFeature: Sendable {
    @ObservableState
    public struct State: Equatable {
        var today: Date?
        var currentMonth: Date?
        var month: Date?
        var monthTitle = ""
        /// nil 은 첫 주 앞쪽 빈칸
        var days: [Date?] = []
        var steps: [Date: Int] = [:]
        var selectedDay: Date?
        var isLoading = false
        var errorText: String?
        var access: StepAccess?

        public init() {}

        var canGoNext: Bool {
            guard let month, let currentMonth else { return false }
            return month < currentMonth
        }

        var monthTotal: Int { steps.values.reduce(0, +) }

        var isEmpty: Bool { !isLoading && errorText == nil && access == .authorized && steps.isEmpty }
    }

    public enum Action {
        case task
        case previousMonthTapped
        case nextMonthTapped
        case dayTapped(Date)
        case sceneBecameActive
        case accessChecked(StepAccess)
        case loaded(month: Date, Result<[DailySteps], any Error>)
        case openSettingsTapped
        case closeTapped
    }

    /// `weekday` 1(일요일)부터의 순서
    static let weekdaySymbols = ["일", "월", "화", "수", "목", "금", "토"]
    private enum CancelID { case load }

    @Dependency(\.stepRepository) var stepRepository
    @Dependency(\.calendar) var calendar
    @Dependency(\.date.now) var now
    @Dependency(\.dismiss) var dismiss
    @Dependency(\.openURL) var openURL

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .task:
                guard state.month == nil else { return .none }
                let today = calendar.startOfDay(for: now)
                state.today = today
                state.selectedDay = today
                let month = calendar.dateInterval(of: .month, for: today)?.start ?? today
                state.currentMonth = month
                return show(month: month, &state)

            case .previousMonthTapped:
                guard let month = state.month,
                      let previous = calendar.date(byAdding: .month, value: -1, to: month)
                else { return .none }
                return show(month: previous, &state)

            case .nextMonthTapped:
                guard state.canGoNext, let month = state.month,
                      let next = calendar.date(byAdding: .month, value: 1, to: month)
                else { return .none }
                return show(month: next, &state)

            case .dayTapped(let day):
                guard let today = state.today, day <= today else { return .none }
                state.selectedDay = day
                return .none

            case .sceneBecameActive:
                guard state.access == .denied, let month = state.month else { return .none }
                return show(month: month, &state)

            case .accessChecked(let access):
                state.access = access
                state.isLoading = false
                return .none

            case .loaded(let month, .success(let list)):
                guard month == state.month else { return .none }
                state.access = .authorized
                state.isLoading = false
                state.steps = Dictionary(
                    list.map { (calendar.startOfDay(for: $0.day), $0.count) },
                    uniquingKeysWith: +
                )
                return .none

            case .loaded(let month, .failure(let error)):
                guard month == state.month else { return .none }
                state.isLoading = false
                state.errorText = error.localizedDescription
                return .none

            case .openSettingsTapped:
                return .run { _ in
                    await openURL(URL(string: UIApplication.openSettingsURLString)!)
                }

            case .closeTapped:
                return .run { _ in await dismiss() }
            }
        }
    }

    private func show(month: Date, _ state: inout State) -> Effect<Action> {
        state.month = month
        state.monthTitle = "\(calendar.component(.year, from: month))년 \(calendar.component(.month, from: month))월"
        state.days = Self.days(of: month, calendar: calendar)
        state.steps = [:]
        state.isLoading = true
        state.errorText = nil
        if state.selectedDay.map({ !state.days.contains($0) }) ?? true {
            state.selectedDay = state.days.contains(state.today) ? state.today : nil
        }

        guard let interval = calendar.dateInterval(of: .month, for: month) else { return .none }
        return .run { send in
            let access = await stepRepository.requestAccess()
            guard access == .authorized else {
                await send(.accessChecked(access))
                return
            }
            await send(.loaded(month: month, Result { try await stepRepository.dailySteps(in: interval) }))
        }
        .cancellable(id: CancelID.load, cancelInFlight: true)
    }

    static func days(of month: Date, calendar: Calendar) -> [Date?] {
        guard let range = calendar.range(of: .day, in: .month, for: month) else { return [] }
        let blanks = calendar.component(.weekday, from: month) - 1
        return Array(repeating: nil, count: blanks)
            + range.map { calendar.date(byAdding: .day, value: $0 - 1, to: month) }
    }
}
