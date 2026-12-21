import UIKit

/// 견종·나이 단계·자세별 픽셀 이미지예요. `Pets` 에셋 폴더에 `{견종}_{단계}_{자세}` 이름으로 들어 있어요.
public enum PetSprite {
    public static func image(named name: String) -> UIImage? {
        UIImage(named: name, in: .module, with: nil)
    }
}

/// 입양 장소 건물 이미지예요. `Buildings` 에셋 폴더에 서버의 입양 장소 코드 이름으로 들어 있어요.
public enum BuildingSprite {
    public static func image(sourceCode: String) -> UIImage? {
        UIImage(named: "Buildings/\(sourceCode)", in: .module, with: nil)
    }
}
