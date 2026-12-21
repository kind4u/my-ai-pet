import ComposableArchitecture
import Domain
import SwiftUI

struct ProfileEditorView: View {
    @Bindable var store: StoreOf<ProfileEditorFeature>

    var body: some View {
        NavigationStack {
            Form {
                if let saveError = store.saveError {
                    Text(saveError)
                        .foregroundStyle(.red)
                }
                Section {
                    HStack(spacing: 16) {
                        if let breed = store.draft.breedCode {
                            PetImage(breedCode: breed, stage: store.draft.stage)
                                .frame(width: 72, height: 72)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text(store.catalog.breed(code: store.draft.breedCode)?.label ?? "견종 모름")
                                .font(.headline)
                            Text("\(store.draft.ageDescription) · \(store.draft.stage.label)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    PersonaNameField(name: $store.draft.name)
                } header: {
                    Text("프로필")
                } footer: {
                    Text("견종과 나이는 입양할 때 정해져요. 나이는 이틀마다 3개월씩 자라요.")
                }
                Section("성격 · \(store.temperament.label)") {
                    TemperamentStatsView(temperament: store.temperament)
                }
                Section("좋아하는 것") {
                    ChoiceChips(selection: $store.draft.favorites)
                }
                Section("무서워하는 것") {
                    ChoiceChips(selection: $store.draft.fears)
                }
                Section {
                    Picker("나를 부르는 호칭", selection: $store.draft.address) {
                        Text("부르지 않음").tag(Address?.none)
                        ForEach(Address.allCases) { address in
                            Text(address.label).tag(Optional(address))
                        }
                    }
                }
            }
            .navigationTitle("🐶 \(store.draft.safeName)")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { store.send(.cancelTapped) }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if store.isSaving {
                        ProgressView()
                    } else {
                        Button("완료") { store.send(.doneTapped) }
                            .disabled(store.trimmedName.isEmpty)
                    }
                }
            }
        }
    }
}
