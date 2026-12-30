import SwiftUI

/// アイコンだけの丸ボタン。戻る、閉じる、追加に使う。
struct CircleIconButton: View {
    let systemImage: String
    /// VoiceOverで読み上げる名前
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .regular))
                .foregroundStyle(AppColor.textStrong)
                .frame(width: AppSize.minimumTapTarget, height: AppSize.minimumTapTarget)
                .background(AppColor.surface, in: .circle)
                .overlay { Circle().strokeBorder(AppColor.line) }
                .contentShape(.circle)
                .appShadow(.navigationButton)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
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
