import SwiftUI

/// 本棚。
struct HomeView: View {
    @State private var viewModel: HomeViewModel
    @State private var isCreatingBook = false
    /// 作ったばかりの本。本棚に並んだら、見える位置まで動かす。
    @State private var createdBookID: UUID?
    /// 開いている本。`nil`は本棚を表示している。
    @State private var openedBookID: UUID?
    @State private var searchViewModel: HomeSearchViewModel
    @State private var isShowingProfile = false
    @State private var isReordering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let dependencies: AppDependencies
    private let profileViewModel: ProfileViewModel

    init(dependencies: AppDependencies, profileViewModel: ProfileViewModel) {
        self.profileViewModel = profileViewModel
        self.dependencies = dependencies
        _viewModel = State(initialValue: HomeViewModel(
            bookClient: dependencies.bookClient,
            wishClient: dependencies.wishClient,
            sortPreferenceClient: dependencies.sortPreferenceClient
        ))
        _searchViewModel = State(initialValue: HomeSearchViewModel(
            wishClient: dependencies.wishClient,
            categoryClient: dependencies.categoryClient,
            memoryClient: dependencies.memoryClient,
            photoClient: dependencies.photoClient
        ))
    }

    var body: some View {
        NavigationStack {
            shelf
                .toolbar(.hidden, for: .navigationBar)
                .onAppear(perform: viewModel.reloadPreference)
                .profileDestination(
                    isPresented: $isShowingProfile, viewModel: profileViewModel, photoClient: dependencies.photoClient
                )
                .navigationDestination(item: $openedBookID) { id in
                    // idから引くことで、本を編集したときに開いている画面にも反映される。
                    if let book = viewModel.book(id: id) {
                        BookDetailView(book: book, dependencies: dependencies) {
                            Task { await viewModel.delete(book) }
                        }
                    }
                }
        }
        .tint(AppColor.textStrong)
        // 本を開いている間も変更を受け取れるよう、NavigationStackの外側に付ける。
        .task(id: viewModel.attempt) { await viewModel.observe() }
        .alert(
            "削除できませんでした",
            isPresented: Binding(
                get: { viewModel.deleteErrorMessage != nil },
                set: { if !$0 { viewModel.deleteErrorMessage = nil } }
            )
        ) {
            Button("OK") {}
        } message: {
            Text(viewModel.deleteErrorMessage ?? "")
        }
    }

    /// 作った本が本棚に並ぶまでは`nil`。
    private var bookToReveal: UUID? {
        viewModel.personalBooks.contains { $0.id == createdBookID } ? createdBookID : nil
    }

    private var shelf: some View {
        ScrollViewReader { proxy in
            shelfScroll
                .onChange(of: bookToReveal, initial: true) { _, id in
                    guard let id else { return }
                    withAnimation(reduceMotion ? nil : .easeOut) { proxy.scrollTo(id, anchor: .center) }
                }
        }
    }

