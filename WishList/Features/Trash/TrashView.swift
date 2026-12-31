import SwiftUI

/// ゴミ箱。`NavigationStack`の中に表示する。
struct TrashView: View {
    @State private var viewModel: TrashViewModel
    @State private var deletingBook: WishBook?

    init(bookClient: BookClient) {
        _viewModel = State(initialValue: TrashViewModel(bookClient: bookClient))
    }

    var body: some View {
        ScrollView {
            content
                .frame(maxWidth: .infinity)
                .padding(AppSpacing.screenHorizontal)
        }
        .background(AppColor.background)
        .navigationTitle("ゴミ箱")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("ゴミ箱")
                    .font(AppFont.bookNavigationTitle.font)
                    .foregroundStyle(AppColor.textStrong)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .alert(
            "この本を完全に削除しますか？",
            isPresented: Binding(get: { deletingBook != nil }, set: { if !$0 { deletingBook = nil } }),
            presenting: deletingBook
        ) { book in
            Button("完全に削除", role: .destructive) { Task { await viewModel.delete(book) } }
            Button("キャンセル", role: .cancel) {}
        } message: { book in
            Text("「\(book.title.replacing("\n", with: ""))」のWish、写真、コメントもすべて削除され、元に戻せません。")
        }
        // アラートを2つ同じ場所に付けないよう、エラーは背景に付ける。
        .background {
            Color.clear.alert(
                viewModel.errorTitle,
                isPresented: Binding(get: { viewModel.errorMessage != nil }, set: { if !$0 { viewModel.errorMessage = nil } })
            ) {
                Button("OK") {}
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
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
        case .loaded where viewModel.books.isEmpty:
            Text("ゴミ箱は空です")
                .font(AppFont.input.font)
                .foregroundStyle(AppColor.textSub)
                .padding(.top, AppSpacing.emptyStateTop)
        case .loaded:
            VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
                Text("ゴミ箱に入れてから\(WishBook.trashRetentionDays)日たつと、完全に削除されます。")
                    .font(AppFont.caption.font)
                    .foregroundStyle(AppColor.textSub)
                ForEach(viewModel.books) { book in
                    TrashedBookCard(
                        book: book,
                        remainingDays: viewModel.remainingDays(of: book),
                        restore: { Task { await viewModel.restore(book) } },
                        delete: { deletingBook = book }
                    )
                    .disabled(viewModel.processingIDs.contains(book.id))
                }
            }
        }
    }
}

/// ゴミ箱の本1冊。
private struct TrashedBookCard: View {
    let book: WishBook
    let remainingDays: Int
    let restore: () -> Void
    let delete: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // 文字が大きいときは、表紙の横に入らないので縦に並べる。
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppSpacing.cardGap))
            : AnyLayout(HStackLayout(spacing: AppSpacing.cardPadding))
        layout {
            BookCoverPreview(title: book.title, theme: book.themeColor, decoration: book.decoration)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: AppSpacing.formInner) {
                Text(book.title.replacing("\n", with: ""))
                    .font(AppFont.itemTitle.font)
                    .foregroundStyle(AppColor.textStrong)
                    .lineLimit(2)
                    .accessibilityAddTraits(.isHeader)
                Text("あと\(remainingDays)日で完全に削除")
                    .font(AppFont.caption.font)
                    .foregroundStyle(AppColor.textSub)
                Spacer(minLength: 0)
                Button("元に戻す", action: restore)
                    .buttonStyle(.primary)
                    .accessibilityLabel("\(book.title)を元に戻す")
                Button("完全に削除", action: delete)
                    .buttonStyle(.plain)
                    .font(AppFont.button.font)
                    .foregroundStyle(AppColor.accentText)
                    .padding(.horizontal, AppSpacing.cardPadding)
                    .frame(minHeight: AppSize.minimumTapTarget)
                    .contentShape(.rect)
                    .accessibilityLabel("\(book.title)を完全に削除")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(AppSpacing.cardPadding)
        .background(AppColor.surface, in: .rect(cornerRadius: AppRadius.card))
        .overlay { RoundedRectangle(cornerRadius: AppRadius.card).strokeBorder(AppColor.line) }
    }
}

#if DEBUG
#Preview("本があるとき") {
    let books = WishBook.samples.map { book in
        var book = book
        book.deletedAt = .now
        return book
    }
    NavigationStack { TrashView(bookClient: .preview(books)) }
}

#Preview("空のとき") {
    NavigationStack { TrashView(bookClient: .preview([])) }
}

#Preview("文字サイズ最大") {
    let books = WishBook.samples.map { book in
        var book = book
        book.deletedAt = .now
        return book
    }
    NavigationStack { TrashView(bookClient: .preview(books)) }
        .dynamicTypeSize(.accessibility5)
}
#endif
