import SwiftUI

struct PersonaOnboardingView: View {
    let onFinish: (PetPersona) async throws -> Void

    @State private var draft = PetPersona(name: "", ageMonths: PetPersona.default.ageMonths)
    @State private var step = Step.name
    @State private var isSaving = false
    @State private var saveError: String?
    @FocusState private var isNameFocused: Bool

    private enum Step: Int, CaseIterable {
        case name, age, temperament, favorites, fears, address, confirm

        var title: String {
            switch self {
            case .name: "우리 강아지 이름이 뭐예요?"
            case .age: "몇 살이에요?"
            case .temperament: "어떤 성격이에요?"
            case .favorites: "좋아하는 게 있어요?"
            case .fears: "무서워하는 게 있어요?"
            case .address: "나를 뭐라고 부르면 좋을까요?"
            case .confirm: "이렇게 소개할게요"
            }
        }
    }

    private var trimmedName: String {
        draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canAdvance: Bool {
        step != .name || !trimmedName.isEmpty
    }

    private var nextTitle: String {
        switch step {
        case .confirm: "시작하기"
        case .favorites where draft.favorites.isEmpty, .fears where draft.fears.isEmpty: "건너뛰기"
        default: "다음"
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                main
            }
            .toolbar {
                if step != .name {
                    ToolbarItem(placement: .navigation) {
                        Button("이전", systemImage: "chevron.backward") { move(by: -1) }
                            .disabled(isSaving)
                    }
                }
            }
        }
        .animation(.default, value: step)
    }

    @ViewBuilder private var main: some View {
        VStack(alignment: .leading, spacing: 8) {
            ProgressView(value: Double(step.rawValue + 1), total: Double(Step.allCases.count))
            Text("\(step.rawValue + 1) / \(Step.allCases.count)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(step.title)
                    .font(.title2.bold())
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
        }

        if let saveError {
            Text(saveError)
                .font(.footnote)
                .foregroundStyle(.red)
                .padding(.horizontal)
        }

        Button(action: advance) {
            if isSaving {
                ProgressView()
                    .tint(Brand.onPrimary)
            } else {
                Text(nextTitle)
            }
        }
        .buttonStyle(.primary)
        .disabled(!canAdvance || isSaving)
        .padding(.horizontal, 20)
        .padding(.bottom, 20)
        .padding(.top, 8)
    }

    @ViewBuilder private var content: some View {
        switch step {
        case .name:
            PersonaNameField(name: $draft.name)
                .textFieldStyle(.roundedBorder)
                .focused($isNameFocused)
                .onSubmit(advance)
                .onAppear { isNameFocused = true }
            Text("최대 \(PetPersona.nameLimit)자까지 쓸 수 있어요.")
                .font(.footnote)
                .foregroundStyle(.secondary)

        case .age:
            PersonaAgeFields(persona: $draft)

        case .temperament:
            OptionRow(
                title: "나이에 맞게 (\(draft.stage.defaultTemperament.label))",
                detail: draft.stage.defaultTemperament.attitude,
                isSelected: draft.temperament == nil
            ) { draft.temperament = nil }
            ForEach(Temperament.allCases) { temperament in
                OptionRow(
                    title: temperament.label,
                    detail: temperament.attitude,
                    isSelected: draft.temperament == temperament
                ) { draft.temperament = temperament }
            }

        case .favorites:
            optionalHint
            ChoiceChips(selection: $draft.favorites)

        case .fears:
            optionalHint
            ChoiceChips(selection: $draft.fears)

        case .address:
            OptionRow(title: "부르지 않음", isSelected: draft.address == nil) { draft.address = nil }
            ForEach(Address.allCases) { address in
                OptionRow(title: address.label, isSelected: draft.address == address) { draft.address = address }
            }

        case .confirm:
            VStack(spacing: 12) {
                LabeledContent("이름", value: trimmedName)
                LabeledContent("나이", value: "\(draft.ageDescription) · \(draft.stage.label)")
                if let birthday = draft.birthday {
                    LabeledContent("생일", value: birthday.formatted(date: .long, time: .omitted))
                }
                LabeledContent(
                    "성격",
                    value: draft.effectiveTemperament.label + (draft.temperament == nil ? " (나이에 맞게)" : "")
                )
                LabeledContent("좋아하는 것", value: summary(of: draft.favorites))
                LabeledContent("무서워하는 것", value: summary(of: draft.fears))
                LabeledContent("호칭", value: draft.address?.label ?? "부르지 않음")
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

    private func move(by offset: Int) {
        guard let next = Step(rawValue: step.rawValue + offset) else { return }
        step = next
    }

    private func advance() {
        guard canAdvance, !isSaving else { return }
        if step == .confirm {
            draft.name = trimmedName
            saveError = nil
            isSaving = true
            Task {
                defer { isSaving = false }
                do {
                    try await onFinish(draft)
                } catch {
                    saveError = "저장하지 못했어요. 잠시 후 다시 시도해 주세요."
                }
            }
        } else {
            move(by: 1)
        }
    }
}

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

private struct OptionRow: View {
    let title: String
    var detail: String? = nil
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline)
                    if let detail {
                        Text(detail)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.leading)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? Brand.accent : .secondary)
            }
            .padding()
            .contentShape(Rectangle())
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Brand.accent : Color.gray.opacity(0.3), lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    PersonaOnboardingView { _ in }
}
