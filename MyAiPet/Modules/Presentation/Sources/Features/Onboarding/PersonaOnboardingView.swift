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
                if store.canGoBack {
                    ToolbarItem(placement: .navigation) {
                        Button("이전", systemImage: "chevron.backward") { send(.backTapped) }
                            .disabled(store.isLoading)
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

        if let errorText = store.errorText {
            Text(errorText)
                .font(.footnote)
                .foregroundStyle(.red)
                .padding(.horizontal)
        }

        Button { send(.advanceTapped) } label: {
            if store.isLoading {
                ProgressView()
                    .tint(Brand.onPrimary)
            } else {
                Text(store.nextTitle)
            }
        }
        .buttonStyle(.primary)
        .geometryGroup()
        .disabled(!store.canAdvance || store.isLoading)
        .padding(.horizontal, 20)
        .padding(.bottom, 20)
        .padding(.top, 8)
    }

    @ViewBuilder private var content: some View {
        switch store.step {
        case .source:
            Text("테피는 대화하고 함께 걸으며 교감하는 AI 반려동물이에요. 장소마다 만날 수 있는 테피가 달라요. 한 번 고르면 바꿀 수 없어요.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(Array(store.catalog.adoptionSources.enumerated()), id: \.element.id) { index, source in
                    SourceCard(source: source, isSelected: store.sourceCode == source.code) {
                        store.send(.sourceSelected(source.code))
                    }
                    .fadeUp(order: index)
                }
            }

        case .candidate:
            if let source = store.candidateSource {
                Text("\(source.label)에서 만난 테피들이에요. 다시 뽑을 수 없으니 신중하게 골라 주세요.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            ForEach(Array(store.candidates.enumerated()), id: \.element.id) { index, candidate in
                CandidateCard(
                    candidate: candidate,
                    catalog: store.catalog,
                    isSelected: store.selectedSlot == candidate.slot
                ) { store.send(.candidateSelected(candidate.slot)) }
                .fadeUp(order: index)
            }

        case .name:
            if let candidate = store.selectedCandidate {
                PetImage(breedCode: candidate.breedCode, stage: candidate.stage)
                    .frame(width: 120, height: 120)
                    .frame(maxWidth: .infinity)
            }
            PersonaNameField(name: $store.draft.name)
                .textFieldStyle(.roundedBorder)
                .focused($isNameFocused)
                .onSubmit { send(.advanceTapped) }
                .onAppear { isNameFocused = true }
            Text("최대 \(PetPersona.nameLimit)자까지 쓸 수 있어요.")
                .font(.footnote)
                .foregroundStyle(.secondary)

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
            if let candidate = store.selectedCandidate {
                PetImage(breedCode: candidate.breedCode, stage: candidate.stage)
                    .frame(width: 160, height: 160)
                    .frame(maxWidth: .infinity)
                VStack(spacing: 12) {
                    LabeledContent("이름", value: store.trimmedName)
                    LabeledContent("견종", value: store.catalog.breed(code: candidate.breedCode)?.label ?? candidate.breedCode)
                    LabeledContent("나이", value: "\(candidate.ageDescription) · \(candidate.stage.label)")
                    LabeledContent("성격", value: store.catalog.temperament(for: candidate).label)
                    LabeledContent("좋아하는 것", value: summary(of: store.draft.favorites))
                    LabeledContent("무서워하는 것", value: summary(of: store.draft.fears))
                    LabeledContent("호칭", value: store.draft.address?.label ?? "부르지 않음")
                }
                if let source = store.candidateSource, !source.rehomable {
                    Text("\(source.label)에서 데려온 테피는 파양할 수 없어요.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            Text("이름과 좋아하는 것, 호칭은 나중에 프로필 편집에서 바꿀 수 있어요.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private func send(_ action: PersonaOnboardingFeature.Action) {
        isNameFocused = false
        store.send(action)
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
