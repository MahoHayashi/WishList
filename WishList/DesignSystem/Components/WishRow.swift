import SwiftUI

/// Wishの一覧の1行。
struct WishRow: View {
    let wish: Wish
    /// `nil`はカテゴリ未選択。
    let category: Category?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(spacing: 0) {
            checkmark
                .frame(width: 48)
            VStack(alignment: .leading, spacing: 4) {
                Text(wish.title)
                    .font(AppFont.itemTitle.font)
                    .foregroundStyle(AppColor.textStrong)
                    .lineLimit(2)
                if category != nil || !dates.isEmpty {
                    // 文字が大きいときは横に入らないので、縦に並べる。
                    let layout = dynamicTypeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                        : AnyLayout(HStackLayout(spacing: 7))
                    layout {
                        if let category { CategoryTag(category: category) }
                        if !dates.isEmpty {
                            Text(dates.map { "\($0.label) \($0.date.displayText)" }.joined(separator: "  "))
                                .font(AppFont.caption.font)
                                .foregroundStyle(AppColor.textSub)
                                .lineLimit(1)
                                .minimumScaleFactor(0.5)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if wish.isCompleted {
                FlowerIllustration(
                    petal: Color(.Palette.Illustration.stampPink),
                    center: Color(.Palette.Illustration.flowerGold),
                    size: 30
                )
            }
        }
        .padding(.trailing, 10)
        .frame(maxHeight: .infinity)
        .background(wish.isCompleted ? AppColor.surfaceTint : AppColor.surface, in: .rect(cornerRadius: AppRadius.wishRow))
        .overlay { RoundedRectangle(cornerRadius: AppRadius.wishRow).strokeBorder(AppColor.line) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(wish.title)
        .accessibilityValue(spokenDetail)
    }

    /// 達成したかどうかの印。
    private var checkmark: some View {
        Circle()
            .fill(wish.isCompleted ? AppColor.sage : .clear)
            .strokeBorder(wish.isCompleted ? AppColor.sage : AppColor.checkRing, lineWidth: 1.8)
            .frame(width: 24, height: 24)
            .overlay {
                if wish.isCompleted {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(AppColor.textStrong)
                }
            }
    }

    /// 達成済みは達成日だけ、未達成は予定日と期限を出す。
    private var dates: [(label: String, date: LocalDate)] {
        if let completedDate = wish.completedDate { return [("達成", completedDate)] }
        return [("予定", wish.plannedDate), ("期限", wish.dueDate)].compactMap { label, date in
            date.map { (label, $0) }
        }
    }

    private var spokenDetail: String {
        let state = wish.isCompleted ? "達成済み" : "未達成"
        return ([state, category?.displayName].compactMap(\.self) + dates.map { "\($0.label) \($0.date.spokenText)" })
            .joined(separator: "、")
    }
}