    private var shelfScroll: some View {
        ScrollView {
            Group {
                if searchViewModel.isSearching, viewModel.phase == .loaded {
                    HomeSearchResults(viewModel: searchViewModel, books: viewModel.personalBooks, dependencies: dependencies)
                } else {
                    content
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, AppSpacing.section)
        }
        .scrollDismissesKeyboard(.immediately)
        // スクロールした内容が、時刻や電池の表示と重ならないようにする。
        .topBar { header }
        .background(AppColor.background)
        .fullScreenCover(isPresented: $isCreatingBook) {
            BookCreationView(bookClient: dependencies.bookClient) {
                createdBookID = $0
                searchViewModel.query = ""
            }
        }
        .sheet(isPresented: $isReordering) {
            ReorderSheet(
                title: "本の順番",
                items: viewModel.manuallySortedBooks,
                name: \.singleLineTitle,
                save: { viewModel.reorder($0) }
            ) { book in
                HStack(spacing: AppSpacing.formInner) {
                    BookColorMark(theme: book.themeColor)
                    Text(book.singleLineTitle)
                        .font(AppFont.itemTitle.font)
                        .foregroundStyle(AppColor.textStrong)
                }
            }
        }
    }

    private var header: some View {
        @Bindable var searchViewModel = searchViewModel
        let hasBooks = viewModel.phase == .loaded && !viewModel.personalBooks.isEmpty
        return VStack(spacing: AppSpacing.cardGap) {
            HStack(spacing: AppSpacing.formInner) {
                Text("My WishList")
                    .font(AppFont.screenTitle.font)
                    .foregroundStyle(AppColor.textStrong)
                    // 右のボタンの大きさは変わらないので、入る大きさまでにする。
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(maxWidth: .infinity, minHeight: AppSize.minimumTapTarget, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                if viewModel.phase == .loaded {
                    IconButtonGroup {
                        Button { isCreatingBook = true } label: { NavigationIcon(systemImage: "plus") }
                            .accessibilityLabel("本を作る")
                        if hasBooks { sortMenu }
                    }
                }
                AvatarButton(viewModel: profileViewModel) { isShowingProfile = true }
            }
            if hasBooks {
                SearchField(prompt: "Wishやカテゴリを検索する", text: $searchViewModel.query)
            }
        }
        .padding(.horizontal, AppSpacing.screenHorizontal)
    }

    private var sortMenu: some View {
        Menu {
            SortOptions(
                selection: viewModel.sortOrder, select: viewModel.setSortOrder, editManualOrder: { isReordering = true }
            )
        } label: {
            NavigationIcon(systemImage: "line.3.horizontal.decrease")
        }
        .accessibilityLabel("本の並び替え")
        .accessibilityValue(viewModel.sortOrder.displayName)
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.phase {
        case .loading:
            // 端末内の読み込みはすぐ終わるため、ちらつく表示は出さない。
            EmptyView()
        case .failed(let message):
            ErrorRetryView(message: message, retry: viewModel.retry)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, AppSpacing.screenHorizontal)
        case .loaded where viewModel.personalBooks.isEmpty:
            VStack(spacing: AppSpacing.cardPadding) {
                Text("まだ本がありません")
                    .font(AppFont.input.font)
                    .foregroundStyle(AppColor.textSub)
                    .multilineTextAlignment(.center)
                Button("本を作る") { isCreatingBook = true }
                    .buttonStyle(.primary)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, AppSpacing.screenHorizontal)
            .padding(.top, AppSpacing.emptyStateTop)
        case .loaded:
            Bookshelf(
                books: viewModel.personalBooks,
                progress: viewModel.progress(of:),
                open: {
                    viewModel.markOpened(bookID: $0.id)
                    openedBookID = $0.id
                }
            )
        }
    }
}

/// 冊数と、2列に並べた本。増えた本は下に続く。
private struct Bookshelf: View {
    let books: [WishBook]
    let progress: (WishBook) -> WishProgress
    let open: (WishBook) -> Void

    private let columns = [
        GridItem(
            .adaptive(minimum: AppSize.shelfBookMinWidth, maximum: AppSize.shelfBookMaxWidth),
            spacing: AppSpacing.shelfBook, alignment: .top
        )
    ]

    var body: some View {
        VStack(spacing: AppSpacing.cardGap) {
            Text(books.count == 1 ? "1 book" : "\(books.count) books")
                .font(AppFont.caption.font)
                .foregroundStyle(AppColor.textSub)
                .frame(maxWidth: .infinity, alignment: .trailing)

            LazyVGrid(columns: columns, alignment: .leading, spacing: AppSpacing.section) {
                ForEach(books) { book in
                    Button {
                        open(book)
                    } label: {
                        BookCoverView(
                            title: book.title,
                            theme: book.themeColor,
                            decoration: book.decoration,
                            period: book.period,
                            progress: progress(book)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("本を開く")
                }
            }
        }
        .padding(.horizontal, AppSpacing.screenHorizontal)
    }
}

#if DEBUG
private struct HomePreview: View {
    let dependencies: AppDependencies

    var body: some View {
        HomeView(dependencies: dependencies, profileViewModel: ProfileViewModel(dependencies: dependencies))
    }
}

#Preview("本があるとき") {
    let books = WishBook.samples
    HomePreview(dependencies: .preview(books: books, wishes: Wish.samples(for: books)))
}

#Preview("2冊のとき") {
    let books = Array(WishBook.samples.prefix(2))
    HomePreview(dependencies: .preview(books: books, wishes: Wish.samples(for: books)))
}

#Preview("本が多いとき") {
    HomePreview(dependencies: .preview(books: (0..<3).flatMap { _ in WishBook.samples }))
}

#Preview("0冊のとき") {
    HomePreview(dependencies: .preview())
}

#Preview("読み込みに失敗") {
    let preview = AppDependencies.preview()
    HomePreview(dependencies: AppDependencies(
        bookClient: BookClient(
            observe: { AsyncThrowingStream { $0.finish(throwing: DomainError.storage) } },
            save: { _ in },
            delete: { _ in }
        ),
        wishClient: preview.wishClient,
        categoryClient: preview.categoryClient,
        memoryClient: preview.memoryClient,
        bingoClient: preview.bingoClient,
        photoClient: preview.photoClient,
        calendarFilterClient: .preview,
        sortPreferenceClient: .inMemory(),
        profileClient: .inMemory(),
        reminderClient: .preview(),
        reminderSettingsClient: .inMemory()
    ))
}

#Preview("文字サイズ最大") {
    let books = WishBook.samples
    HomePreview(dependencies: .preview(books: books, wishes: Wish.samples(for: books)))
        .dynamicTypeSize(.accessibility5)
}
#endif
