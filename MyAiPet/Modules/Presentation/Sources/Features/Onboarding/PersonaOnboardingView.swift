import ComposableArchitecture
import DesignSystem
import Domain
import SwiftUI

struct PersonaOnboardingView: View {
    @Bindable var store: StoreOf<PersonaOnboardingFeature>
    @FocusState private var isNameFocused: Bool

    private typealias Step = PersonaOnboardingFeature.Step

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                main
            }
            .toolbar {
                if store.step != .name {
                    ToolbarItem(placement: .navigation) {
                        Button("이전", systemImage: "chevron.backward") { store.send(.backTapped) }
                            .disabled(store.isSaving)
                    }
                }
            }
        }
        .animation(.default, value: store.step)
    }

    @ViewBuilder private var main: some View {
        VStack(alignment: .leading, spacing: 8) {
            ProgressView(value: Double(store.step.rawValue + 1), total: Double(Step.allCases.count))
            Text("\(store.step.rawValue + 1) / \(Step.allCases.count)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(store.step.title)
                    .font(.title2.bold())
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
        }

        if let saveError = store.saveError {
            Text(saveError)
                .font(.footnote)
                .foregroundStyle(.red)
                .padding(.horizontal)
        }

        Button { store.send(.advanceTapped) } label: {
            if store.isSaving {
                ProgressView()
                    .tint(Brand.onPrimary)
            } else {
                Text(store.nextTitle)
            }
        }
        .buttonStyle(.primary)
        .disabled(!store.canAdvance || store.isSaving)
        .padding(.horizontal, 20)
        .padding(.bottom, 20)
        .padding(.top, 8)
    }

    @ViewBuilder private var content: some View {
        switch store.step {
        case .name:
            PersonaNameField(name: $store.draft.name)
                .textFieldStyle(.roundedBorder)
                .focused($isNameFocused)
                .onSubmit { store.send(.advanceTapped) }
                .onAppear { isNameFocused = true }
            Text("최대 \(PetPersona.nameLimit)자까지 쓸 수 있어요.")
                .font(.footnote)
                .foregroundStyle(.secondary)

        case .breed:
            Text("고르면 그 견종에 어울리는 성격을 먼저 골라 둘게요.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            OptionRow(title: "모르겠어요", isSelected: store.draft.breedCode == nil) { store.send(.breedSelected(nil)) }
            ForEach(store.catalog.breeds) { breed in
                OptionRow(title: breed.label, isSelected: store.draft.breedCode == breed.code) {
                    store.send(.breedSelected(breed))
                }
            }

        case .age:
            PersonaAgeFields(persona: $store.draft)

        case .temperament:
            TemperamentCard(
                temperament: store.defaultTemperament,
                title: "나이에 맞게 (\(store.defaultTemperament.label))",
                isSelected: store.draft.temperamentCode == nil
            ) { store.send(.temperamentSelected(nil)) }
            ForEach(store.catalog.temperaments) { temperament in
                TemperamentCard(
                    temperament: temperament,
                    isSelected: store.draft.temperamentCode == temperament.code
                ) { store.send(.temperamentSelected(temperament.code)) }
            }

        case .favorites:
            optionalHint
            ChoiceChips(selection: $store.draft.favorites)

        case .fears:
            optionalHint
            ChoiceChips(selection: $store.draft.fears)

        case .address:
            OptionRow(title: "부르지 않음", isSelected: store.draft.address == nil) { store.send(.addressSelected(nil)) }
            ForEach(Address.allCases) { address in
                OptionRow(title: address.label, isSelected: store.draft.address == address) { store.send(.addressSelected(address)) }
            }

        case .confirm:
            VStack(spacing: 12) {
                LabeledContent("이름", value: store.trimmedName)
                LabeledContent("견종", value: store.catalog.breed(code: store.draft.breedCode)?.label ?? "모름")
                LabeledContent("나이", value: "\(store.draft.ageDescription) · \(store.draft.stage.label)")
                if let birthday = store.draft.birthday {
                    LabeledContent("생일", value: birthday.formatted(date: .long, time: .omitted))
                }
                LabeledContent(
                    "성격",
                    value: store.catalog.temperament(for: store.draft).label
                        + (store.draft.temperamentCode == nil ? " (나이에 맞게)" : "")
                )
                LabeledContent("좋아하는 것", value: summary(of: store.draft.favorites))
                LabeledContent("무서워하는 것", value: summary(of: store.draft.fears))
                LabeledContent("호칭", value: store.draft.address?.label ?? "부르지 않음")
            }
            Text("나중에 대화 화면의 프로필 편집에서 바꿀 수 있어요.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var optionalHint: some View {
        Text("고르지 않아도 돼요. 여러 개 고를 수 있어요.")
            .font(.footnote)
            .foregroundStyle(.secondary)
    }

    private func summary<Item: PersonaChoice>(of items: Set<Item>) -> String {
        items.isEmpty ? "선택 안 함" : items.ordered.map(\.label).joined(separator: ", ")
    }
}

#Preview {
    PersonaOnboardingView(store: Store(initialState: PersonaOnboardingFeature.State(catalog: .sample)) {
        PersonaOnboardingFeature()
    })
}
