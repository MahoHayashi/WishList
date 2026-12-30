import SwiftUI

/// カテゴリを選ぶチップ。見た目の高さは約30、押せる範囲は44。
struct CategoryChip: View {
    let title: String
    let isSelected: Bool
    /// 選択中の色。本の中では、その本の表紙の色にする。
    var selectedColor = AppColor.accent
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(AppFont.chip.font)
                .foregroundStyle(AppColor.textStrong)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(isSelected ? selectedColor : AppColor.surface, in: .capsule)
                .overlay { Capsule().strokeBorder(isSelected ? selectedColor : AppColor.lineStrong) }
                .frame(minHeight: AppSize.minimumTapTarget)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// カテゴリの名前を示す小さなタグ。
struct CategoryTag: View {
    let category: Category

    var body: some View {
        // 自分で追加したカテゴリは、Otherと同じ色にする。
        let colors = (category.preset ?? .other).tagColors
        Text(category.displayName)
            .font(AppFont.tag.font)
            .foregroundStyle(colors.text)
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 1)
            .background(colors.background, in: .capsule)
    }
}

extension Category {
    /// 絵文字があれば、名前の前に付ける。
    var displayName: String {
        emoji.map { "\($0) \(name)" } ?? name
    }
}

#if DEBUG
#Preview {
    let categories = (try? Category.presets(for: UUID())) ?? []
    VStack(alignment: .leading) {
        HStack {
            CategoryChip(title: "すべて", isSelected: true) {}
            CategoryChip(title: "Travel", isSelected: false) {}
        }
        HStack {
            ForEach(BookThemeColor.allCases, id: \.self) { theme in
                CategoryChip(title: "選択", isSelected: true, selectedColor: theme.cover) {}
            }
        }
        ForEach(categories) { CategoryTag(category: $0) }
    }
    .padding()
    .background(AppColor.surface)
}
#endif
