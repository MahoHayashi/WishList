import SwiftUI

/// 本棚。
struct HomeView: View {
    @State private var viewModel: HomeViewModel
    @State private var isCreatingBook = false
    /// 作ったばかりの本。本棚に並んだら、見える位置まで動かす。
    @State private var createdBookID: UUID?
    /// 開いている本。`nil`は本棚を表示している。
    @State private var openedBookID: UUID?
    @State private var isShowingArchive = false
    @State private var isShowingTrash = false
    @Environment(\.scenePhase) private var scenePhase
    private let dependencies: AppDependencies

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
        _viewModel = State(initialValue: HomeViewModel(
            bookClient: dependencies.bookClient,
            wishClient: dependencies.wishClient
        ))
    }

    var body: some View {
        NavigationStack {
            shelf
                .toolbar(.hidden, for: .navigationBar)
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
                    }
                }
                .navigationDestination(isPresented: $isShowingArchive) {
                    ArchivedBooksView(dependencies: dependencies)
                }
                .navigationDestination(isPresented: $isShowingTrash) {
                    TrashView(bookClient: dependencies.bookClient)
                }
        }
        .tint(AppColor.textStrong)
        // 本を開いている間も変更を受け取れるよう、NavigationStackの外側に付ける。
        .task(id: viewModel.attempt) { await viewModel.observe() }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { Task { await viewModel.deleteExpiredBooks() } }
        }
        .bookActionAlert($viewModel.actionError)
    }

    private var shelf: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.section) {
                Text("My WishList")
                    .font(AppFont.screenTitle.font)
                    .foregroundStyle(AppColor.textStrong)
                    .frame(minHeight: AppSize.minimumTapTarget)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.leading, AppSpacing.screenHorizontal)
                    // 右上の「＋」と重ならないようにする。
                    .padding(.trailing, AppSpacing.screenHorizontal + AppSize.minimumTapTarget + AppSpacing.cardGap)
                // 本棚は画面の端まで広げるため、左右の余白は中身ごとに付ける。
                content
                if viewModel.phase == .loaded { managementLinks }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, AppSpacing.section)
        }
        .overlay(alignment: .topTrailing) {
            if viewModel.phase == .loaded {
                CircleIconButton(systemImage: "plus", label: "本を作る") { isCreatingBook = true }
                    .padding(.trailing, AppSpacing.screenHorizontal)
            }
        }
        .background(AppColor.background)
        .fullScreenCover(isPresented: $isCreatingBook) {
            BookCreationView(bookClient: dependencies.bookClient) { createdBookID = $0 }
        }
    }

    /// プロフィールの画面ができるまでの、Archived Booksとゴミ箱の入口。本があるものだけ出す。
    private var managementLinks: some View {
        VStack(spacing: AppSpacing.formInner) {
            if viewModel.archivedBookCount > 0 {
                managementLink("Archived Books", systemImage: "archivebox", count: viewModel.archivedBookCount) {
                    isShowingArchive = true
                }
            }
            if viewModel.trashedBookCount > 0 {
                managementLink("ゴミ箱", systemImage: "trash", count: viewModel.trashedBookCount) {
                    isShowingTrash = true
                }
            }
        }
        .padding(.horizontal, AppSpacing.screenHorizontal)
    }

    private func managementLink(
        _ title: String, systemImage: String, count: Int, open: @escaping () -> Void
    ) -> some View {
        Button(action: open) {
            HStack(spacing: AppSpacing.formInner) {
                Image(systemName: systemImage)
                Text(title)
                Spacer()
                Text("\(count)冊")
                    .font(AppFont.caption.font)
                    .foregroundStyle(AppColor.textSub)
                Image(systemName: "chevron.right")
                    .font(AppFont.caption.font)
                    .foregroundStyle(AppColor.textSub)
            }
            .font(AppFont.button.font)
            .foregroundStyle(AppColor.text)
            .padding(.horizontal, AppSpacing.cardPadding)
            .frame(minHeight: AppSize.inputHeight)
            .background(AppColor.surface, in: .rect(cornerRadius: AppRadius.input))
            .overlay { RoundedRectangle(cornerRadius: AppRadius.input).strokeBorder(AppColor.line) }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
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
            BookshelfSection(
                title: "Personal Books",
                books: viewModel.personalBooks,
                createdBookID: createdBookID,
                progress: viewModel.progress(of:),
                open: { openedBookID = $0.id }
            )
        }
    }
}

/// 見出しと冊数の付いた、本の並び。
private struct BookshelfSection: View {
    let title: String
    let books: [WishBook]
    let createdBookID: UUID?
    let progress: (WishBook) -> WishProgress
    let open: (WishBook) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 作った本が本棚に並ぶまでは`nil`。
    private var bookToReveal: UUID? {
        books.contains { $0.id == createdBookID } ? createdBookID : nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    heading
                    Spacer()
                    count
                }
                VStack(alignment: .leading) {
                    heading
                    count
                }
            }
            .padding(.horizontal, AppSpacing.screenHorizontal)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    LazyHStack(spacing: AppSpacing.shelfBook) {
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
                            .containerRelativeFrame(.horizontal) { width, _ in
                                AppSize.shelfBookWidth(in: width)
                            }
                        }
                    }
                    .padding(.horizontal, AppSpacing.screenHorizontal)
                }
                .scrollIndicators(.hidden)
                // 2冊までは画面に収まるので、横に動かないようにする。
                .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                // 本の影が切れないようにする。
                .scrollClipDisabled()
                .onChange(of: bookToReveal, initial: true) { _, id in
                    guard let id else { return }
                    withAnimation(reduceMotion ? nil : .easeOut) {
                        proxy.scrollTo(id, anchor: .center)
                    }
                }
            }
        }
    }

    private var heading: some View {
        Text(title)
            .font(AppFont.sectionTitle.font)
            .foregroundStyle(AppColor.text)
    }

    private var count: some View {
        Text(books.count == 1 ? "1 book" : "\(books.count) books")
            .font(AppFont.caption.font)
            .foregroundStyle(AppColor.textSub)
    }
}

#if DEBUG
#Preview("本があるとき") {
    let books = WishBook.samples
    HomeView(dependencies: .preview(books: books, wishes: Wish.samples(for: books)))
}

#Preview("2冊のとき") {
    let books = Array(WishBook.samples.prefix(2))
    HomeView(dependencies: .preview(books: books, wishes: Wish.samples(for: books)))
}

#Preview("0冊のとき") {
    HomeView(dependencies: .preview())
}

#Preview("読み込みに失敗") {
    let preview = AppDependencies.preview()
    HomeView(dependencies: AppDependencies(
        bookClient: BookClient(
            observe: { AsyncThrowingStream { $0.finish(throwing: DomainError.storage) } },
            save: { _ in },
            delete: { _ in },
            deleteExpired: { _ in }
        ),
        wishClient: preview.wishClient,
        categoryClient: preview.categoryClient,
        memoryClient: preview.memoryClient,
        bingoClient: preview.bingoClient,
        photoClient: preview.photoClient,
        calendarFilterClient: .preview
    ))
}

#Preview("文字サイズ最大") {
    let books = WishBook.samples
    HomeView(dependencies: .preview(books: books, wishes: Wish.samples(for: books)))
        .dynamicTypeSize(.accessibility5)
}
#endif
