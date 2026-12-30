import CoreGraphics

/// 余白と間隔。
enum AppSpacing {
    /// 画面の左右の余白
    static let screenHorizontal: CGFloat = 16
    /// カードの内側
    static let cardPadding: CGFloat = 16
    /// カードどうしの間隔
    static let cardGap: CGFloat = 12
}

/// 部品の大きさ。
enum AppSize {
    /// 押せる範囲の最小値。見た目が小さい部品でも、縦横ともこれ以上にする
    static let minimumTapTarget: CGFloat = 44
}

/// 角丸。ボタン、チップ、タブバーは`Capsule`を使う。
enum AppRadius {
    /// シートの上側
    static let sheet: CGFloat = 28
    static let card: CGFloat = 22
    static let menu: CGFloat = 18
    static let wishRow: CGFloat = 14
    /// セグメントの外側
    static let segmentTrack: CGFloat = 14
    static let input: CGFloat = 13
    static let bingoCell: CGFloat = 12
    /// セグメントの内側
    static let segmentThumb: CGFloat = 11
    static let calendarCell: CGFloat = 10
}
