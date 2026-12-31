import SwiftUI

/// 本を開いた画面。`NavigationStack`の中に表示する。
struct BookDetailView: View {
    let book: WishBook
    let dependencies: AppDependencies
    let setArchived: (Bool) -> Void
    let moveToTrash: () -> Void

    /// Bingoの一覧から開いたBingo。
    private let bingoCardID: UUID?

    @State private var chapter: BookChapter
    @State private var wishListViewModel: WishListViewModel
    @State private var isEditing = false
    @State private var isConfirmingTrash = false

    /// `bingoCardID`を渡すと、Bingoの章の、そのBingoのページから始める。
    init(
        book: WishBook,
        bingoCardID: UUID? = nil,
        dependencies: AppDependencies,
        setArchived: @escaping (Bool) -> Void,
        moveToTrash: @escaping () -> Void
    ) {
        self.bingoCardID = bingoCardID
        _chapter = State(initialValue: bingoCardID == nil ? .wishList : .bingo)
        self.book = book
        self.dependencies = dependencies
        self.setArchived = setArchived
        self.moveToTrash = moveToTrash
        _wishListViewModel = State(initialValue: WishListViewModel(
            bookID: book.id,
            wishClient: dependencies.wishClient,
            categoryClient: dependencies.categoryClient,
            memoryClient: dependencies.memoryClient,
            photoClient: dependencies.photoClient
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
                        setArchived: setArchived,
                        trashBook: { isConfirmingTrash = true }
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
                    setArchived: { _ in },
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
