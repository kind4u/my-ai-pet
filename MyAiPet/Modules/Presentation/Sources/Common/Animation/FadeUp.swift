import SwiftUI

/// 화면에 나타날 때 아래에서 위로 떠오르며 보여요. order가 클수록 늦게 시작해요.
private struct FadeUp: ViewModifier {
    let order: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isRevealed = false

    private static let offset: CGFloat = 24
    private static let duration: Double = 0.5
    private static let stagger: Double = 0.1

    func body(content: Content) -> some View {
        content
            .transaction { $0.animation = nil }
            .opacity(isRevealed ? 1 : 0)
            .visualEffect { [lift = isRevealed || reduceMotion ? 0 : Self.offset] content, _ in
                content.offset(y: lift)
            }
            .animation(.easeOut(duration: Self.duration).delay(Double(order) * Self.stagger), value: isRevealed)
            .onAppear { isRevealed = true }
    }
}

extension View {
    func fadeUp(order: Int = 0) -> some View {
        modifier(FadeUp(order: order))
    }
}
