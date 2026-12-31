import SwiftUI

/// 本の章。付箋で切り替える。
enum BookChapter: String, CaseIterable {
    case wishList = "WishList"
    case bingo = "Bingo"

    fileprivate var tabHeight: CGFloat {
        switch self {
        case .wishList: 100
        case .bingo: 84
        }
    }
}

/// 開いた本の右端からはみ出す、縦書きの付箋。
struct ChapterTabs: View {
    @Binding var selection: BookChapter
    /// 選んでいる付箋の色。本の表紙と同じ色にする。
    let selectedColor: Color

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.formInner) {
            ForEach(BookChapter.allCases, id: \.self) { chapter in
                tab(chapter)
            }
        }
        .padding(.top, AppSpacing.chapterTabTop)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("章")
    }

    private func tab(_ chapter: BookChapter) -> some View {
        let isSelected = chapter == selection
        return Button {
            selection = chapter
        } label: {
            Text(chapter.rawValue)
                .font(AppFont.chapterTab.font)
                .foregroundStyle(AppColor.textStrong)
                .fixedSize()
                // 付箋の大きさは変えられないので、文字が大きいときは長押しの拡大表示で読めるようにする。
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .rotationEffect(.degrees(90))
                .frame(
                    width: isSelected ? AppSize.chapterTabSelectedWidth : AppSize.chapterTabWidth,
                    height: chapter.tabHeight
                )
                .background {
                    UnevenRoundedRectangle(
                        bottomTrailingRadius: AppRadius.chapterTab, topTrailingRadius: AppRadius.chapterTab
                    )
                    .fill(isSelected ? selectedColor : AppColor.chapterTab)
                    .appShadow(.book)
                }
                // 見た目は細いので、画面の端まで押せるようにする。
                .frame(width: AppSize.minimumTapTarget, alignment: .leading)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(chapter.rawValue)の章")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityShowsLargeContentViewer { Text(chapter.rawValue) }
    }
}

#Preview {
    @Previewable @State var chapter = BookChapter.wishList
    HStack(alignment: .top, spacing: 0) {
        BookPageView(theme: .dustyPink) { Text(chapter.rawValue) }.zIndex(1)
        ChapterTabs(selection: $chapter, selectedColor: BookThemeColor.dustyPink.cover)
    }
    .padding(.leading, 10)
    .background(AppColor.background)
}
