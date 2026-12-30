import SwiftUI

/// 本を開いた画面。`NavigationStack`の中に表示する。
struct BookDetailView: View {
    let book: WishBook
    let wishClient: WishClient
    let categoryClient: CategoryClient

    var body: some View {
        BookPageView(theme: book.themeColor) {
            WishListView(book: book, wishClient: wishClient, categoryClient: categoryClient)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, AppSpacing.cardGap)
        .background(AppColor.background)
        .navigationTitle(book.title)
        .navigationBarTitleDisplayMode(.inline)
        .modifier(BackButtonWithoutTitle())
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(book.title.replacing("\n", with: ""))
                    .font(AppFont.bookNavigationTitle.font)
                    .foregroundStyle(AppColor.textStrong)
                    .lineLimit(1)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .accessibilityAddTraits(.isHeader)
            }
        }
    }
}

/// 戻るボタンに前の画面の名前を付けず、矢印だけにする。
private struct BackButtonWithoutTitle: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            // 最初から矢印だけになる。editorにすると、本のタイトルが左に寄る。
            content
        } else {
            content.toolbarRole(.editor)
        }
    }
}

#if DEBUG
private struct BookDetailPreview: View {
    var isEmpty = false

    var body: some View {
        if let book = WishBook.samples.first, let categories = try? Category.presets(for: book.id) {
            NavigationStack {
                BookDetailView(
                    book: book,
                    wishClient: .preview(isEmpty ? [] : Wish.detailSamples(for: book, categories: categories)),
                    categoryClient: .preview(categories)
                )
            }
        }
    }
}

#Preview("Wishがあるとき") {
    BookDetailPreview()
}

#Preview("0件のとき") {
    BookDetailPreview(isEmpty: true)
}

#Preview("文字サイズ最大") {
    BookDetailPreview()
        .dynamicTypeSize(.accessibility5)
}
#endif
