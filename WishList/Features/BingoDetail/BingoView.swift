import SwiftUI

/// 本の「Bingo」の章。`BookPageView`の中に置く。
struct BingoView: View {
    private let book: WishBook
    private let dependencies: AppDependencies
    @State private var viewModel: BingoViewModel
    @State private var isCreating = false

    init(book: WishBook, dependencies: AppDependencies) {
        self.book = book
        self.dependencies = dependencies
        _viewModel = State(initialValue: BingoViewModel(
            bookID: book.id,
            bingoClient: dependencies.bingoClient,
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
                page
            }
        }
        .task(id: viewModel.attempt) { await viewModel.observe() }
        .fullScreenCover(isPresented: $isCreating) {
            BingoEditorView(
                viewModel: BingoEditorViewModel(
                    bookID: book.id,
                    wishes: viewModel.wishes,
                    categories: viewModel.categories,
                    bingoClient: dependencies.bingoClient
                ),
                theme: book.themeColor
            )
        }
    }

    private var page: some View {
        GeometryReader { geometry in
            ScrollView {
                Group {
                    if let card = viewModel.card {
                        board(card)
                    } else {
                        BingoEmptyView { isCreating = true }
                    }
                }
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

    private func board(_ card: BingoCard) -> some View {
        let result = viewModel.result(of: card)
        return VStack(alignment: .leading, spacing: 0) {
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
            BingoGrid(card: card, result: result, title: viewModel.title(of:), photo: viewModel.photo(of:))
        }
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
