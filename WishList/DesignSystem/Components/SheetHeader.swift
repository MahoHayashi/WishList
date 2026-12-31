import SwiftUI

/// 作成画面とシートの上部。左に閉じる、中央に画面名、右に「完了」「保存」を置く。
///
/// 選ぶとすぐに閉じるシートでは、`submitTitle`を省いて右のボタンを出さない。
struct SheetHeader: View {
    let title: String
    var titleFont = AppFont.sheetTitle
    var submitTitle: String?
    var canSubmit = true
    let close: () -> Void
    var submit: () -> Void = {}

    var body: some View {
        HStack {
            CircleIconButton(systemImage: "xmark", label: "閉じる", action: close)
            Text(title)
                .font(titleFont.font)
                .foregroundStyle(AppColor.textStrong)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
            if let submitTitle {
                Button(submitTitle, action: submit)
                    .buttonStyle(.primaryNavigation)
                    .disabled(!canSubmit)
            } else {
                // 画面名を中央に置くため、閉じるボタンと同じ幅を空ける。
                Color.clear.frame(width: AppSize.minimumTapTarget, height: AppSize.minimumTapTarget)
            }
        }
        .padding(.horizontal, AppSpacing.screenHorizontal)
    }
}

/// 入力をまとめたシート。上部のボタンを固定し、入らない内容はスクロールする。
struct FormSheet<Content: View>: View {
    let header: SheetHeader
    /// 標準の文字サイズで、内容がちょうど入る高さ。
    let height: CGFloat
    let isSaving: Bool
    var errorTitle = "保存できませんでした"
    /// 保存などに失敗したときのメッセージ。
    @Binding var errorMessage: String?
    @ViewBuilder let content: Content

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.formItem) { content }
                .padding(AppSpacing.screenHorizontal)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .topBar(background: AppColor.surface) { header.padding(.top, AppSpacing.screenHorizontal) }
        .disabled(isSaving)
        .background(AppColor.surface)
        .interactiveDismissDisabled(isSaving)
        // 文字が大きいときは、最初から画面いっぱいに出す。
        .presentationDetents(dynamicTypeSize > .xLarge ? [.large] : [.height(height), .large])
        .presentationDragIndicator(.hidden)
        .alert(
            errorTitle,
            isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
        ) {
            Button("OK") {}
        } message: {
            Text(errorMessage ?? "")
        }
    }
}
