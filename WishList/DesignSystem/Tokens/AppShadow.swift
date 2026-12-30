import SwiftUI

/// 影。`.appShadow(.book)`のように使う。
enum AppShadow: CaseIterable {
    /// ナビゲーションの丸ボタン
    case navigationButton
    case tabBar
    /// 表紙
    case book
    case openBook
    case menu
    case sheet
    /// セグメントの選択中のつまみ
    case segmentThumb
    /// 表紙に貼った写真
    case photoPrint

    /// 位置、CSSでのぼかし、濃さ。`DESIGN.md`の表と同じ値。
    private var values: (x: CGFloat, y: CGFloat, cssBlur: CGFloat, opacity: Double) {
        switch self {
        case .navigationButton: (0, 2, 8, 0.07)
        case .tabBar: (0, 6, 20, 0.13)
        case .book: (3, 4, 10, 0.24)
        case .openBook: (0, 6, 18, 0.16)
        case .menu: (0, 12, 32, 0.20)
        case .sheet: (0, -8, 28, 0.20)
        case .segmentThumb: (0, 1, 4, 0.18)
        case .photoPrint: (0, 1, 4, 0.25)
        }
    }

    var x: CGFloat { values.x }
    var y: CGFloat { values.y }
    var color: Color { AppColor.shadow.opacity(values.opacity) }
    /// SwiftUIのぼかしは、CSSの約半分の値で近い見た目になる。
    var radius: CGFloat { values.cssBlur / 2 }
}

extension View {
    func appShadow(_ shadow: AppShadow) -> some View {
        self.shadow(color: shadow.color, radius: shadow.radius, x: shadow.x, y: shadow.y)
    }
}
