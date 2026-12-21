import DesignSystem
import Domain
import SwiftUI

/// 성격을 이름 대신 수치로 보여 줘요.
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

    var body: some View {
        HStack(spacing: 8) {
            Text(stat.label)
                .font(.subheadline)
                .frame(width: 48, alignment: .leading)
            HStack(spacing: 4) {
                ForEach(TemperamentStat.range, id: \.self) { level in
                    Capsule()
                        .fill(level <= value ? Brand.accent : Color.gray.opacity(0.2))
                        .frame(height: 8)
                }
            }
            Text("\(value)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(stat.label) \(value)점, \(TemperamentStat.range.upperBound)점 만점")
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
