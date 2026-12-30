import SwiftUI

/// 本棚。
struct HomeView: View {
    @State private var viewModel: HomeViewModel
    @State private var isCreatingBook = false
    /// 作ったばかりの本。本棚に並んだら、見える位置まで動かす。
    @State private var createdBookID: UUID?
    private let bookClient: BookClient

    init(bookClient: BookClient, wishClient: WishClient) {
        self.bookClient = bookClient
        _viewModel = State(initialValue: HomeViewModel(bookClient: bookClient, wishClient: wishClient))
    }

    var body: some View {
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
            BookCreationView(bookClient: bookClient) { createdBookID = $0 }
        }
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
                progress: viewModel.progress(of:)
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
                            BookCoverView(
                                title: book.title,
                                theme: book.themeColor,
                                decoration: book.decoration,
                                period: book.period,
                                progress: progress(book)
                            )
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
    HomeView(bookClient: .preview(books), wishClient: .preview(Wish.samples(for: books)))
}

#Preview("2冊のとき") {
    let books = Array(WishBook.samples.prefix(2))
    HomeView(bookClient: .preview(books), wishClient: .preview(Wish.samples(for: books)))
}

#Preview("0冊のとき") {
    HomeView(bookClient: .preview([]), wishClient: .preview([]))
}

#Preview("読み込みに失敗") {
    HomeView(
        bookClient: BookClient(
            observe: { AsyncThrowingStream { $0.finish(throwing: DomainError.storage) } },
            save: { _ in }
        ),
        wishClient: .preview([])
    )
}

#Preview("文字サイズ最大") {
    let books = WishBook.samples
    HomeView(bookClient: .preview(books), wishClient: .preview(Wish.samples(for: books)))
        .dynamicTypeSize(.accessibility5)
}
#endif
