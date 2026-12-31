import SwiftUI

/// アイコンだけの丸ボタン。戻る、閉じる、追加に使う。
///
/// iOS 26以降はLiquid Glass、それより前は塗りと枠で表示する。
struct CircleIconButton: View {
    let systemImage: String
    /// VoiceOverで読み上げる名前
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            CircleIconLabel(systemImage: systemImage)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// 丸ボタンの見た目。`Menu`のように、ボタン以外で開くものにも使う。
struct CircleIconLabel: View {
    let systemImage: String

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 17, weight: .regular))
            .foregroundStyle(AppColor.textStrong)
            .frame(width: AppSize.minimumTapTarget, height: AppSize.minimumTapTarget)
            .contentShape(.circle)
            .modifier(CircleGlassBackground())
    }
}

private struct CircleGlassBackground: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            // 縁と影はガラスに含まれるので付けない。
            content.glassEffect(.regular.interactive(), in: .circle)
        } else {
            content
                .background(AppColor.surface, in: .circle)
                .overlay { Circle().strokeBorder(AppColor.line) }
                .appShadow(.navigationButton)
        }
    }
}

#Preview {
    HStack {
        CircleIconButton(systemImage: "xmark", label: "閉じる") {}
        CircleIconButton(systemImage: "chevron.left", label: "戻る") {}
        CircleIconButton(systemImage: "plus", label: "本を作る") {}
    }
    .padding()
    .background(AppColor.background)
}
