import UIKit

/// 견종·나이 단계·자세별 픽셀 이미지예요. `Pets` 에셋 폴더에 `{견종}_{단계}_{자세}` 이름으로 들어 있어요.
public enum PetSprite {
    public static func image(named name: String) -> UIImage? {
        UIImage(named: name, in: .module, with: nil)
    }
}
