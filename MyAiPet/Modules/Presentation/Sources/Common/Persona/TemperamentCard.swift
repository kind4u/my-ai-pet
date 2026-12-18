import DesignSystem
import Domain
import SwiftUI

/// 성격을 이름 대신 수치로 보여 주는 카드예요.
struct TemperamentCard: View {
    let temperament: Temperament
    var title: String? = nil
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(title ?? temperament.label)
                        .font(.headline)
                    Spacer(minLength: 0)
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isSelected ? Brand.accent : .secondary)
                }
                ForEach(TemperamentStat.allCases) { stat in
                    StatRow(stat: stat, value: temperament.value(of: stat))
                }
                Text(temperament.attitude)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
            }
            .padding()
            .contentShape(Rectangle())
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Brand.accent : Color.gray.opacity(0.3), lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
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
    VStack {
        ForEach(PersonaCatalog.sample.temperaments) { temperament in
            TemperamentCard(temperament: temperament, isSelected: temperament.code == "lively") {}
        }
    }
    .padding()
}
