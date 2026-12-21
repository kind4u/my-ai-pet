import DesignSystem
import Domain
import SwiftUI

enum PetPose: String {
    case stand, lie, eat
}

/// 이미지가 아직 없는 견종(앱보다 서버에 먼저 추가된 견종 등)은 발바닥 아이콘으로 대신해요.
struct PetImage: View {
    let breedCode: String
    let stage: LifeStage
    var pose: PetPose = .stand

    var body: some View {
        if let image = PetSprite.image(named: Self.assetName(breed: breedCode, stage: stage, pose: pose)) {
            Image(uiImage: image)
                .resizable()
                .interpolation(.none)
                .scaledToFit()
                .accessibilityHidden(true)
        } else {
            Image(systemName: "pawprint.fill")
                .resizable()
                .scaledToFit()
                .padding(16)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
    }

    static func assetName(breed: String, stage: LifeStage, pose: PetPose) -> String {
        "\(breed)_\(assetStage(stage))_\(pose.rawValue)"
    }

    /// 이미지 파일은 young 단계를 juvenile로 써요.
    private static func assetStage(_ stage: LifeStage) -> String {
        switch stage {
        case .young: "juvenile"
        default: stage.rawValue
        }
    }
}
