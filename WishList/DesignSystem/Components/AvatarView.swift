import SwiftUI

/// 丸いアバター。写真、名前の頭文字、人の絵の順に、あるものを出す。
struct AvatarView: View {
    let initial: String?
    let photo: CGImage?
    let frameColor: ProfileFrameColor
    let size: CGFloat
    let frameWidth: CGFloat
    /// 写真がないときの地の色。
    var background = AppColor.surface

    var body: some View {
        ZStack {
            background
            if let photo {
                Image(decorative: photo, scale: 1)
                    .resizable()
                    .scaledToFill()
            } else if let initial {
                Text(initial)
                    .font(AppFont.screenTitle.font(scale: size / 76))
            } else {
                Image(systemName: "person")
                    .font(.system(size: size * 0.38))
            }
        }
        .foregroundStyle(AppColor.textStrong)
        // 円の大きさが決まっているので、文字だけを大きくしない。
        .dynamicTypeSize(.large)
        .frame(width: size, height: size)
        .clipShape(.circle)
        .overlay { Circle().strokeBorder(frameColor.color, lineWidth: frameWidth) }
        .contentShape(.circle)
    }
}

/// 画面の右上に置く、プロフィールを開くアバター。
struct AvatarButton: View {
    let viewModel: ProfileViewModel
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            AvatarView(
                initial: viewModel.profile.initial,
                photo: viewModel.photoImage,
                frameColor: viewModel.profile.frameColor,
                size: AppSize.minimumTapTarget,
                frameWidth: 2,
                background: AppColor.accentSoft
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("プロフィール")
        .accessibilityValue(viewModel.profile.name)
    }
}

extension ProfileFrameColor {
    /// 本の色と同じ名前のものは、同じ色を使う。
    private var theme: BookThemeColor {
        switch self {
        case .dustyPink: .dustyPink
        case .sage: .sage
        case .beige: .beige
        }
    }

    var color: Color { theme.cover }
    var displayName: String { theme.displayName }
}

#Preview {
    HStack {
        AvatarView(initial: "A", photo: nil, frameColor: .dustyPink, size: 88, frameWidth: 5)
        AvatarView(initial: nil, photo: nil, frameColor: .sage, size: 88, frameWidth: 5)
        AvatarView(initial: "あ", photo: nil, frameColor: .beige, size: 44, frameWidth: 2, background: AppColor.accentSoft)
    }
    .padding()
}
