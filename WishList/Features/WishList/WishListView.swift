import SwiftUI

/// 本の「WishList」の章。`BookPageView`の中に置く。
struct WishListView: View {
    @State private var viewModel: WishListViewModel
    private let bookID: UUID
    private let theme: BookThemeColor
    private let wishClient: WishClient
    private let categoryClient: CategoryClient

    @State private var isAddingWish = false
    @State private var isAddingCategory = false
    /// 追加したばかりのカテゴリ。チップに並んだら、見える位置まで動かす。
    @State private var addedCategoryID: UUID?

    /// 文字サイズの設定に合わせて、行も高くする。
    @ScaledMetric(relativeTo: .subheadline) private var scaledRowHeight = AppSize.wishRowHeight
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 文字がとても大きいときは、タグと日付を縦に並べる分だけさらに高くする。
    private var rowHeight: CGFloat {
        dynamicTypeSize.isAccessibilitySize ? scaledRowHeight * 1.3 : scaledRowHeight
    }

    init(book: WishBook, wishClient: WishClient, categoryClient: CategoryClient) {
        bookID = book.id
        theme = book.themeColor
        self.wishClient = wishClient
        self.categoryClient = categoryClient
        _viewModel = State(initialValue: WishListViewModel(
            bookID: book.id,
            wishClient: wishClient,
            categoryClient: categoryClient
        ))
    }

