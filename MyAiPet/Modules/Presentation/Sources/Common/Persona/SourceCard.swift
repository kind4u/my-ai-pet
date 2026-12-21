import DesignSystem
import Domain
import SwiftUI

/// 입양 장소 카드예요. 건물 이미지가 없는 장소는 집 아이콘으로 대신해요.
struct SourceCard: View {
    let source: AdoptionSource
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 10) {
                building
                    .frame(height: 96)
                    .frame(maxWidth: .infinity)
                VStack(spacing: 4) {
                    Text(source.label)
                        .font(.headline)
                    Text(source.description)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: 4) {
                    ParameterRow(title: "후보", value: "\(source.candidateCount)마리")
                    ParameterRow(title: "나이", value: ages)
                    ParameterRow(title: "특별 견종", value: source.specialChance.label)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .overlay(alignment: .topTrailing) {
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Brand.accent)
                        .padding(8)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Brand.accent : Color.gray.opacity(0.3), lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder private var building: some View {
        if let image = BuildingSprite.image(sourceCode: source.code) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .accessibilityHidden(true)
        } else {
            Image(systemName: "house.fill")
                .resizable()
                .scaledToFit()
                .padding(24)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
    }

    private var ages: String {
        "\(LifeStage.ageDescription(source.ageRange.lowerBound))~\(LifeStage.ageDescription(source.ageRange.upperBound))"
    }
}

private struct ParameterRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: 4) {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(value)
                .fontWeight(.semibold)
        }
        .font(.caption2)
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}
