import SwiftUI

/// 本棚。
struct HomeView: View {
    @State private var viewModel: HomeViewModel

    init(bookClient: BookClient) {
        _viewModel = State(initialValue: HomeViewModel(bookClient: bookClient))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.section) {
                Text("My WishList")
                    .font(AppFont.screenTitle.font)
                    .foregroundStyle(AppColor.textStrong)
                    .frame(minHeight: AppSize.minimumTapTarget)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.horizontal, AppSpacing.screenHorizontal)
                // 本棚は画面の端まで広げるため、左右の余白は中身ごとに付ける。
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, AppSpacing.section)
        }
        .background(AppColor.background)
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
            Text("まだ本がありません")
                .font(AppFont.input.font)
                .foregroundStyle(AppColor.textSub)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, AppSpacing.screenHorizontal)
                .padding(.top, AppSpacing.emptyStateTop)
        case .loaded:
            BookshelfSection(title: "Personal Books", books: viewModel.personalBooks)
        }
    }
}

/// 見出しと冊数の付いた、本の並び。
private struct BookshelfSection: View {
    let title: String
    let books: [WishBook]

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

            ScrollView(.horizontal) {
                LazyHStack(spacing: AppSpacing.shelfBook) {
                    ForEach(books) { book in
                        BookCoverView(
                            title: book.title,
                            theme: book.themeColor,
                            decoration: book.decoration,
                            period: book.period,
                            // Wishを保存できるようになったら、実際の数にする。
                            progress: WishProgress(wishes: [])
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
    HomeView(bookClient: .preview(WishBook.samples))
}

#Preview("2冊のとき") {
    HomeView(bookClient: .preview(Array(WishBook.samples.prefix(2))))
}

#Preview("0冊のとき") {
    HomeView(bookClient: .preview([]))
}

#Preview("読み込みに失敗") {
    HomeView(bookClient: BookClient(
        observe: { AsyncThrowingStream { $0.finish(throwing: DomainError.storage) } },
        save: { _ in }
    ))
}

#Preview("文字サイズ最大") {
    HomeView(bookClient: .preview(WishBook.samples))
        .dynamicTypeSize(.accessibility5)
}
#endif
