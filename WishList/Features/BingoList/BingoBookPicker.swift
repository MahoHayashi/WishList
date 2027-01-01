import SwiftUI

/// Bingoを作る本を選ぶシート。選ぶと、すぐに閉じる。
struct BingoBookPicker: View {
    let books: [WishBook]
    let wishCount: (WishBook) -> Int
    let select: (WishBook) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.formInner) {
                Text("Personal Books")
                    .font(AppFont.bookRowTitle.font)
                    .foregroundStyle(AppColor.textStrong)
                    .padding(.leading, 4)
                    .accessibilityAddTraits(.isHeader)
                VStack(spacing: 0) {
                    ForEach(books) { book in
                        if book.id != books.first?.id { AppColor.line.frame(height: 1) }
                        row(book)
                    }
                }
                .background(AppColor.surface, in: .rect(cornerRadius: AppRadius.card))
                .clipShape(.rect(cornerRadius: AppRadius.card))
                .overlay { RoundedRectangle(cornerRadius: AppRadius.card).strokeBorder(AppColor.line) }
            }
            .padding(.horizontal, AppSpacing.screenHorizontal)
            .padding(.top, AppSpacing.cardPadding)
            .padding(.bottom, AppSpacing.section)
        }
        .scrollBounceBehavior(.basedOnSize)
        .topBar {
            SheetHeader(title: "どの本で作りますか？", close: { dismiss() })
                .padding(.top, AppSpacing.screenHorizontal)
        }
        .background(AppColor.background)
        // 文字が大きいときは、最初から画面いっぱいに出す。
        .presentationDetents(dynamicTypeSize > .xLarge ? [.large] : [.height(AppSize.bookPickerHeight), .large])
        .presentationDragIndicator(.hidden)
    }

    private func row(_ book: WishBook) -> some View {
        let title = book.title.replacing("\n", with: "")
        let count = "Wish \(wishCount(book))個"
        return Button {
            select(book)
            dismiss()
        } label: {
            HStack(spacing: AppSpacing.inputHorizontal) {
                BookCoverThumbnail(theme: book.themeColor, decoration: book.decoration)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(AppFont.bookRowTitle.font)
                        .foregroundStyle(AppColor.textStrong)
                    Text(count)
                        .font(AppFont.caption.font)
                        .foregroundStyle(AppColor.textSub)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(AppColor.text)
            }
            .padding(.leading, AppSpacing.inputHorizontal)
            .padding(.trailing, AppSpacing.cardPadding)
            .padding(.vertical, 10)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title)、\(count)")
    }
}

#if DEBUG
private struct BingoBookPickerPreview: View {
    var body: some View {
        Color.clear.sheet(isPresented: .constant(true)) {
            BingoBookPicker(books: WishBook.samples, wishCount: { _ in 30 }, select: { _ in })
        }
    }
}

#Preview { BingoBookPickerPreview() }

#Preview("文字サイズ最大") { BingoBookPickerPreview().dynamicTypeSize(.accessibility5) }
#endif
