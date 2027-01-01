import SwiftUI

/// 下部のタブ「Bingo」。すべての本のBingoを並べる。
struct BingoListView: View {
    /// 開いているBingo。Bingoを消しても本の画面が残るよう、本のidも持つ。
    private struct OpenedCard: Hashable {
        let cardID: UUID
        let bookID: UUID
    }

    @State private var viewModel: BingoListViewModel
    @State private var opened: OpenedCard?
    @State private var isCreatingBook = false
    @State private var isChoosingBook = false
    /// 選んだ本。シートが閉じてから作成画面を開く。
    @State private var chosenBook: WishBook?
    /// 作ったばかりのBingo。作成画面が閉じてから開く。
    @State private var created: OpenedCard?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var isShowingProfile = false
    private let dependencies: AppDependencies
    private let profileViewModel: ProfileViewModel

    init(dependencies: AppDependencies, profileViewModel: ProfileViewModel) {
        self.profileViewModel = profileViewModel
        self.dependencies = dependencies
        _viewModel = State(initialValue: BingoListViewModel(
            bookClient: dependencies.bookClient,
            categoryClient: dependencies.categoryClient,
            bingoClient: dependencies.bingoClient,
            wishClient: dependencies.wishClient,
            sortPreferenceClient: dependencies.sortPreferenceClient
        ))
    }

