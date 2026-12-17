import Domain
import SwiftUI

struct MoodGauge: View {
    let mood: PetMood?

    private var value: Int { mood?.value ?? 0 }

    private var color: Color {
        switch value {
        case ...20: .red
        case ...50: .yellow
        default: .green
        }
    }

    var body: some View {
        GlassEffectContainer {
            HStack(spacing: 10) {
                Image(systemName: "heart.fill")
                    .foregroundStyle(color)
                Text("기분")
                    .font(.subheadline.weight(.semibold))

                GeometryReader { proxy in
                    Capsule()
                        .fill(color.gradient)
                        .frame(width: max(proxy.size.height, proxy.size.width * Double(value) / 100))
                        .glassEffect(.regular.tint(color.opacity(0.5)), in: .capsule)
                        .opacity(mood == nil ? 0 : 1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: 10)
                .background(.fill.tertiary, in: .capsule)

                Text(mood.map { "\($0.value)" } ?? "–")
                    .font(.subheadline.monospacedDigit())
                    .frame(minWidth: 28, alignment: .trailing)
                    .contentTransition(.numericText(value: Double(value)))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .glassEffect(.regular, in: .capsule)
        }
        .animation(.spring(duration: 0.5), value: value)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("기분")
        .accessibilityValue(mood.map { "\($0.value)점" } ?? "불러오는 중")
    }
}

#Preview {
    VStack(spacing: 16) {
        MoodGauge(mood: nil)
        MoodGauge(mood: PetMood(value: 12, absenceDelta: 0))
        MoodGauge(mood: PetMood(value: 45, absenceDelta: 0))
        MoodGauge(mood: PetMood(value: 88, absenceDelta: 0))
    }
    .padding()
}
