import SwiftUI

/// 라이트 모드는 발바닥 갈색과 주황, 다크 모드는 어두운 배경에서 잘 보이는 밝은 주황이에요.
public enum Brand {
    public static let primary = DesignSystemAsset.brandPrimary.swiftUIColor
    public static let onPrimary = DesignSystemAsset.brandOnPrimary.swiftUIColor
    public static let accent = DesignSystemAsset.brandAccent.swiftUIColor
    public static let surface = DesignSystemAsset.brandSurface.swiftUIColor
}

public struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(Brand.onPrimary)
            .background(RoundedRectangle(cornerRadius: 14).fill(Brand.primary))
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4)
            .contentShape(RoundedRectangle(cornerRadius: 14))
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    public static var primary: PrimaryButtonStyle { PrimaryButtonStyle() }
}

/// 꼬리 쪽 아래 모서리는 덜 둥글게 하고, 그 모서리에서 꼬리가 바깥으로 휘어져 나와요.
public struct BubbleShape: Shape {
    public enum Tail: Sendable { case none, bottomLeading, bottomTrailing }

    public static let tailWidth: CGFloat = 6

    public var tail: Tail
    public var cornerRadius: CGFloat

    public init(tail: Tail, cornerRadius: CGFloat = 16) {
        self.tail = tail
        self.cornerRadius = cornerRadius
    }

    public func path(in rect: CGRect) -> Path {
        let w = Self.tailWidth
        switch tail {
        case .none:
            return RoundedRectangle(cornerRadius: cornerRadius).path(in: rect)

        case .bottomTrailing:
            let body = CGRect(x: rect.minX, y: rect.minY, width: rect.width - w, height: rect.height)
            let bubble = UnevenRoundedRectangle(
                topLeadingRadius: cornerRadius, bottomLeadingRadius: cornerRadius,
                bottomTrailingRadius: 4, topTrailingRadius: cornerRadius
            ).path(in: body)
            var tailPath = Path()
            tailPath.move(to: CGPoint(x: body.maxX, y: body.maxY - 16))
            tailPath.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY), control: CGPoint(x: body.maxX, y: rect.maxY - 4))
            tailPath.addQuadCurve(to: CGPoint(x: body.maxX - 14, y: body.maxY), control: CGPoint(x: body.maxX - 4, y: rect.maxY))
            tailPath.closeSubpath()
            return bubble.union(tailPath)

        case .bottomLeading:
            let body = CGRect(x: rect.minX + w, y: rect.minY, width: rect.width - w, height: rect.height)
            let bubble = UnevenRoundedRectangle(
                topLeadingRadius: cornerRadius, bottomLeadingRadius: 4,
                bottomTrailingRadius: cornerRadius, topTrailingRadius: cornerRadius
            ).path(in: body)
            var tailPath = Path()
            tailPath.move(to: CGPoint(x: body.minX, y: body.maxY - 16))
            tailPath.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY), control: CGPoint(x: body.minX, y: rect.maxY - 4))
            tailPath.addQuadCurve(to: CGPoint(x: body.minX + 14, y: body.maxY), control: CGPoint(x: body.minX + 4, y: rect.maxY))
            tailPath.closeSubpath()
            return bubble.union(tailPath)
        }
    }
}
