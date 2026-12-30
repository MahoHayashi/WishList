import SwiftUI

/// 本を開いた画面。`NavigationStack`の中に表示する。
struct BookDetailView: View {
    let book: WishBook
    let dependencies: AppDependencies
    let moveToTrash: () -> Void

    @State private var isEditing = false
    @State private var isConfirmingTrash = false

    var body: some View {
        BookPageView(theme: book.themeColor) {
            WishListView(book: book, dependencies: dependencies)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, AppSpacing.cardGap)
        .background(AppColor.background)
        .navigationTitle(book.title)
        .navigationBarTitleDisplayMode(.inline)
        .modifier(BackButtonWithoutTitle())
        .fullScreenCover(isPresented: $isEditing) {
            BookCreationView(editing: book, bookClient: dependencies.bookClient)
        }
        .alert("この本をゴミ箱に入れますか？", isPresented: $isConfirmingTrash) {
            Button("ゴミ箱に入れる", role: .destructive, action: moveToTrash)
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text("\(WishBook.trashRetentionDays)日以内なら、ゴミ箱から元に戻せます。")
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("本を編集", systemImage: "pencil") { isEditing = true }
                    Button("ゴミ箱に入れる", systemImage: "trash", role: .destructive) { isConfirmingTrash = true }
                } label: {
                    Label("本の操作", systemImage: "ellipsis")
                }
            }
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
            let wishes = isEmpty ? [] : Wish.detailSamples(for: book, categories: categories)
            NavigationStack {
                BookDetailView(
                    book: book,
                    dependencies: .preview(wishes: wishes, categories: categories, memories: WishMemory.samples(for: wishes)),
                    moveToTrash: {}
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
