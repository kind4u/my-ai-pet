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
                Section("프로필") {
                    PersonaNameField(name: $store.draft.name)
                    Picker("견종", selection: $store.draft.breedCode) {
                        Text("모름").tag(String?.none)
                        ForEach(store.catalog.breeds) { breed in
                            Text(breed.label).tag(Optional(breed.code))
                        }
                    }
                    PersonaAgeFields(persona: $store.draft)
                }
                Section("성격") {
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
                }
                .listRowSeparator(.hidden)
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
