import SwiftUI

/// 文字の用途ごとの書体とサイズ。`.font(AppFont.screenTitle.font)`のように使う。
///
/// サイズは標準の文字サイズ設定のときの値で、Dynamic Typeに合わせて変わる。
enum AppFont: CaseIterable {
    /// 画面名（My WishList、Calendar）
    case screenTitle
    /// 章の見出し（WishList、WishBingo）、Profile
    case chapterTitle
    /// 本を作る画面と、年月を選ぶシートのタイトル
    case sheetTitle
    /// Wishやカテゴリを入力するシートのタイトル。入力項目の見出しと同じ書体にする。
    case formSheetTitle
    /// セクション、月、日付の見出し
    case sectionTitle
    /// 本の詳細のナビゲーションタイトル
    case bookNavigationTitle
    /// 本を選ぶシートの、見出しと本の名前
    case bookRowTitle
    /// 表紙の本のタイトル
    case coverTitle
    /// 本を作る画面の、表紙の見本のタイトル
    case coverPreviewTitle
    /// 本のページ番号
    case pageNumber
    /// 本の右側の付箋
    case chapterTab
    /// Bingoのマス。3×3、4×4、5×5の順に小さくする
    case bingoCellLarge, bingoCellMedium, bingoCellSmall
    /// 「BINGO!」の札
    case bingoTile
    /// Bingoの一覧のカードに書く本の名前
    case bingoCardTitle
    /// 入力した文字
    case input
    /// 選んだ値（開始・終了の年月）
    case fieldValue
    /// ボタン、メニュー
    case button
    /// Wishのタイトル、入力項目の見出し
    case itemTitle
    /// チップ
    case chip
    /// 補足（日付、本の名前）
    case caption
    /// タグ、タブ名
    case tag
    /// 表紙の対象期間
    case coverPeriod

    /// フォントの内部名（PostScript名）。
    enum Face: String, CaseIterable {
        case klee = "KleeOne-SemiBold"
        case zenMaru = "ZenMaruGothic-Medium"
        case zenMaruBold = "ZenMaruGothic-Bold"
    }

    var face: Face {
        switch self {
        case .screenTitle, .chapterTitle, .sheetTitle, .sectionTitle, .bookNavigationTitle, .bookRowTitle, .coverTitle, .coverPreviewTitle, .pageNumber, .chapterTab, .bingoTile, .bingoCardTitle: .klee
        case .input, .caption, .coverPeriod: .zenMaru
        case .formSheetTitle, .fieldValue, .button, .itemTitle, .chip, .tag, .bingoCellLarge, .bingoCellMedium, .bingoCellSmall: .zenMaruBold
        }
    }

    var size: CGFloat {
        switch self {
        case .bingoTile: 30
        case .screenTitle: 27
        case .chapterTitle: 24
        case .sheetTitle, .formSheetTitle: 19
        case .sectionTitle: 18
        case .bookNavigationTitle: 17
        case .bookRowTitle, .input, .fieldValue: 16
        case .button, .chapterTab: 15
        case .itemTitle, .pageNumber, .bingoCardTitle: 14
        case .coverTitle, .chip, .bingoCellLarge: 13
        case .caption: 12
        case .tag, .coverPreviewTitle, .bingoCellMedium: 11
        case .coverPeriod, .bingoCellSmall: 10
        }
    }

    /// 文字サイズ設定を変えたときに、どの標準スタイルと同じ割合で変えるか。
    private var relativeStyle: Font.TextStyle {
        switch self {
        case .screenTitle, .bingoTile: .title
        case .chapterTitle: .title2
        case .sheetTitle, .formSheetTitle, .sectionTitle: .title3
        case .bookNavigationTitle: .headline
        case .bookRowTitle, .input, .fieldValue: .body
        case .button, .itemTitle, .pageNumber, .chapterTab, .bingoCardTitle: .subheadline
        case .coverTitle, .chip, .bingoCellLarge: .footnote
        case .caption: .caption
        case .tag, .coverPeriod, .coverPreviewTitle, .bingoCellMedium, .bingoCellSmall: .caption2
        }
    }

    var font: Font { font(scale: 1) }

    /// 表紙のように、部品の大きさに合わせて文字も拡大するときに使う。
    func font(scale: CGFloat) -> Font {
        .custom(face.rawValue, size: size * scale, relativeTo: relativeStyle)
    }
}
