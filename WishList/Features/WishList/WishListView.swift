import SwiftUI

/// 本の「WishList」の章。`BookPageView`の中に置く。
struct WishListView: View {
    @State private var viewModel: WishListViewModel
    private let bookID: UUID
    private let theme: BookThemeColor
    private let dependencies: AppDependencies

    @State private var isAddingWish = false
    @State private var isAddingCategory = false
    @State private var isManagingCategories = false
    @State private var renamingCategory: Category?
    @State private var deletingCategory: Category?
    @State private var editingWish: Wish?
    @State private var openedMemory: OpenedMemory?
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

    init(book: WishBook, dependencies: AppDependencies) {
        bookID = book.id
        theme = book.themeColor
        self.dependencies = dependencies
        _viewModel = State(initialValue: WishListViewModel(
            bookID: book.id,
            wishClient: dependencies.wishClient,
            categoryClient: dependencies.categoryClient,
            memoryClient: dependencies.memoryClient,
            photoClient: dependencies.photoClient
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
            AccessibilityNotification.Announcement(Self.celebrationMessage).post()
            // 途中で次のお祝いに変わったら、片付けは新しいほうに任せる。
            guard (try? await Task.sleep(for: .seconds(2.2))) != nil else { return }
            viewModel.finishCelebration(celebration)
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
        .categoryDeletion(of: $deletingCategory, viewModel: viewModel)
        .sheet(item: $editingWish) { wish in
            editor(for: wish)
        }
        .sheet(item: $openedMemory) { opened in
            // idから引くことで、編集した内容がすぐに反映される。
            if let wish = viewModel.wish(id: opened.id) {
                WishMemoryView(
                    wish: wish,
                    memory: viewModel.memory(of: wish),
                    category: viewModel.category(of: wish),
                    photoClient: dependencies.photoClient
                ) {
                    editor(for: wish, onDelete: { openedMemory = nil })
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

    /// 思い出を開いているWish。
    private struct OpenedMemory: Identifiable {
        let id: UUID
    }

    private func editor(for wish: Wish, onDelete: @escaping () -> Void = {}) -> some View {
        WishEditView(
            viewModel: WishEditViewModel(
                wish: wish,
                memory: viewModel.memory(of: wish),
                wishClient: dependencies.wishClient,
                memoryClient: dependencies.memoryClient,
                photoClient: dependencies.photoClient
            ),
            categories: viewModel.categories,
            theme: theme,
            photoClient: dependencies.photoClient,
            onDelete: onDelete
        )
    }

    private static let celebrationMessage = "すべてのWishを叶えました！"

    /// ページ番号の上に出す。下の行やボタンは、出ている間も押せる。
    private var celebrationToast: some View {
        ZStack {
            if let celebration = viewModel.celebration {
                CelebrationToast(message: Self.celebrationMessage)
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
            header
                .padding(.leading, AppSpacing.pageLeading)
                .padding(.trailing, AppSpacing.pageTrailing)
            if context.isImage { chipsImage } else { chips }
            wishes(onPage: context.index)
            footer(context)
                .padding(.leading, AppSpacing.pageLeading)
                .padding(.trailing, AppSpacing.pageTrailing)
        }
        .padding(.top, 14)
        .padding(.bottom, 8)
        .pagePaper()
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
                        open: {
                            if wish.isCompleted {
                                openedMemory = OpenedMemory(id: wish.id)
                            } else {
                                editingWish = wish
                            }
                        }
                    )
                        .frame(height: rowHeight)
                }
            }
            .padding(.leading, AppSpacing.pageLeading)
            .padding(.trailing, AppSpacing.pageTrailing)
            .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    private func footer(_ context: PageTurnContext) -> some View {
        // 文字が大きくて入らないときは、矢印だけにする。
        ViewThatFits(in: .horizontal) {
            footer(context, showsLabels: true)
            footer(context, showsLabels: false)
        }
    }

    private func footer(_ context: PageTurnContext, showsLabels: Bool) -> some View {
        let page = context.index
        return HStack(spacing: 0) {
            pageButton("前のページ", systemImage: "chevron.left", isForward: false, context: context, showsLabel: showsLabels)
            Spacer(minLength: 0)
            Text("Page \(page + 1) / \(viewModel.pages.count)")
                .font(AppFont.pageNumber.font)
                .foregroundStyle(AppColor.text)
                .lineLimit(1)
                .fixedSize()
                .accessibilityLabel("\(viewModel.pages.count)ページ中\(page + 1)ページ目")
            Spacer(minLength: 0)
            pageButton("次のページ", systemImage: "chevron.right", isForward: true, context: context, showsLabel: showsLabels)
        }
    }

    private func pageButton(_ title: String, systemImage: String, isForward: Bool, context: PageTurnContext, showsLabel: Bool) -> some View {
        let destination = context.index + (isForward ? 1 : -1)
        let isEnabled = viewModel.pages.indices.contains(destination)
        return Button {
            context.turnPage(destination)
        } label: {
            HStack(spacing: 4) {
                if !isForward { Image(systemName: systemImage) }
                if showsLabel { Text(title).fixedSize() }
                if isForward { Image(systemName: systemImage) }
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
