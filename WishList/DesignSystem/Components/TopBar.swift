import SwiftUI

extension View {
    /// 画面の上に固定する操作ボタンの列。下の内容は、この下に潜ってスクロールする。
    @ViewBuilder
    func topBar(@ViewBuilder _ content: () -> some View) -> some View {
        if #available(iOS 26, *) {
            // 潜った内容は自動でぼけるので、ガラスのボタンや文字と重なっても読める。
            safeAreaBar(edge: .top, content: content)
        } else {
            let bar = content()
            safeAreaInset(edge: .top, spacing: 0) {
                bar.background(AppColor.background)
            }
        }
    }
}
