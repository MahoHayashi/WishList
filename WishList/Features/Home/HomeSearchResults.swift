import SwiftUI

/// 検索の結果。本ごとにまとめてWishを並べ、押すとそのWishのシートを開く。
struct HomeSearchResults: View {
    let viewModel: HomeSearchViewModel
    let books: [WishBook]
    let dependencies: AppDependencies

    @State private var openedWish: OpenedWish?

    var body: some View {
        LazyVStack(alignment: .leading, spacing: AppSpacing.section) {
            switch viewModel.phase {
            case .loading:
                // 端末内の読み込みはすぐ終わるため、ちらつく表示は出さない。
                Color.clear.frame(height: 1)
            case .failed(let message):
                ErrorRetryView(message: message, retry: viewModel.retry)
                    .frame(maxWidth: .infinity)
            case .loaded:
                results
            }
        }
        .padding(.horizontal, AppSpacing.screenHorizontal)
        .task(id: viewModel.attempt) { await viewModel.observe() }
        .sheet(item: $openedWish) { opened in
            // idから引くことで、編集した内容がすぐに反映される。
            if let wish = viewModel.wish(id: opened.id), let book = books.first(where: { $0.id == wish.bookID }) {
                WishDetailView(
                    wish: wish,
                    memory: viewModel.memory(of: wish),
                    categories: viewModel.categories(in: book.id),
                    theme: book.themeColor,
                    dependencies: dependencies
                ) {
                    openedWish = nil
                }
            }
        }
    }

    @ViewBuilder
    private var results: some View {
        let sections = viewModel.sections(in: books)
        if sections.isEmpty {
            Text("見つかりませんでした")
                .font(AppFont.input.font)
                .foregroundStyle(AppColor.textSub)
                .frame(maxWidth: .infinity)
                .padding(.top, AppSpacing.section)
        }
        ForEach(sections) { section in
            VStack(alignment: .leading, spacing: AppSpacing.formInner) {
                HStack(spacing: AppSpacing.formInner) {
                    BookColorMark(theme: section.book.themeColor)
                    Text(section.book.singleLineTitle)
                        .font(AppFont.bookNavigationTitle.font)
                        .foregroundStyle(AppColor.text)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("\(section.wishes.count)件")
                        .font(AppFont.caption.font)
                        .foregroundStyle(AppColor.textSub)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                ForEach(section.wishes) { wish in
                    WishRow(
                        wish: wish,
                        category: viewModel.category(of: wish),
                        photo: viewModel.rowPhoto(of: wish),
                        open: { openedWish = OpenedWish(id: wish.id) }
                    )
                    .frame(minHeight: AppSize.wishRowHeight)
                    .fixedSize(horizontal: false, vertical: true)
                    .task(id: viewModel.representativePhoto(of: wish)) { await viewModel.loadRowPhoto(of: wish) }
                }
            }
        }
    }
}
