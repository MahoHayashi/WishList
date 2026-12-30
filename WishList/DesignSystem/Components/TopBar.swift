import SwiftUI

extension View {
    /// 画面の上に固定する操作ボタンの列。下の内容は、この下に潜ってスクロールする。
    /// `background`はiOS 25以前で使う、下の内容を隠す色。
    @ViewBuilder
    func topBar(background: Color = AppColor.background, @ViewBuilder _ content: () -> some View) -> some View {
        if #available(iOS 26, *) {
            // 潜った内容は自動でぼけるので、ガラスのボタンや文字と重なっても読める。
            safeAreaBar(edge: .top, content: content)
        } else {
            let bar = content()
            safeAreaInset(edge: .top, spacing: 0) {
                bar.background(background)
            }
        }
    }
}
