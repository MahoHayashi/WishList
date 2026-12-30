import SwiftUI

/// 主要ボタン。1画面に1つだけ置く。
///
/// 画面の中に置くときは`.primary`、右上の「完了」「保存」には`.primaryNavigation`を使う。
struct PrimaryButtonStyle: ButtonStyle {
    enum Placement {
        /// 画面の中。塗りで表示する。
        case content
        /// 画面の右上。iOS 26以降はLiquid Glass、それより前は塗りで表示する。
        case navigation
    }

    let placement: Placement

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AppFont.button.font)
            .foregroundStyle(isEnabled ? AppColor.textStrong : AppColor.textSub)
            .padding(.horizontal, AppSpacing.cardPadding)
            .frame(minWidth: AppSize.primaryButtonMinWidth, minHeight: AppSize.minimumTapTarget)
            .contentShape(.capsule)
            .modifier(PrimaryButtonBackground(
                placement: placement,
                color: isEnabled ? AppColor.accent : AppColor.track,
                isPressed: configuration.isPressed
            ))
    }
}

private struct PrimaryButtonBackground: ViewModifier {
    let placement: PrimaryButtonStyle.Placement
    let color: Color
    let isPressed: Bool

    func body(content: Content) -> some View {
        if #available(iOS 26, *), placement == .navigation {
            // 押したときの反応はガラスに含まれるので付けない。
            content.glassEffect(.regular.tint(color).interactive(), in: .capsule)
        } else {
            content
                .background(color, in: .capsule)
                .opacity(isPressed ? 0.7 : 1)
        }
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    /// 画面の中に置く主要ボタン。
    static var primary: PrimaryButtonStyle { PrimaryButtonStyle(placement: .content) }
    /// 画面の右上に置く「完了」「保存」。
    static var primaryNavigation: PrimaryButtonStyle { PrimaryButtonStyle(placement: .navigation) }
}

#Preview {
    VStack {
        Button("完了") {}.buttonStyle(.primaryNavigation)
        Button("完了") {}.buttonStyle(.primaryNavigation).disabled(true)
        Button("本を作る") {}.buttonStyle(.primary)
        Button("押せないとき") {}.buttonStyle(.primary).disabled(true)
    }
    .padding()
    .background(AppColor.background)
}
