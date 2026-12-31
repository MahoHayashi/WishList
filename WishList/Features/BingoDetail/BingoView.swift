import SwiftUI

/// 本の「Bingo」の章。`BookPageView`の中に置く。
struct BingoView: View {
    private let book: WishBook
    private let dependencies: AppDependencies
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var viewModel: BingoViewModel
    @State private var isCreating = false
    @State private var openedCell: OpenedCell?
    @State private var deletingCard: BingoCard?

    /// Wishを選んでいるマス。
    private struct OpenedCell: Identifiable {
        let cardID: UUID
        let position: Int
        var id: Int { position }
    }

    /// `cardID`を渡すと、そのBingoのページから始める。
    init(book: WishBook, cardID: UUID? = nil, dependencies: AppDependencies) {
        self.book = book
        self.dependencies = dependencies
        let viewModel = BingoViewModel(
            bookID: book.id,
            bingoClient: dependencies.bingoClient,
            wishClient: dependencies.wishClient,
            categoryClient: dependencies.categoryClient
        )
        if let cardID { viewModel.reveal(cardID: cardID) }
        _viewModel = State(initialValue: viewModel)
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
                if viewModel.cards.isEmpty {
                    emptyPage
                } else {
                    PageTurnView(
                        currentPage: viewModel.currentPage,
                        pageCount: viewModel.cards.count,
                        goToPage: viewModel.goToPage,
                        turnsOverButtons: true
                    ) { context in
                        sheet(context)
                    }
                }
            }
        }
        .overlay { ZStack { celebrationBackdrop }.animation(Self.celebrationFade, value: viewModel.celebration) }
        .overlay(alignment: .bottom) {
            ZStack { allWishesToast }.animation(Self.celebrationFade, value: viewModel.celebration)
        }
        .sensoryFeedback(.impact(weight: .light), trigger: viewModel.completionCount)
        .sensoryFeedback(.success, trigger: viewModel.celebration) { _, celebration in celebration != nil }
        .task(id: viewModel.celebration) {
            guard let celebration = viewModel.celebration else { return }
            AccessibilityNotification.Announcement(spokenMessage(of: celebration)).post()
            // 途中で次のお祝いに変わったら、片付けは新しいほうに任せる。
            guard (try? await Task.sleep(for: .seconds(2.6))) != nil else { return }
            viewModel.finishCelebration(id: celebration.id)
        }
        .task(id: viewModel.attempt) { await viewModel.observe() }
        .toolbar {
            // まだないときは、ページの中のボタンから作る。
            if let card = viewModel.currentCard {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Bingoを追加", systemImage: "plus") { isCreating = true }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Bingoを削除", systemImage: "trash", role: .destructive) { deletingCard = card }
                    } label: {
                        Label("このBingoの操作", systemImage: "ellipsis")
                    }
                }
            }
        }
        .fullScreenCover(isPresented: $isCreating) {
            BingoEditorView(
                viewModel: BingoEditorViewModel(
                    bookID: book.id,
                    wishes: viewModel.wishes,
                    categories: viewModel.categories,
                    bingoClient: dependencies.bingoClient
                ),
                theme: book.themeColor,
                onSave: viewModel.reveal(cardID:)
            )
        }
        .sheet(item: $openedCell) { cell in
            if let card = viewModel.cards.first(where: { $0.id == cell.cardID }) {
                BingoWishPicker(
                    wishes: viewModel.wishes,
                    categories: viewModel.categories,
                    card: card,
                    position: cell.position,
                    theme: book.themeColor
                ) { wishID in
                    Task { await viewModel.place(wishID, at: cell.position, cardID: cell.cardID) }
                }
            }
        }
        .alert(
            "このBingoを削除しますか？",
            isPresented: Binding(get: { deletingCard != nil }, set: { if !$0 { deletingCard = nil } }),
            presenting: deletingCard
        ) { card in
            Button("削除", role: .destructive) { Task { await viewModel.delete(cardID: card.id) } }
            Button("キャンセル", role: .cancel) {}
        } message: { _ in
            Text("元には戻せません。置いてあるWishは消えません。")
        }
        .alert(
            "変更できませんでした",
            isPresented: Binding(get: { viewModel.errorMessage != nil }, set: { if !$0 { viewModel.errorMessage = nil } })
        ) {
            Button("OK") {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    // MARK: - お祝い

    private static let celebrationFade = Animation.easeOut(duration: 0.25)

    /// 花と星を散らす。出ている間にページを押すと、すぐに片付ける。
    @ViewBuilder
    private var celebrationBackdrop: some View {
        if let celebration = viewModel.celebration, case .bingo = celebration.kind {
            ZStack {
                Color.clear
                    .contentShape(.rect)
                    .onTapGesture { viewModel.finishCelebration(id: celebration.id) }
                    .accessibilityHidden(true)
                if !reduceMotion { BingoConfetti().allowsHitTesting(false) }
            }
            .id(celebration.id)
            .transition(.opacity)
        }
    }

    @ViewBuilder
    private var allWishesToast: some View {
        if let celebration = viewModel.celebration, celebration.kind == .allWishes {
            CelebrationToast(message: CelebrationToast.allWishesMessage)
                .id(celebration.id)
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 16)))
                .padding(.horizontal, AppSpacing.pageLeading)
                .padding(.bottom, 64)
                .allowsHitTesting(false)
        }
    }

    private func spokenMessage(of celebration: BingoViewModel.Celebration) -> String {
        switch celebration.kind {
        case .bingo(_, let lineCount): "ビンゴ！" + BingoCelebration.message(lineCount: lineCount)
        case .allWishes: CelebrationToast.allWishesMessage
        }
    }

    // MARK: - ページ

    private var emptyPage: some View {
        GeometryReader { geometry in
            ScrollView {
                BingoEmptyView { isCreating = true }
                    .padding(.leading, AppSpacing.pageLeading)
                    .padding(.trailing, AppSpacing.pageTrailing)
                    .padding(.top, 14)
                    .padding(.bottom, AppSpacing.cardPadding)
                    .frame(minHeight: geometry.size.height, alignment: .top)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .pagePaper()
    }

    /// 紙1枚。見出しからページ番号まで、まとめてめくれる。
    private func sheet(_ context: PageTurnContext) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if viewModel.cards.indices.contains(context.index) {
                board(viewModel.cards[context.index], isImage: context.isImage)
            }
            Color.clear
                // 表を先に広げ、残りをここに割り当てる。
                .layoutPriority(-1)
                .overlay {
                    ZStack {
                        if !context.isImage { bingoCelebration(onPage: context.index) }
                    }
                    .animation(Self.celebrationFade, value: viewModel.celebration)
                }
                // 画面が小さくて表の下に入らないときは、表とページ番号に重ねる。
                .zIndex(1)
            PageFooter(context: context, pageCount: viewModel.cards.count)
        }
        .padding(.leading, AppSpacing.pageLeading)
        .padding(.trailing, AppSpacing.pageTrailing)
        .padding(.top, 14)
        .padding(.bottom, 8)
        .pagePaper()
    }

    @ViewBuilder
    private func bingoCelebration(onPage index: Int) -> some View {
        if let celebration = viewModel.celebration, case .bingo(let cardID, let lineCount) = celebration.kind,
           viewModel.cards.indices.contains(index), viewModel.cards[index].id == cardID {
            BingoCelebration(lineCount: lineCount)
                .id(celebration.id)
                .transition(.opacity)
        }
    }

    @ViewBuilder
    private func board(_ card: BingoCard, isImage: Bool) -> some View {
        let result = viewModel.result(of: card)
        ChapterHeader(
            title: "WishBingo",
            progress: result.progress,
            spokenProgress: "\(result.progress.totalCount)マス中\(result.progress.completedCount)マス達成",
            color: book.themeColor.cover
        )
        Text(result.lines.isEmpty ? "まだそろったラインはありません" : "\(result.lines.count)ライン達成")
            .font(AppFont.itemTitle.font)
            .foregroundStyle(result.lines.isEmpty ? AppColor.textSub : AppColor.accentText)
            .frame(minHeight: AppSize.bingoLineCountHeight, alignment: .leading)
            .padding(.top, AppSpacing.cardGap)
            .padding(.bottom, AppSpacing.formInner)
        BingoGrid(
            card: card,
            result: result,
            title: viewModel.title(of:),
            tapCell: { openedCell = OpenedCell(cardID: card.id, position: $0) },
            isImage: isImage
        ) { wishID, position in
            cellMenu(wishID: wishID, position: position, card: card)
        }
    }

    @ViewBuilder
    private func cellMenu(wishID: UUID, position: Int, card: BingoCard) -> some View {
        if let wish = viewModel.wish(id: wishID) {
            Section(wish.title) {
                if wish.isCompleted {
                    Button("達成を取り消す", systemImage: "arrow.uturn.backward") { toggle(wishID, on: card) }
                } else {
                    Button("達成にする", systemImage: "checkmark") { toggle(wishID, on: card) }
                }
                Button("別のWishに変える", systemImage: "arrow.left.arrow.right") {
                    openedCell = OpenedCell(cardID: card.id, position: position)
                }
                Button("マスから外す", systemImage: "minus.circle") {
                    Task { await viewModel.place(nil, at: position, cardID: card.id) }
                }
            }
        }
    }

    private func toggle(_ wishID: UUID, on card: BingoCard) {
        Task { await viewModel.toggleCompletion(wishID: wishID, cardID: card.id) }
    }
}

