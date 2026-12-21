import DesignSystem
import Domain
import SwiftUI

struct CandidateCard: View {
    let candidate: AdoptionCandidate
    let catalog: PersonaCatalog
    let isSelected: Bool
    let action: () -> Void

    private var breed: Breed? { catalog.breed(code: candidate.breedCode) }
    private var temperament: Temperament { catalog.temperament(for: candidate) }

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                PetImage(breedCode: candidate.breedCode, stage: candidate.stage)
                    .frame(width: 88, height: 88)
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Text(breed?.label ?? candidate.breedCode)
                            .font(.headline)
                        if breed?.isSpecial == true {
                            SpecialBadge()
                        }
                        Spacer(minLength: 0)
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(isSelected ? Brand.accent : .secondary)
                    }
                    Text("\(candidate.ageDescription) · \(temperament.label)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    TemperamentStatsView(temperament: temperament, showsAttitude: false)
                }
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

struct SpecialBadge: View {
    var body: some View {
        Text("희귀")
            .font(.caption2.bold())
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .foregroundStyle(Brand.onPrimary)
            .background(Capsule().fill(Brand.accent))
    }
}

#Preview {
    VStack {
        CandidateCard(
            candidate: AdoptionCandidate(slot: 1, sourceCode: "petShop", breedCode: "shiba", temperamentCode: "aloof", ageMonths: 3),
            catalog: .sample,
            isSelected: true
        ) {}
        CandidateCard(
            candidate: AdoptionCandidate(slot: 2, sourceCode: "petShop", breedCode: "maltese", temperamentCode: "lively", ageMonths: 18),
            catalog: .sample,
            isSelected: false
        ) {}
    }
    .padding()
}
