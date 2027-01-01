import SwiftUI

/// Wishの一覧の1行。左の丸で達成を切り替え、それより右で編集か思い出を開く。
///
/// `toggleCompletion`を渡さないと、丸は印だけになり、行のどこを押しても開く。
struct WishRow: View {
    let wish: Wish
    /// `nil`はカテゴリ未選択。
    let category: Category?
    /// 達成済みのWishの代表の写真。`nil`のときは花のスタンプを出す。
    var photo: CGImage?
    var toggleCompletion: (() -> Void)?
    let open: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            checkmark
                .frame(width: 48)
                .frame(maxHeight: .infinity)
                .onTap(toggleCompletion ?? open)
                .accessibilityLabel("\(wish.title)の達成")
                .accessibilityValue(wish.isCompleted ? "達成済み" : "未達成")
                .accessibilityHidden(toggleCompletion == nil)
            detail
                .frame(maxHeight: .infinity)
                .onTap(open)
                .accessibilityLabel(wish.title)
                .accessibilityValue(spokenDetail)
                .accessibilityHint(wish.isCompleted ? "思い出を開きます" : "編集します")
        }
        .background(wish.isCompleted ? AppColor.surfaceTint : AppColor.surface, in: .rect(cornerRadius: AppRadius.wishRow))
        .overlay { RoundedRectangle(cornerRadius: AppRadius.wishRow).strokeBorder(AppColor.line) }
    }

    private var detail: some View {
        HStack(spacing: 0) {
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
            stamp
        }
        .padding(.trailing, 10)
    }

    /// 達成すると、上から押されるように出る花のスタンプ。代表の写真があれば、代わりに写真を出す。
    private var stamp: some View {
        ZStack {
            if wish.isCompleted, let photo {
                Image(decorative: photo, scale: 1)
                    .resizable()
                    .scaledToFill()
                    .frame(width: AppSize.wishRowPhoto, height: AppSize.wishRowPhoto)
                    .clipShape(.rect(cornerRadius: AppRadius.calendarCell))
                    .transition(.opacity)
            } else if wish.isCompleted {
                FlowerIllustration(
                    petal: Color(.Palette.Illustration.stampPink),
                    center: Color(.Palette.Illustration.flowerGold),
                    size: 30
                )
                .transition(reduceMotion ? .opacity : .scale(scale: 2.2).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.4, bounce: 0.45), value: wish.isCompleted)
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
        return ([state, category?.displayName, photo == nil ? nil : "写真あり"].compactMap(\.self) + dates.map { "\($0.label) \($0.date.spokenText)" })
            .joined(separator: "、")
    }
}

private extension View {
    /// 全体を押せるようにする。
    ///
    /// `Button`にすると、行の上から始めたスワイプを受け取ってしまい、ページをめくれなくなる。
    func onTap(_ action: @escaping () -> Void) -> some View {
        contentShape(.rect)
            .onTapGesture(perform: action)
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default, action)
    }
}
