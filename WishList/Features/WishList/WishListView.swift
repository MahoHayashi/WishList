import SwiftUI

/// 本の「WishList」の章。`BookPageView`の中に置く。
struct WishListView: View {
    private let viewModel: WishListViewModel
    private let bookID: UUID
    private let theme: BookThemeColor
    private let dependencies: AppDependencies
    private let editBook: () -> Void
    private let deleteBook: () -> Void

    @State private var isAddingWish = false
    @State private var isAddingCategory = false
    @State private var isManagingCategories = false
    @State private var isReordering = false
    @State private var renamingCategory: Category?
    @State private var deletingCategory: Category?
    @State private var openedWish: OpenedWish?
    /// 追加したばかりのカテゴリ。チップに並んだら、見える位置まで動かす。
    @State private var addedCategoryID: UUID?

    /// 文字サイズの設定に合わせて、行も高くする。
    @ScaledMetric(relativeTo: .subheadline) private var scaledRowHeight = AppSize.wishRowHeight
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// チップを横にスクロールした位置。めくっている間の画像でも、同じ位置に描く。
    @State private var chipsOffset: CGFloat = 0

    /// 文字がとても大きいときは、タグと日付を縦に並べる分だけさらに高くする。
    private var rowHeight: CGFloat {
        dynamicTypeSize.isAccessibilitySize ? scaledRowHeight * 1.3 : scaledRowHeight
    }

