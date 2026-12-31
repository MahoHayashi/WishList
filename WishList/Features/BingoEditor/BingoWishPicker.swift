import SwiftUI

/// Bingoのマスに入れるWishを選ぶシート。選ぶと、すぐに閉じる。
struct BingoWishPicker: View {
    let wishes: [Wish]
    let categories: [Category]
    let card: BingoCard
    let position: Int
    let theme: BookThemeColor
    /// 選んだWishを渡す。`nil`は、マスから外す。
    let select: (UUID?) -> Void

    /// 絞り込んでいるカテゴリ。`nil`は「すべて」。
    @State private var categoryID: UUID?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var currentWishID: UUID? { card.wishIDs[position] }
    private var filteredWishes: [Wish] { wishes.filter { categoryID == nil || $0.categoryID == categoryID } }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: AppSpacing.wishRow) {
                ForEach(filteredWishes) { row($0) }
                if filteredWishes.isEmpty {
                    Text(wishes.isEmpty ? "まだWishがありません" : "このカテゴリのWishはありません")
                        .font(AppFont.input.font)
                        .foregroundStyle(AppColor.textSub)
                        .multilineTextAlignment(.center)
                        .padding(.vertical, AppSpacing.section)
                }
            }
            .padding(.horizontal, AppSpacing.screenHorizontal)
            .padding(.bottom, AppSpacing.screenHorizontal)
        }
        .topBar(background: AppColor.surface) {
            VStack(spacing: AppSpacing.fieldLabel) {
                SheetHeader(title: "Wishを選ぶ", titleFont: .formSheetTitle, close: { dismiss() })
                chips
            }
            .padding(.top, AppSpacing.screenHorizontal)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if currentWishID != nil { removeButton }
        }
        .background(AppColor.surface)
        .presentationDetents(dynamicTypeSize > .xLarge ? [.large] : [.medium, .large])
        .presentationDragIndicator(.hidden)
    }

    private var chips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                CategoryChip(title: "すべて", isSelected: categoryID == nil, selectedColor: theme.cover) { categoryID = nil }
                ForEach(categories) { category in
                    CategoryChip(
                        title: category.displayName, isSelected: categoryID == category.id, selectedColor: theme.cover
                    ) {
                        categoryID = category.id
                    }
                }
            }
            .padding(.horizontal, AppSpacing.screenHorizontal)
        }
        .scrollIndicators(.hidden)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("カテゴリで絞り込む")
    }

    private func row(_ wish: Wish) -> some View {
        let isCurrent = wish.id == currentWishID
        let isPlacedElsewhere = !isCurrent && card.placedWishIDs.contains(wish.id)
        return Button {
            select(wish.id)
            dismiss()
        } label: {
            HStack(spacing: AppSpacing.formInner) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(wish.title)
                        .font(AppFont.itemTitle.font)
                        .foregroundStyle(AppColor.textStrong)
                        .multilineTextAlignment(.leading)
                    HStack(spacing: 7) {
                        if let category = categories.first(where: { $0.id == wish.categoryID }) {
                            CategoryTag(category: category)
                        }
                        if wish.isCompleted { note("達成済み") }
                    }
                }
                Spacer(minLength: 0)
                if isCurrent {
                    Image(systemName: "checkmark").foregroundStyle(AppColor.textStrong)
                } else if isPlacedElsewhere {
                    note("配置ずみ")
                }
            }
            .padding(.horizontal, AppSpacing.inputHorizontal)
            .padding(.vertical, AppSpacing.formInner)
            .frame(maxWidth: .infinity, minHeight: AppSize.periodFieldHeight, alignment: .leading)
            .background(
                wish.isCompleted ? AppColor.surfaceTint : AppColor.background, in: .rect(cornerRadius: AppRadius.wishRow)
            )
            .overlay { RoundedRectangle(cornerRadius: AppRadius.wishRow).strokeBorder(AppColor.line) }
            .opacity(isPlacedElsewhere ? 0.5 : 1)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(isPlacedElsewhere)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(AppFont.caption.font)
            .foregroundStyle(AppColor.textSub)
            .fixedSize()
    }

    private var removeButton: some View {
        Button {
            select(nil)
            dismiss()
        } label: {
            Text("マスから外す")
                .font(AppFont.button.font)
                .foregroundStyle(AppColor.accentText)
                .frame(maxWidth: .infinity, minHeight: AppSize.minimumTapTarget)
                .overlay { Capsule().strokeBorder(AppColor.accentText) }
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, AppSpacing.screenHorizontal)
        .padding(.vertical, AppSpacing.formInner)
        .background(AppColor.surface)
    }
}

#if DEBUG
#Preview {
    if let book = WishBook.samples.first, let categories = try? Category.presets(for: book.id) {
        let wishes = Wish.detailSamples(for: book, categories: categories)
        let card: BingoCard = {
            var card = BingoCard(id: UUID(), bookID: book.id, size: .three, prefersFreeCenter: false, createdAt: .now)
            for position in 0..<2 { try? card.place(wishes[position].id, at: position) }
            return card
        }()
        Color.clear.sheet(isPresented: .constant(true)) {
            BingoWishPicker(
                wishes: wishes, categories: categories, card: card, position: 0, theme: book.themeColor, select: { _ in }
            )
        }
    }
}
#endif
