import SwiftUI

/// 本の章の見出しと進捗。
struct ChapterHeader: View {
    let title: String
    let progress: WishProgress
    /// 「2 / 9」の後ろに付ける文字。
    var unit = ""
    /// VoiceOverで読み上げる進捗
    let spokenProgress: String
    let color: Color

    var body: some View {
        // 文字が大きくて横に入らないときは、縦に並べる。
        ViewThatFits(in: .horizontal) {
            HStack {
                ChapterTitle(title)
                Spacer()
                progressView.frame(width: 116)
            }
            VStack(alignment: .leading) {
                ChapterTitle(title)
                progressView
            }
            .padding(.bottom, AppSpacing.formInner)
        }
    }

    private var progressView: some View {
        VStack(alignment: .trailing, spacing: 4) {
            Text("\(progress.completedCount) / \(progress.totalCount)\(unit)")
                .font(AppFont.tag.font)
                .foregroundStyle(AppColor.text)
                .lineLimit(1)
            ProgressBar(fraction: progress.fraction, color: color, height: 6)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenProgress)
    }
}

/// 本の章の見出し。進捗がない画面では、これだけを使う。
struct ChapterTitle: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(AppFont.chapterTitle.font)
            .foregroundStyle(AppColor.textStrong)
            .fixedSize()
            .accessibilityAddTraits(.isHeader)
    }
}

#Preview {
    ChapterHeader(
        title: "WishBingo",
        progress: WishProgress(completedCount: 5, totalCount: 9),
        spokenProgress: "9マス中5マス達成",
        color: AppColor.accent
    )
    .padding()
}
