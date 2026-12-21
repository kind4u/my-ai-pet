import DesignSystem
import Domain
import SwiftUI

/// 성격을 이름 대신 스펙트럼 위 위치로 보여 줘요.
struct TemperamentStatsView: View {
    let temperament: Temperament
    var showsAttitude = true

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(TemperamentStat.allCases) { stat in
                StatRow(stat: stat, value: temperament.value(of: stat))
            }
            if showsAttitude {
                Text(temperament.attitude)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
            }
        }
    }
}

private struct StatRow: View {
    let stat: TemperamentStat
    let value: Int

    private let handleSize: CGFloat = 16

    private var position: Double {
        let range = TemperamentStat.range
        let clamped = min(max(value, range.lowerBound), range.upperBound)
        return Double(clamped - range.lowerBound) / Double(range.upperBound - range.lowerBound)
    }

    var body: some View {
        HStack(spacing: 8) {
            Text(stat.label)
                .font(.subheadline)
                .frame(width: 48, alignment: .leading)
            GeometryReader { proxy in
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Brand.accent.opacity(0.15), Brand.accent],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(height: 8)
                    .frame(maxHeight: .infinity)
                    .overlay(alignment: .leading) {
                        Circle()
                            .fill(.white)
                            .overlay(Circle().strokeBorder(Brand.accent, lineWidth: 2))
                            .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
                            .frame(width: handleSize, height: handleSize)
                            .offset(x: (proxy.size.width - handleSize) * position)
                    }
            }
            .frame(height: handleSize)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(stat.label)
        .accessibilityValue("\(TemperamentStat.range.count)단계 중 \(value)단계")
    }
}

#Preview {
    VStack(spacing: 24) {
        ForEach(PersonaCatalog.sample.temperaments) { temperament in
            TemperamentStatsView(temperament: temperament)
        }
    }
    .padding()
}