    var body: some View {
        NavigationStack {
            list
                .toolbar(.hidden, for: .navigationBar)
                .onAppear(perform: viewModel.reloadPreference)
                .profileDestination(
                    isPresented: $isShowingProfile, viewModel: profileViewModel, photoClient: dependencies.photoClient
                )
                .navigationDestination(item: $opened) { opened in
                    // idから引くことで、本を編集したときに開いている画面にも反映される。
                    if let book = viewModel.book(id: opened.bookID) {
                        BookDetailView(book: book, bingoCardID: opened.cardID, dependencies: dependencies) {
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

    private var list: some View {
        ScrollView {
            content
                .frame(maxWidth: .infinity)
                .padding(.top, AppSpacing.section)
                .padding(.horizontal, AppSpacing.screenHorizontal)
                .padding(.bottom, AppSpacing.section)
        }
        // スクロールした内容が、時刻や電池の表示と重ならないようにする。
        .topBar {
            HStack {
                Text("Bingo")
                    .font(AppFont.screenTitle.font)
                    .foregroundStyle(AppColor.textStrong)
                    .frame(maxWidth: .infinity, minHeight: AppSize.minimumTapTarget, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                AvatarButton(viewModel: profileViewModel) { isShowingProfile = true }
            }
            .padding(.horizontal, AppSpacing.screenHorizontal)
        }
        .background(AppColor.background)
        .sheet(isPresented: $isChoosingBook, onDismiss: createInChosenBook) {
            BingoBookPicker(books: viewModel.creatableBooks, wishCount: viewModel.wishCount(of:)) { chosenBook = $0 }
        }
        .fullScreenCover(item: $viewModel.creation, onDismiss: openCreated) { creation in
            BingoEditorView(
                viewModel: BingoEditorViewModel(
                    bookID: creation.book.id,
                    wishes: creation.wishes,
                    categories: creation.categories,
                    bingoClient: dependencies.bingoClient
                ),
                theme: creation.book.themeColor
            ) { cardID in
                created = OpenedCard(cardID: cardID, bookID: creation.book.id)
            }
        }
        .fullScreenCover(isPresented: $isCreatingBook) {
            BookCreationView(bookClient: dependencies.bookClient)
        }
        .alert(
            "作成画面を開けませんでした",
            isPresented: Binding(
                get: { viewModel.creationErrorMessage != nil },
                set: { if !$0 { viewModel.creationErrorMessage = nil } }
            )
        ) {
            Button("OK") {}
        } message: {
            Text(viewModel.creationErrorMessage ?? "")
        }
    }

    private func openCreated() {
        opened = created
        created = nil
    }

    /// 1枚もないときの案内。どの本で作るかを選んで、ここから作れる。
    @ViewBuilder
    private var emptyGuide: some View {
        if viewModel.creatableBooks.isEmpty {
            BingoEmptyView(message: "Bingoは本の中のWishで作ります\nまず本を作りましょう") {
                Button("本を作る", systemImage: "plus") { isCreatingBook = true }
            }
        } else {
            BingoEmptyView {
                // どの本のWishで作るかがわかるよう、1冊だけのときも選んでもらう。
                Button("Bingoを作成する", systemImage: "plus") { isChoosingBook = true }
            }
        }
    }

    private func createInChosenBook() {
        guard let book = chosenBook else { return }
        chosenBook = nil
        Task { await viewModel.startCreation(in: book) }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.phase {
        case .loading:
            // 端末内の読み込みはすぐ終わるため、ちらつく表示は出さない。
            EmptyView()
        case .failed(let message):
            ErrorRetryView(message: message, retry: viewModel.retry)
        case .loaded where viewModel.items.isEmpty:
            emptyGuide
                .padding(.top, AppSpacing.section * 2)
        case .loaded:
            LazyVGrid(columns: columns, spacing: AppSpacing.bingoCardRow) {
                ForEach(viewModel.items) { item in
                    Button {
                        viewModel.markOpened(bookID: item.book.id)
                        opened = OpenedCard(cardID: item.card.id, bookID: item.book.id)
                    } label: {
                        BingoSummaryCard(item: item)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Bingoを開く")
                }
            }
        }
    }

    /// 文字が大きいときは、本の名前が読めるように1列にする。
    private var columns: [GridItem] {
        Array(
            repeating: GridItem(.flexible(), spacing: AppSpacing.bingoCardColumn),
            count: dynamicTypeSize.isAccessibilitySize ? 1 : 2
        )
    }
}

/// 一覧のカード。小さな表、本の名前、そろったラインの数。
private struct BingoSummaryCard: View {
    let item: BingoListViewModel.Item

    private var lineCount: Int { item.result.lines.count }
    private var progress: WishProgress { item.result.progress }
    private var title: String { item.book.title }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
            BingoGrid(mini: item.card, result: item.result)
            HStack(alignment: .top, spacing: AppSpacing.formInner) {
                BookColorMark(theme: item.book.themeColor)
                    .padding(.top, 2)
                Text(title)
                    .font(AppFont.bingoCardTitle.font)
                    .foregroundStyle(AppColor.textStrong)
                    // 名前の長さが違っても、隣のカードと高さをそろえる。
                    .lineLimit(2, reservesSpace: true)
                    .multilineTextAlignment(.leading)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 4) {
                    lineLabel
                    Spacer(minLength: 0)
                    progressLabel
                }
                VStack(alignment: .leading) {
                    lineLabel
                    progressLabel
                }
            }
        }
        .padding(AppSpacing.cardGap)
        .background(AppColor.surface, in: .rect(cornerRadius: AppRadius.card))
        .overlay { RoundedRectangle(cornerRadius: AppRadius.card).strokeBorder(AppColor.line) }
        // 1枚のカードとして影を付ける。まとめないと、表のマスにも影が付く。
        .compositingGroup()
        .appShadow(.navigationButton)
        .overlay(alignment: .top) {
            if item.number > 1 { tape }
        }
        .overlay(alignment: .topTrailing) {
            if item.isComplete {
                FlowerIllustration(
                    petal: Color(.Palette.Illustration.stampPink),
                    center: Color(.Palette.Illustration.flowerGold),
                    size: AppSize.bingoCompleteFlower
                )
                .offset(x: 4, y: -8)
            }
        }
        .contentShape(.rect(cornerRadius: AppRadius.card))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenLabel)
    }

    private var lineLabel: some View {
        Text(lineCount == 0 ? "まだ0ライン" : "\(lineCount)ライン達成")
            .font(AppFont.chip.font)
            .foregroundStyle(lineCount == 0 ? AppColor.textSub : AppColor.accentText)
            .lineLimit(1)
    }

    private var progressLabel: some View {
        Text("\(progress.completedCount) / \(progress.totalCount)")
            .font(AppFont.caption.font)
            .foregroundStyle(AppColor.text)
            .lineLimit(1)
    }

    private var tape: some View {
        Text("\(item.number)枚目")
            .font(AppFont.tag.font)
            .foregroundStyle(AppColor.textStrong)
            .padding(.horizontal, 14)
            .padding(.vertical, 2)
            .background(AppColor.bingoTape)
            .rotationEffect(.degrees(-2))
            .offset(y: -9)
            // カードの上の端に貼るため、大きくしすぎない。
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private var spokenLabel: String {
        var parts = [title.replacing("\n", with: "")]
        if item.number > 1 { parts.append("\(item.number)枚目") }
        parts.append(lineCount == 0 ? "まだ0ライン" : "\(lineCount)ライン達成")
        parts.append("\(progress.totalCount)マス中\(progress.completedCount)マス達成")
        return parts.joined(separator: "、")
    }
}

#if DEBUG
private struct BingoListPreview: View {
    var body: some View {
        let books = Array(WishBook.samples.prefix(2))
        let samples = books.enumerated().flatMap { index, book in
            (index == 0 ? [BingoSize.three, .five] : [.four]).map { BingoCard.sample(size: $0, bookID: book.id) }
        }
        let dependencies = AppDependencies.preview(
            books: books, wishes: samples.flatMap(\.wishes), bingoCards: samples.map(\.card)
        )
        BingoListView(dependencies: dependencies, profileViewModel: ProfileViewModel(dependencies: dependencies))
    }
}

#Preview("一覧") { BingoListPreview() }

#Preview("ないとき") {
    let dependencies = AppDependencies.preview(books: WishBook.samples)
    BingoListView(dependencies: dependencies, profileViewModel: ProfileViewModel(dependencies: dependencies))
}

#Preview("文字サイズ最大") { BingoListPreview().dynamicTypeSize(.accessibility5) }
#endif
