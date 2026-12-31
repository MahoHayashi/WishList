import SwiftUI

/// 本のページの一番下。ページ番号と、前後のページへのボタン。
struct PageFooter: View {
    let context: PageTurnContext
    let pageCount: Int

    var body: some View {
        // 文字が大きくて入らないときは、矢印だけにする。
        ViewThatFits(in: .horizontal) {
            row(showsLabels: true)
            row(showsLabels: false)
        }
    }

    private func row(showsLabels: Bool) -> some View {
        HStack(spacing: 0) {
            button("前のページ", systemImage: "chevron.left", isForward: false, showsLabel: showsLabels)
            Spacer(minLength: 0)
            Text("Page \(context.index + 1) / \(pageCount)")
                .font(AppFont.pageNumber.font)
                .foregroundStyle(AppColor.text)
                .lineLimit(1)
                .fixedSize()
                .accessibilityLabel("\(pageCount)ページ中\(context.index + 1)ページ目")
            Spacer(minLength: 0)
            button("次のページ", systemImage: "chevron.right", isForward: true, showsLabel: showsLabels)
        }
    }

    private func button(_ title: String, systemImage: String, isForward: Bool, showsLabel: Bool) -> some View {
        let destination = context.index + (isForward ? 1 : -1)
        let isEnabled = (0..<pageCount).contains(destination)
        return Button {
            context.turnPage(destination)
        } label: {
            HStack(spacing: 4) {
                if !isForward { Image(systemName: systemImage) }
                if showsLabel { Text(title).fixedSize() }
                if isForward { Image(systemName: systemImage) }
            }
            .font(AppFont.chip.font)
            .foregroundStyle(isEnabled ? AppColor.textStrong : AppColor.textSub.opacity(0.5))
            .padding(.horizontal, 6)
            .frame(minWidth: AppSize.minimumTapTarget, minHeight: AppSize.minimumTapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityLabel(title)
    }
}

#Preview {
    PageFooter(context: PageTurnContext(index: 0, isImage: false) { _ in }, pageCount: 2)
        .padding()
}