    /// 付箋で章を切り替えても絞り込みとページが残るよう、`viewModel`は本の画面が持つ。
    init(
        book: WishBook,
        viewModel: WishListViewModel,
        dependencies: AppDependencies,
        editBook: @escaping () -> Void,
        deleteBook: @escaping () -> Void
    ) {
        self.editBook = editBook
        self.deleteBook = deleteBook
        bookID = book.id
        theme = book.themeColor
        self.viewModel = viewModel
        self.dependencies = dependencies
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
                PageTurnView(
                    currentPage: viewModel.currentPage,
                    pageCount: viewModel.pages.count,
                    goToPage: viewModel.goToPage
                ) { context in
                    sheet(context)
                }
            }
        }
        .overlay(alignment: .bottom) { celebrationToast }
        .sensoryFeedback(.impact(weight: .light), trigger: viewModel.completionCount)
        .sensoryFeedback(.success, trigger: viewModel.celebration) { _, celebration in celebration != nil }
        .task(id: viewModel.celebration) {
            guard let celebration = viewModel.celebration else { return }
            AccessibilityNotification.Announcement(CelebrationToast.allWishesMessage).post()
            // 途中で次のお祝いに変わったら、片付けは新しいほうに任せる。
            guard (try? await Task.sleep(for: .seconds(2.2))) != nil else { return }
            viewModel.finishCelebration(celebration)
        }
        .onDisappear {
            // ほかの章から戻ったときに、もう一度お祝いしない。
            if let celebration = viewModel.celebration { viewModel.finishCelebration(celebration) }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { addMenu }
            ToolbarItem(placement: .topBarTrailing) { bookMenu }
        }
        .sheet(isPresented: $isAddingWish) {
            WishAddView(
                viewModel: WishAddViewModel(
                    bookID: bookID,
                    categoryID: viewModel.selectedCategoryID,
                    sortIndex: viewModel.nextWishSortIndex,
                    wishClient: dependencies.wishClient
                ),
                categories: viewModel.categories,
                theme: theme,
                onAdd: viewModel.reveal(wishID:)
            )
        }
        .sheet(isPresented: $isAddingCategory) {
            CategoryFormView(
                viewModel: CategoryFormViewModel(
                    bookID: bookID,
                    sortIndex: viewModel.nextCategorySortIndex,
                    categoryClient: dependencies.categoryClient
                )
            ) {
                addedCategoryID = $0
            }
        }
        .sheet(isPresented: $isManagingCategories) {
            CategoryListView(viewModel: viewModel, categoryClient: dependencies.categoryClient)
        }
        .sheet(item: $renamingCategory) { category in
            CategoryFormView(
                viewModel: CategoryFormViewModel(editing: category, categoryClient: dependencies.categoryClient)
            )
        }
        .sheet(isPresented: $isReordering) {
            ReorderSheet(title: "Wishの順番", items: viewModel.manuallySortedWishes, name: \.title, save: viewModel.reorder) { wish in
                HStack(spacing: AppSpacing.formInner) {
                    Image(systemName: wish.isCompleted ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(wish.isCompleted ? AppColor.sage : AppColor.checkRing)
                    Text(wish.title)
                        .font(AppFont.itemTitle.font)
                        .foregroundStyle(AppColor.textStrong)
                }
            }
        }
        .categoryDeletion(of: $deletingCategory, viewModel: viewModel)
        .sheet(item: $openedWish) { opened in
            // idから引くことで、編集した内容がすぐに反映される。
            if let wish = viewModel.wish(id: opened.id) {
                WishDetailView(
                    wish: wish,
                    memory: viewModel.memory(of: wish),
                    categories: viewModel.categories,
                    theme: theme,
                    dependencies: dependencies
                ) {
                    openedWish = nil
                }
            }
        }
        .alert(
            "保存できませんでした",
            isPresented: Binding(
                get: { viewModel.completionErrorMessage != nil },
                set: { if !$0 { viewModel.completionErrorMessage = nil } }
            )
        ) {
            Button("OK") {}
        } message: {
            Text(viewModel.completionErrorMessage ?? "")
        }
        .task(id: viewModel.attempt) { await viewModel.observe() }
    }

    /// ページ番号の上に出す。下の行やボタンは、出ている間も押せる。
    private var celebrationToast: some View {
        ZStack {
            if let celebration = viewModel.celebration {
                CelebrationToast(message: CelebrationToast.allWishesMessage)
                    .id(celebration)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 16)))
            }
        }
        .animation(.easeOut(duration: 0.25), value: viewModel.celebration)
        .padding(.horizontal, AppSpacing.pageLeading)
        .padding(.bottom, 64)
        .allowsHitTesting(false)
    }

    /// 紙1枚。見出しからページ番号まで、まとめてめくれる。
    private func sheet(_ context: PageTurnContext) -> some View {
        VStack(spacing: 0) {
            ChapterHeader(
                title: "WishList",
                progress: viewModel.progress,
                unit: " Wishes",
                spokenProgress: "\(viewModel.progress.totalCount)個中\(viewModel.progress.completedCount)個達成",
                color: theme.cover
            )
                .padding(.leading, AppSpacing.pageLeading)
                .padding(.trailing, AppSpacing.pageTrailing)
            if context.isImage { chipsImage } else { chips }
            wishes(onPage: context.index)
            PageFooter(context: context, pageCount: viewModel.pages.count)
                .padding(.leading, AppSpacing.pageLeading)
                .padding(.trailing, AppSpacing.pageTrailing)
        }
        .padding(.top, 14)
        .padding(.bottom, 8)
        .pagePaper()
    }

    private var bookMenu: some View {
        Menu {
            Menu {
                SortOptions(
                    selection: viewModel.sortOrder, select: viewModel.setSortOrder, editManualOrder: { isReordering = true }
                )
            } label: {
                Label("並び替え", systemImage: "line.3.horizontal.decrease")
                Text(viewModel.sortOrder.displayName)
            }
            Button("本を編集", systemImage: "pencil", action: editBook)
            Button("削除する", systemImage: "trash", role: .destructive, action: deleteBook)
        } label: {
            Label("本の操作", systemImage: "ellipsis")
        }
    }

    private var addMenu: some View {
        Menu {
            Button("Wishを追加", systemImage: "star") { isAddingWish = true }
            Button("カテゴリを追加", systemImage: "tag") { isAddingCategory = true }
            Button("カテゴリを編集", systemImage: "pencil") { isManagingCategories = true }
        } label: {
            Label("追加", systemImage: "plus")
        }
        .disabled(viewModel.phase != .loaded)
    }

    // MARK: - カテゴリのチップ

    private var chips: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                chipRow
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .scrollView).minX } action: { chipsOffset = $0 }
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

    /// `ScrollView`は画像にできないため、今の位置で止めたチップを描く。
    private var chipsImage: some View {
        chipRow
            .fixedSize()
            .offset(x: chipsOffset)
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
            .clipped()
    }

    private var chipRow: some View {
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
                .contextMenu {
                    Button("名前を変更", systemImage: "pencil") { renamingCategory = category }
                    if !category.isOther {
                        Button("削除", systemImage: "trash", role: .destructive) { deletingCategory = category }
                    }
                }
            }
        }
        .padding(.leading, AppSpacing.pageLeading)
        .padding(.trailing, AppSpacing.pageTrailing)
    }

    // MARK: - Wishのページ

    private func wishes(onPage index: Int) -> some View {
        rows(viewModel.pages.indices.contains(index) ? viewModel.pages[index] : [])
            // `minHeight`がないと、多すぎる行に押し広げられた高さを測ってしまい、件数が減らない。
            .frame(maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
            .onGeometryChange(for: Int.self) { [rowHeight, spacing = AppSpacing.wishRow] geometry in
                Int((geometry.size.height + spacing) / (rowHeight + spacing))
            } action: {
                viewModel.setPageSize($0)
            }
    }

    @ViewBuilder
    private func rows(_ wishes: [Wish]) -> some View {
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
                    WishRow(
                        wish: wish,
                        category: viewModel.category(of: wish),
                        photo: viewModel.rowPhoto(of: wish),
                        toggleCompletion: { Task { await viewModel.toggleCompletion(wishID: wish.id) } },
                        open: { openedWish = OpenedWish(id: wish.id) }
                    )
                        .frame(height: rowHeight)
                }
            }
            .padding(.leading, AppSpacing.pageLeading)
            .padding(.trailing, AppSpacing.pageTrailing)
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }
}