/// Bingoがまだないときの案内。
private struct BingoEmptyView: View {
    let create: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ChapterTitle("WishBingo")
            Spacer(minLength: AppSpacing.section)
            VStack(spacing: AppSpacing.section) {
                BingoIllustration()
                VStack(spacing: AppSpacing.formInner) {
                    Text("Bingoがまだ\n作成されていません")
                        .font(AppFont.sheetTitle.font)
                        .foregroundStyle(AppColor.textStrong)
                    Text("WishListの項目を組み合わせて\nあなただけのBingoを作成しましょう")
                        .font(AppFont.chip.font)
                        .foregroundStyle(AppColor.text)
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                Button(action: create) {
                    Label("Bingoを作成する", systemImage: "plus")
                }
                .buttonStyle(.primary)
            }
            .frame(maxWidth: .infinity)
            Spacer(minLength: AppSpacing.section)
            Spacer(minLength: 0)
        }
    }
}

/// テープで留めた、空のBingoの絵。
private struct BingoIllustration: View {
    private let fills: [(fill: Color, line: Color)] = {
        let pink = (AppColor.surfaceTint, AppColor.accent)
        let empty = (Color.clear, AppColor.lineStrong)
        let green = (AppColor.sage.opacity(0.14), AppColor.sage)
        let yellow = (AppColor.bingoCells[2].opacity(0.6), Color(.Palette.Illustration.flowerGold))
        return [pink, empty, green, empty, pink, empty, green, empty, yellow]
    }()

