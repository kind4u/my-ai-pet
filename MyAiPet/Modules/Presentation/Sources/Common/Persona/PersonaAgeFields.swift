import Domain
import SwiftUI

struct PersonaAgeFields: View {
    @Binding var persona: PetPersona

    private var usesBirthday: Binding<Bool> {
        Binding(
            get: { persona.birthday != nil },
            set: { usesBirthday in
                if usesBirthday {
                    persona.birthday = Calendar.current.date(byAdding: .month, value: -persona.ageMonths, to: .now)
                } else {
                    persona.ageMonths = max(1, persona.currentAgeMonths)
                    persona.birthday = nil
                }
            }
        )
    }

    private var birthday: Binding<Date> {
        Binding(
            get: { persona.birthday ?? .now },
            set: { persona.birthday = $0 }
        )
    }

    var body: some View {
        Picker("입력 방식", selection: usesBirthday) {
            Text("나이로 입력").tag(false)
            Text("생일로 입력").tag(true)
        }
        .pickerStyle(.segmented)

        if persona.birthday == nil {
            Stepper("\($persona.years.wrappedValue)살", value: $persona.years, in: 0...PetPersona.maxYears)
            Stepper("\($persona.months.wrappedValue)개월", value: $persona.months, in: 0...11)
        } else {
            DatePicker("생일", selection: birthday, in: PetPersona.birthdayRange, displayedComponents: .date)
            LabeledContent("나이", value: persona.ageDescription)
        }
        LabeledContent("성장 단계", value: persona.stage.label)
            .foregroundStyle(.secondary)
    }
}

extension Binding where Value == PetPersona {
    var years: Binding<Int> {
        Binding<Int>(
            get: { wrappedValue.ageMonths / 12 },
            set: { wrappedValue.ageMonths = Swift.max(1, $0 * 12 + wrappedValue.ageMonths % 12) }
        )
    }

    var months: Binding<Int> {
        Binding<Int>(
            get: { wrappedValue.ageMonths % 12 },
            set: { wrappedValue.ageMonths = Swift.max(1, wrappedValue.ageMonths / 12 * 12 + $0) }
        )
    }
}
