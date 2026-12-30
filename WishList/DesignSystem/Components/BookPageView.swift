import SwiftUI

/// 開いた本。表紙の上に、方眼紙のページを重ねる。
///
/// めくっている紙が本の外まで持ち上がるように、中身は切り取らない。
struct BookPageView<Content: View>: View {
    let theme: BookThemeColor
    @ViewBuilder let content: Content

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { Color.clear.pagePaper() }
            // 下に重なっているページの端。
            .padding(.trailing, 4)
            .background(AppColor.track, in: .page(spine: AppRadius.pageSpine, edge: AppRadius.pageEdge + 1))
            .padding(EdgeInsets(top: 5, leading: 8, bottom: 5, trailing: 4))
            .background {
                UnevenRoundedRectangle.page(spine: AppRadius.openBookSpine, edge: AppRadius.openBookEdge)
                    .fill(theme.cover)
                    .appShadow(.openBook)
            }
    }
}

extension View {
    /// 方眼紙を敷き、ページの形に切り取る。
    func pagePaper() -> some View {
        background { PagePaper() }
            .clipShape(.page(spine: AppRadius.pageSpine, edge: AppRadius.pageEdge))
    }
}

private extension Shape where Self == UnevenRoundedRectangle {
    /// 左が綴じ目、右が端の、ページの形。
    static func page(spine: CGFloat, edge: CGFloat) -> UnevenRoundedRectangle {
        UnevenRoundedRectangle(
            topLeadingRadius: spine,
            bottomLeadingRadius: spine,
            bottomTrailingRadius: edge,
            topTrailingRadius: edge
        )
    }
}

/// 16間隔の方眼と、左端の綴じ目の影。
private struct PagePaper: View {
    var body: some View {
        AppColor.surface
            .overlay {
                Canvas { context, size in
                    var grid = Path()
                    for x in stride(from: 0.5, to: size.width, by: 16) {
                        grid.move(to: CGPoint(x: x, y: 0))
                        grid.addLine(to: CGPoint(x: x, y: size.height))
                    }
                    for y in stride(from: 0.5, to: size.height, by: 16) {
                        grid.move(to: CGPoint(x: 0, y: y))
                        grid.addLine(to: CGPoint(x: size.width, y: y))
                    }
                    context.stroke(grid, with: .color(AppColor.pageGrid), lineWidth: 1)
                }
            }
            .overlay(alignment: .leading) {
                LinearGradient(
                    colors: [AppColor.shadow.opacity(0.13), AppColor.shadow.opacity(0)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: 16)
            }
            .accessibilityHidden(true)
    }
}

#Preview {
    BookPageView(theme: .dustyPink) { Text("ページ") }
        .padding()
        .background(AppColor.background)
}
