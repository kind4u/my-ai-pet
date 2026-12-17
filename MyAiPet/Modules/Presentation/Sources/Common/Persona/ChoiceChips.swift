import DesignSystem
import Domain
import SwiftUI

struct ChoiceChips<Item: PersonaChoice>: View {
    @Binding var selection: Set<Item>

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8)], spacing: 8) {
            ForEach(Item.allCases) { item in
                let isSelected = selection.contains(item)
                Button {
                    if isSelected { selection.remove(item) } else { selection.insert(item) }
                } label: {
                    Text(item.label)
                        .font(.subheadline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(isSelected ? Brand.primary : Color.gray.opacity(0.15)))
                        .foregroundStyle(isSelected ? Brand.onPrimary : .primary)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }
}
