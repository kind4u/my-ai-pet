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
                    PersonaAgeFields(persona: $store.draft)
                }
                Section("좋아하는 것") {
                    ChoiceChips(selection: $store.draft.favorites)
                }
                Section("무서워하는 것") {
                    ChoiceChips(selection: $store.draft.fears)
                }
                Section {
                    Picker("성격", selection: $store.draft.temperament) {
                        Text("나이에 맞게 (\(store.draft.stage.defaultTemperament.label))").tag(Temperament?.none)
                        ForEach(Temperament.allCases) { temperament in
                            Text(temperament.label).tag(Optional(temperament))
                        }
                    }
                    Picker("나를 부르는 호칭", selection: $store.draft.address) {
                        Text("부르지 않음").tag(Address?.none)
                        ForEach(Address.allCases) { address in
                            Text(address.label).tag(Optional(address))
                        }
                    }
                } footer: {
                    Text(store.draft.effectiveTemperament.attitude)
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