    var body: some View {
        Grid(horizontalSpacing: 7, verticalSpacing: 7) {
            ForEach(0..<3, id: \.self) { row in
                GridRow {
                    ForEach(0..<3, id: \.self) { column in
                        cell(row * 3 + column)
                    }
                }
            }
        }
        .padding(15)
        .background(AppColor.surface, in: .rect(cornerRadius: 10))
        // 1枚の紙として影を付ける。まとめないと、点線のマスにも影が付く。
        .compositingGroup()
        .appShadow(.openBook)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Color(.Palette.Illustration.tapePink).opacity(0.9))
                .frame(width: 72, height: 22)
                .rotationEffect(.degrees(2))
                .offset(y: -10)
        }
        .rotationEffect(.degrees(-2))
        .frame(maxWidth: AppSize.bingoIllustration)
        .accessibilityHidden(true)
    }

    private func cell(_ index: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: AppRadius.calendarCell)
        return shape
            .fill(fills[index].fill)
            .strokeBorder(fills[index].line, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if index == 4 {
                    FlowerIllustration(
                        petal: Color(.Palette.Illustration.stampPink),
                        center: Color(.Palette.Illustration.flowerGold),
                        size: 40
                    )
                }
            }
    }
}

#if DEBUG
private struct BingoPreview: View {
    var size: BingoSize?

    var body: some View {
        if let book = WishBook.samples.first {
            let sample = size.map { BingoCard.sample(size: $0, bookID: book.id) }
            BookPageView(theme: book.themeColor) {
                BingoView(book: book, dependencies: .preview(
                    wishes: sample?.wishes ?? [],
                    bingoCards: (sample?.card).map { [$0] } ?? []
                ))
            }
            .padding()
            .background(AppColor.background)
        }
    }
}

#Preview("未作成") { BingoPreview() }

#Preview("3×3") { BingoPreview(size: .three) }

#Preview("5×5") { BingoPreview(size: .five) }

#Preview("文字サイズ最大") { BingoPreview(size: .four).dynamicTypeSize(.accessibility5) }
#endif
