import SwiftUI

/// 本を開いた画面。`NavigationStack`の中に表示する。
struct BookDetailView: View {
    let book: WishBook
    let dependencies: AppDependencies
    /// 削除を確認し、この画面が閉じ終わってから呼ぶ。
    let delete: () -> Void

    /// Bingoの一覧から開いたBingo。
    private let bingoCardID: UUID?

    @State private var chapter: BookChapter
    @State private var wishListViewModel: WishListViewModel
    @State private var isEditing = false
    @State private var isConfirmingDeletion = false
    @State private var isDeleting = false
    @Environment(\.dismiss) private var dismiss

    /// `bingoCardID`を渡すと、Bingoの章の、そのBingoのページから始める。
    init(
        book: WishBook,
        bingoCardID: UUID? = nil,
        dependencies: AppDependencies,
        delete: @escaping () -> Void
    ) {
        self.bingoCardID = bingoCardID
        _chapter = State(initialValue: bingoCardID == nil ? .wishList : .bingo)
        self.book = book
        self.dependencies = dependencies
        self.delete = delete
        _wishListViewModel = State(initialValue: WishListViewModel(
            bookID: book.id,
            wishClient: dependencies.wishClient,
            categoryClient: dependencies.categoryClient,
            memoryClient: dependencies.memoryClient,
            photoClient: dependencies.photoClient,
            sortPreferenceClient: dependencies.sortPreferenceClient
        ))
    }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            BookPageView(theme: book.themeColor) {
                switch chapter {
                case .wishList:
                    WishListView(
                        book: book,
                        viewModel: wishListViewModel,
                        dependencies: dependencies,
                        editBook: { isEditing = true },
                        deleteBook: { isConfirmingDeletion = true }
                    )
                case .bingo: BingoView(book: book, cardID: bingoCardID, dependencies: dependencies)
                }
            }
            // 付箋は本の下から出ているように見せる。
            .zIndex(1)
            ChapterTabs(selection: $chapter, selectedColor: book.themeColor.cover)
        }
        .padding(.leading, 10)
        .padding(.vertical, AppSpacing.cardGap)
        .background(AppColor.background)
        .navigationTitle(book.title)
        .navigationBarTitleDisplayMode(.inline)
        .backButtonWithoutTitle()
        .fullScreenCover(isPresented: $isEditing) {
            BookCreationView(editing: book, bookClient: dependencies.bookClient)
        }
        .alert("この本を削除しますか？", isPresented: $isConfirmingDeletion) {
            Button("削除する", role: .destructive) {
                isDeleting = true
                dismiss()
            }
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text("「\(book.title.replacing("\n", with: ""))」のWish、写真、コメント、Bingoもすべて削除され、元に戻せません。")
        }
        .onDisappear {
            // 先に削除すると、閉じる途中の画面から中身が消えて見える。
            if isDeleting { delete() }
        }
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

extension View {
    /// 戻るボタンに前の画面の名前を付けず、矢印だけにする。
    func backButtonWithoutTitle() -> some View { modifier(BackButtonWithoutTitle()) }
}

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
                    delete: {}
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
