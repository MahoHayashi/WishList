import SwiftUI

/// アーカイブした本の一覧。`NavigationStack`の中に表示する。
struct ArchivedBooksView: View {
    @State private var viewModel: ArchivedBooksViewModel
    @State private var openedBookID: UUID?
    private let dependencies: AppDependencies

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
        _viewModel = State(initialValue: ArchivedBooksViewModel(bookClient: dependencies.bookClient))
    }

    var body: some View {
        ScrollView {
            content
                .frame(maxWidth: .infinity)
                .padding(AppSpacing.screenHorizontal)
        }
        .background(AppColor.background)
        .navigationTitle("Archived Books")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Archived Books")
                    .font(AppFont.bookNavigationTitle.font)
                    .foregroundStyle(AppColor.textStrong)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .navigationDestination(item: $openedBookID) { id in
            // idから引くことで、本を編集したときに開いている画面にも反映される。
            if let book = viewModel.book(id: id) {
                BookDetailView(
                    book: book,
                    dependencies: dependencies,
                    setArchived: { isArchived in
                        openedBookID = nil
                        Task { await viewModel.setArchived(isArchived, book) }
                    },
                    moveToTrash: {
                        openedBookID = nil
                        Task { await viewModel.moveToTrash(book) }
                    }
                )
                // 本を開くと一覧の購読が止まるので、開いている間はこちらで受け取る。
                .task(id: viewModel.attempt) { await viewModel.observe() }
            }
        }
        .bookActionAlert($viewModel.actionError)
        .task(id: viewModel.attempt) { await viewModel.observe() }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.phase {
        case .loading:
            // 端末内の読み込みはすぐ終わるため、ちらつく表示は出さない。
            EmptyView()
        case .failed(let message):
            ErrorRetryView(message: message, retry: viewModel.retry)
        case .loaded where viewModel.books.isEmpty:
            Text("アーカイブした本はありません")
                .font(AppFont.input.font)
                .foregroundStyle(AppColor.textSub)
                .padding(.top, AppSpacing.emptyStateTop)
        case .loaded:
            VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
                Text("アーカイブした本は、BingoとCalendarのタブにも表示されません。")
                    .font(AppFont.caption.font)
                    .foregroundStyle(AppColor.textSub)
                ForEach(viewModel.books) { book in
                    ManagedBookCard(
                        title: book.title,
                        theme: book.themeColor,
                        decoration: book.decoration,
                        note: viewModel.archivedDate(of: book).map { "\($0.displayText)にアーカイブ" } ?? "",
                        open: { openedBookID = book.id }
                    ) {
                        Button("本棚に戻す") { Task { await viewModel.setArchived(false, book) } }
                            .buttonStyle(.primary)
                            .accessibilityLabel("\(book.title.replacing("\n", with: ""))を本棚に戻す")
                    }
                }
            }
        }
    }
}

#if DEBUG
#Preview("本があるとき") {
    let books = WishBook.samples.map { book in
        var book = book
        book.archivedAt = .now
        return book
    }
    NavigationStack { ArchivedBooksView(dependencies: .preview(books: books)) }
}

#Preview("空のとき") {
    NavigationStack { ArchivedBooksView(dependencies: .preview()) }
}

#Preview("文字サイズ最大") {
    let books = WishBook.samples.map { book in
        var book = book
        book.archivedAt = .now
        return book
    }
    NavigationStack { ArchivedBooksView(dependencies: .preview(books: books)) }
        .dynamicTypeSize(.accessibility5)
}
#endif
