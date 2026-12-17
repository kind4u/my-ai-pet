import ComposableArchitecture
import DesignSystem
import Domain
import SwiftUI

struct WalkCalendarView: View {
    let store: StoreOf<WalkCalendarFeature>
    @Environment(\.scenePhase) private var scenePhase

    private static let goal = 10_000
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    var body: some View {
        NavigationStack {
            Group {
                switch store.access {
                case .denied:
                    ContentUnavailableView {
                        Label("걸음 수를 읽을 수 없어요", systemImage: "figure.walk")
                    } description: {
                        Text("설정에서 '동작 및 피트니스'를 켜면 걸음 기록을 볼 수 있어요.")
                    } actions: {
                        Button("설정 열기") { store.send(.openSettingsTapped) }
                            .buttonStyle(.borderedProminent)
                    }
                case .unavailable:
                    ContentUnavailableView(
                        "걸음 수를 셀 수 없는 기기예요",
                        systemImage: "figure.walk",
                        description: Text("이 기기는 걸음 수 측정을 지원하지 않아요.")
                    )
                case .authorized, nil:
                    ScrollView {
                        VStack(spacing: 16) {
                            monthHeader
                            grid
                            summary
                        }
                        .padding()
                    }
                }
            }
            .navigationTitle("걸음 기록")
            .navigationBarTitleDisplayMode(.inline)
            .task { await store.send(.task).finish() }
            .onChange(of: scenePhase) {
                if scenePhase == .active { store.send(.sceneBecameActive) }
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("닫기") { store.send(.closeTapped) }
                }
            }
        }
    }

    private var monthHeader: some View {
        HStack {
            Button("이전 달", systemImage: "chevron.left") { store.send(.previousMonthTapped) }
                .labelStyle(.iconOnly)
            Spacer()
            Text(store.monthTitle)
                .font(.title3.bold())
            Spacer()
            Button("다음 달", systemImage: "chevron.right") { store.send(.nextMonthTapped) }
                .labelStyle(.iconOnly)
                .disabled(!store.canGoNext)
        }
    }

    private var grid: some View {
        LazyVGrid(columns: columns, spacing: 4) {
            ForEach(Array(WalkCalendarFeature.weekdaySymbols.enumerated()), id: \.offset) { index, symbol in
                Text(symbol)
                    .font(.caption.bold())
                    .foregroundStyle(index == 0 ? .red : index == 6 ? .blue : .secondary)
            }
            ForEach(Array(store.days.enumerated()), id: \.offset) { _, day in
                if let day {
                    dayCell(day)
                } else {
                    Color.clear.frame(height: 56)
                }
            }
        }
        .overlay {
            if store.isLoading {
                ProgressView()
            }
        }
    }

    private func dayCell(_ day: Date) -> some View {
        let isFuture = store.today.map { day > $0 } ?? true
        let count = store.steps[day]
        let isToday = day == store.today
        let isSelected = day == store.selectedDay
        let ratio = min(Double(count ?? 0) / Double(Self.goal), 1)

        return Button {
            store.send(.dayTapped(day))
        } label: {
            VStack(spacing: 2) {
                Text("\(Calendar.current.component(.day, from: day))")
                    .font(.subheadline.weight(isToday ? .bold : .regular))
                Text(count.map(Self.compact) ?? " ")
                    .font(.caption2)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, minHeight: 56)
            .foregroundStyle(isFuture ? .tertiary : .primary)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(Brand.primary.opacity(count == nil ? 0 : 0.08 + ratio * 0.5))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(Brand.primary, lineWidth: isSelected ? 2 : isToday ? 1 : 0)
            )
        }
        .buttonStyle(.plain)
        .disabled(isFuture)
    }

    @ViewBuilder
    private var summary: some View {
        if let errorText = store.errorText {
            Text(errorText)
                .font(.footnote)
                .foregroundStyle(.red)
        } else if store.isEmpty {
            Text("이 달에는 걸음 기록이 없어요.\n아이폰은 최근 7일 걸음만 알려 줘서, 그보다 오래된 날은 이 화면을 열었을 때 저장해 둔 기록만 보여요.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        } else if !store.isLoading {
            VStack(spacing: 8) {
                if let selected = store.selectedDay {
                    LabeledContent(
                        selected.formatted(.dateTime.month().day().weekday()),
                        value: "\((store.steps[selected] ?? 0).formatted())걸음"
                    )
                }
                LabeledContent("이 달 합계", value: "\(store.monthTotal.formatted())걸음")
                LabeledContent("기록한 날 평균", value: "\((store.monthTotal / max(store.steps.count, 1)).formatted())걸음")
            }
            .padding()
            .background(RoundedRectangle(cornerRadius: 14).fill(Brand.surface))
        }
    }

    private static func compact(_ count: Int) -> String {
        count >= 10_000
            ? (Double(count) / 10_000).formatted(.number.precision(.fractionLength(1))) + "만"
            : count.formatted()
    }
}

#Preview {
    WalkCalendarView(store: Store(initialState: WalkCalendarFeature.State()) {
        WalkCalendarFeature()
    })
}