    var body: some View {
        Group {
            switch viewModel.phase {
            case .loading:
                // 端末内の読み込みはすぐ終わるため、ちらつく表示は出さない。
                Color.clear
            case .failed(let message):
                ErrorRetryView(message: message, retry: viewModel.retry)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .loaded:
                VStack(spacing: 0) {
                    header
                        .padding(.leading, AppSpacing.pageLeading)
                        .padding(.trailing, AppSpacing.pageTrailing)
                    chips
                    pages
                    footer
                        .padding(.leading, AppSpacing.pageLeading)
                        .padding(.trailing, AppSpacing.pageTrailing)
                }
                .padding(.top, 14)
                .padding(.bottom, 8)
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { addMenu }
        }
        .sheet(isPresented: $isAddingWish) {
            WishAddView(
                viewModel: WishAddViewModel(
                    bookID: bookID,
                    categoryID: viewModel.selectedCategoryID,
                    sortIndex: viewModel.nextWishSortIndex,
                    wishClient: wishClient
                ),
                categories: viewModel.categories,
                theme: theme,
                onAdd: viewModel.reveal(wishID:)
            )
        }
        .sheet(isPresented: $isAddingCategory) {
            CategoryAddView(
                viewModel: CategoryAddViewModel(
                    bookID: bookID,
                    sortIndex: viewModel.nextCategorySortIndex,
                    categoryClient: categoryClient
                )
            ) {
                addedCategoryID = $0
            }
        }
        .task(id: viewModel.attempt) { await viewModel.observe() }
    }

    private var addMenu: some View {
        Menu {
            Button("Wishを追加", systemImage: "star") { isAddingWish = true }
            Button("カテゴリを追加", systemImage: "tag") { isAddingCategory = true }
        } label: {
            Label("追加", systemImage: "plus")
        }
        .disabled(viewModel.phase != .loaded)
    }

    // MARK: - 見出しと進捗

    private var header: some View {
        // 文字が大きくて横に入らないときは、縦に並べる。
        ViewThatFits(in: .horizontal) {
            HStack {
                chapterTitle
                Spacer()
                progress.frame(width: 116)
            }
            VStack(alignment: .leading) {
                chapterTitle
                progress
            }
            .padding(.bottom, AppSpacing.formInner)
        }
    }

    private var chapterTitle: some View {
        Text("WishList")
            .font(AppFont.chapterTitle.font)
            .foregroundStyle(AppColor.textStrong)
            .fixedSize()
            .accessibilityAddTraits(.isHeader)
    }

    private var progress: some View {
        VStack(alignment: .trailing, spacing: 4) {
            Text("\(viewModel.progress.completedCount) / \(viewModel.progress.totalCount) Wishes")
                .font(AppFont.tag.font)
                .foregroundStyle(AppColor.text)
                .lineLimit(1)
            ProgressBar(fraction: viewModel.progress.fraction, color: theme.cover, height: 6)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(viewModel.progress.totalCount)個中\(viewModel.progress.completedCount)個達成")
    }

    private var chips: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    CategoryChip(title: "すべて", isSelected: viewModel.selectedCategoryID == nil, selectedColor: theme.cover) {
                        viewModel.select(categoryID: nil)
                    }
                    ForEach(viewModel.categories) { category in
                        CategoryChip(
                            title: category.displayName,
                            isSelected: viewModel.selectedCategoryID == category.id,
                            selectedColor: theme.cover
                        ) {
                            viewModel.select(categoryID: category.id)
                        }
                    }
                }
                .padding(.leading, AppSpacing.pageLeading)
                .padding(.trailing, AppSpacing.pageTrailing)
            }
            .scrollIndicators(.hidden)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("カテゴリで絞り込む")
            .onChange(of: categoryToReveal) { _, id in
                guard let id else { return }
                withAnimation(reduceMotion ? nil : .easeOut) {
                    proxy.scrollTo(id, anchor: .center)
                }
            }
        }
    }

    /// 追加したカテゴリがチップに並ぶまでは`nil`。
    private var categoryToReveal: UUID? {
        viewModel.categories.contains { $0.id == addedCategoryID } ? addedCategoryID : nil
    }

    // MARK: - Wishのページ

    private var pages: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(Array(viewModel.pages.enumerated()), id: \.offset) { _, wishes in
                    page(wishes)
                        .containerRelativeFrame(.horizontal)
                        .scrollTransition(.interactive, axis: .horizontal) { [reduceMotion] content, phase in
                            // 出ていくページを、左の綴じ目へ倒して、紙をめくるように見せる。
                            content
                                .rotation3DEffect(
                                    .degrees(reduceMotion ? 0 : min(phase.value, 0) * 70),
                                    axis: (x: 0, y: 1, z: 0),
                                    anchor: .trailing,
                                    perspective: 0.5
                                )
                                .opacity(phase.isIdentity ? 1 : 0.4)
                        }
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: Binding(
            get: { viewModel.currentPage },
            set: { if let page = $0 { viewModel.goToPage(page) } }
        ))
        // 絞り込みを変えたら、前の位置を引き継がずに最初のページから出す。
        .id(viewModel.selectedCategoryID)
        .onGeometryChange(for: Int.self) { [rowHeight, spacing = AppSpacing.wishRow] geometry in
            Int((geometry.size.height + spacing) / (rowHeight + spacing))
        } action: {
            viewModel.setPageSize($0)
        }
    }

    @ViewBuilder
    private func page(_ wishes: [Wish]) -> some View {
        if wishes.isEmpty {
            Text(viewModel.selectedCategoryID == nil ? "まだWishがありません" : "このカテゴリのWishはありません")
                .font(AppFont.input.font)
                .foregroundStyle(AppColor.textSub)
                .multilineTextAlignment(.center)
                .padding(.horizontal, AppSpacing.pageLeading)
                .frame(maxHeight: .infinity)
        } else {
            VStack(spacing: AppSpacing.wishRow) {
                ForEach(wishes) { wish in
                    WishRow(wish: wish, category: viewModel.category(of: wish))
                        .frame(height: rowHeight)
                }
            }
            .padding(.leading, AppSpacing.pageLeading)
            .padding(.trailing, AppSpacing.pageTrailing)
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    private var footer: some View {
        // 文字が大きくて入らないときは、矢印だけにする。
        ViewThatFits(in: .horizontal) {
            footer(showsLabels: true)
            footer(showsLabels: false)
        }
    }

    private func footer(showsLabels: Bool) -> some View {
        HStack(spacing: 0) {
            pageButton("前のページ", systemImage: "chevron.left", offset: -1, showsLabel: showsLabels)
            Spacer(minLength: 0)
            Text("Page \(viewModel.currentPage + 1) / \(viewModel.pages.count)")
                .font(AppFont.pageNumber.font)
                .foregroundStyle(AppColor.text)
                .lineLimit(1)
                .fixedSize()
                .accessibilityLabel("\(viewModel.pages.count)ページ中\(viewModel.currentPage + 1)ページ目")
            Spacer(minLength: 0)
            pageButton("次のページ", systemImage: "chevron.right", offset: 1, showsLabel: showsLabels)
        }
    }

    private func pageButton(_ title: String, systemImage: String, offset: Int, showsLabel: Bool) -> some View {
        let destination = viewModel.currentPage + offset
        let isEnabled = viewModel.pages.indices.contains(destination)
        return Button {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.45)) {
                viewModel.goToPage(destination)
            }
        } label: {
            HStack(spacing: 4) {
                if offset < 0 { Image(systemName: systemImage) }
                if showsLabel { Text(title).fixedSize() }
                if offset > 0 { Image(systemName: systemImage) }
            }
            .font(AppFont.chip.font)
            .foregroundStyle(isEnabled ? AppColor.textStrong : AppColor.textSub.opacity(0.5))
            .padding(.horizontal, 6)
            .frame(minWidth: AppSize.minimumTapTarget, minHeight: AppSize.minimumTapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityLabel(title)
    }
}
