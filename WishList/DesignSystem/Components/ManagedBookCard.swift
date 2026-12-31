import SwiftUI

/// 本棚の外にある本1冊。左に表紙、右に名前、説明、操作のボタンを並べる。
///
/// `open`を渡すと、表紙と名前を押して本を開ける。
struct ManagedBookCard<Actions: View>: View {
    let title: String
    let theme: BookThemeColor
    let decoration: BookDecoration
    let note: String
    var open: (() -> Void)?
    @ViewBuilder let actions: Actions

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var plainTitle: String { title.replacing("\n", with: "") }

    var body: some View {
        // 文字が大きいときは、表紙の横に入らないので縦に並べる。
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppSpacing.cardGap))
            : AnyLayout(HStackLayout(spacing: AppSpacing.cardPadding))
        layout {
            BookCoverPreview(title: title, theme: theme, decoration: decoration)
                .accessibilityHidden(true)
                .contentShape(.rect)
                // 名前のボタンと同じ操作なので、読み上げでは名前だけを出す。
                .onTapGesture { open?() }
            VStack(alignment: .leading, spacing: AppSpacing.formInner) {
                if let open {
                    Button(action: open) {
                        HStack(spacing: 4) {
                            name
                            Image(systemName: "chevron.right")
                                .font(AppFont.caption.font)
                                .foregroundStyle(AppColor.textSub)
                        }
                        .frame(minHeight: AppSize.minimumTapTarget)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(plainTitle)
                    .accessibilityHint("本を開く")
                } else {
                    name.accessibilityAddTraits(.isHeader)
                }
                Text(note)
                    .font(AppFont.caption.font)
                    .foregroundStyle(AppColor.textSub)
                Spacer(minLength: 0)
                actions
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(AppSpacing.cardPadding)
        .background(AppColor.surface, in: .rect(cornerRadius: AppRadius.card))
        .overlay { RoundedRectangle(cornerRadius: AppRadius.card).strokeBorder(AppColor.line) }
    }

    private var name: some View {
        Text(plainTitle)
            .font(AppFont.itemTitle.font)
            .foregroundStyle(AppColor.textStrong)
            .multilineTextAlignment(.leading)
            .lineLimit(2)
    }
}

#Preview {
    ManagedBookCard(title: "夏休みにしたい\n30のこと", theme: .sage, decoration: .bouquet, note: "2027.01.01にアーカイブ", open: {}) {
        Button("本棚に戻す") {}.buttonStyle(.primary)
    }
    .padding()
    .background(AppColor.background)
}
