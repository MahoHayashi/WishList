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
        NavigationIcon(systemImage: systemImage)
            .modifier(GlassBackground(shape: .circle))
    }
}

/// 地の色のないアイコン。`IconButtonGroup`の中に並べる。
struct NavigationIcon: View {
    let systemImage: String

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 17, weight: .regular))
            .foregroundStyle(AppColor.textStrong)
            .frame(width: AppSize.minimumTapTarget, height: AppSize.minimumTapTarget)
            .contentShape(.circle)
    }
}

/// いくつかのアイコンのボタンを、1つのカプセルにまとめたもの。
struct IconButtonGroup<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: 0) { content }
            .buttonStyle(.plain)
            .modifier(GlassBackground(shape: .capsule))
    }
}

private struct GlassBackground<S: InsettableShape>: ViewModifier {
    let shape: S

    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            // 縁と影はガラスに含まれるので付けない。
            content.glassEffect(.regular.interactive(), in: shape)
        } else {
            content
                .background(AppColor.surface, in: shape)
                .overlay { shape.strokeBorder(AppColor.line) }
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
