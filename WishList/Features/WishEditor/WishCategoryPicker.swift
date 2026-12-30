import SwiftUI

/// Wishのジャンルを選ぶ欄。
struct WishCategoryPicker: View {
    let categories: [Category]
    /// `nil`は未選択。
    let selectedID: UUID?
    let selectedColor: Color
    let toggle: (UUID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            FormItemTitle("ジャンル")
            FlowLayout {
                ForEach(categories) { category in
                    CategoryChip(
                        title: category.displayName,
                        isSelected: category.id == selectedID,
                        selectedColor: selectedColor
                    ) {
                        toggle(category.id)
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("ジャンル")
        }
    }
}

/// 入力項目の見出し。
struct FormItemTitle: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(AppFont.itemTitle.font)
            .foregroundStyle(AppColor.text)
            .accessibilityAddTraits(.isHeader)
    }
}

#if DEBUG
#Preview {
    let categories = (try? Category.presets(for: UUID())) ?? []
    WishCategoryPicker(categories: categories, selectedID: categories.first?.id, selectedColor: AppColor.sage) { _ in }
        .padding()
        .background(AppColor.surface)
}
#endif
