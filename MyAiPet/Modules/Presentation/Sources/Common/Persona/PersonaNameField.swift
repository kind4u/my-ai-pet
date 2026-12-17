import Domain
import SwiftUI

struct PersonaNameField: View {
    @Binding var name: String

    var body: some View {
        TextField("이름 (최대 \(PetPersona.nameLimit)자)", text: $name)
            .onChange(of: name) {
                if name.count > PetPersona.nameLimit {
                    name = String(name.prefix(PetPersona.nameLimit))
                }
            }
    }
}
