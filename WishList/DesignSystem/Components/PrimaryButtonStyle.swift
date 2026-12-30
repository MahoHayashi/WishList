import SwiftUI

/// 主要ボタン。1画面に1つだけ置く。
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AppFont.button.font)
            .foregroundStyle(AppColor.textStrong)
            .padding(.horizontal, AppSpacing.cardPadding)
            .frame(minWidth: AppSize.primaryButtonMinWidth, minHeight: AppSize.minimumTapTarget)
            .background(isEnabled ? AppColor.accent : AppColor.track, in: .capsule)
            .contentShape(.capsule)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { PrimaryButtonStyle() }
}

#Preview {
    VStack {
        Button("完了") {}
        Button("本を作る") {}
        Button("押せないとき") {}.disabled(true)
    }
    .buttonStyle(.primary)
    .padding()
    .background(AppColor.background)
}
