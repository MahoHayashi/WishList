import SwiftUI

/// アプリで使う色。値は`Assets.xcassets/Palette`にある。
///
/// `accent`や`sage`の上に白い文字を置かない。文字には`textStrong`を使う。
enum AppColor {
    /// 画面と入力欄の背景
    static let background = Color(.Palette.background)
    /// カード、シート、メニュー、タブバー
    static let surface = Color(.Palette.surface)
    /// 達成済みの行、プロフィールカード
    static let surfaceTint = Color(.Palette.surfaceTint)
    /// セグメントの溝、控えめな丸
    static let track = Color(.Palette.track)
    /// 主要ボタン、選択中、進捗
    static let accent = Color(.Palette.accent)
    /// 選択中のタブ、必須バッジ、トースト
    static let accentSoft = Color(.Palette.accentSoft)
    /// 達成チェック、招待ボタン
    static let sage = Color(.Palette.sage)
    /// 見出し、ボタンの文字、入力した文字
    static let textStrong = Color(.Palette.textStrong)
    /// 本文
    static let text = Color(.Palette.text)
    /// 補足、プレースホルダー
    static let textSub = Color(.Palette.textSub)
    /// ピンク系の文字（必須、追加リンク）
    static let accentText = Color(.Palette.accentText)
    /// カードの枠、区切り線
    static let line = Color(.Palette.line)
    /// 入力欄と未選択チップの枠
    static let lineStrong = Color(.Palette.lineStrong)
    /// 未達成のWishの丸
    static let checkRing = Color(.Palette.checkRing)
    /// 本のページの方眼
    static let pageGrid = Color(.Palette.pageGrid).opacity(0.09)
    /// カレンダーの、Wishのない日とある日
    static let calendarDay = Color(.Palette.calendarDay)
    static let calendarEventDay = Color(.Palette.calendarEventDay)
    /// 本の右側の、選んでいない付箋。選んでいるものは本の表紙の色にする
    static let chapterTab = Color(.Palette.chapterTab)
    /// Bingoの「ランダム配置」のボタン
    static let bingoShuffle = Color(.Palette.bingoShuffle)
    /// Bingoのマス。この順に繰り返して使う
    static let bingoCells = [
        Color(.Palette.BingoCell.pink), Color(.Palette.BingoCell.green), Color(.Palette.BingoCell.yellow),
        Color(.Palette.BingoCell.blue), Color(.Palette.BingoCell.purple),
    ]
    /// 「BINGO!」の6枚の札
    static let bingoTiles = [
        Color(.Palette.BingoTile.pink), Color(.Palette.BingoTile.green), Color(.Palette.BingoTile.yellow),
        Color(.Palette.BingoTile.blue), Color(.Palette.BingoTile.purple), Color(.Palette.BingoTile.pink),
    ]
    /// 「2枚目」のテープ
    static let bingoTape = Color(.Palette.BingoTile.yellow)
    /// 影。濃さは`AppShadow`で決める
    static let shadow = Color(.Palette.shadow)
}

/// 背景と文字の組み合わせ。タグやカレンダーの予定に使う。
struct TagColors {
    let background: Color
    let text: Color

    /// プロフィールの「通知設定」のアイコン
    static let notification = TagColors(
        background: Color(.Palette.TagBackground.study),
        text: Color(.Palette.TagText.study)
    )
    static let calendarPlanned = TagColors(
        background: Color(.Palette.CalendarBackground.planned),
        text: Color(.Palette.CalendarText.planned)
    )
    static let calendarDue = TagColors(
        background: Color(.Palette.CalendarBackground.due),
        text: Color(.Palette.CalendarText.due)
    )
    static let calendarCompleted = TagColors(
        background: Color(.Palette.CalendarBackground.completed),
        text: Color(.Palette.CalendarText.completed)
    )
}

extension CategoryPreset {
    /// タグの色。
    var tagColors: TagColors {
        switch self {
        case .travel:
            TagColors(background: Color(.Palette.TagBackground.travel), text: Color(.Palette.TagText.travel))
        case .food:
            TagColors(background: Color(.Palette.TagBackground.food), text: Color(.Palette.TagText.food))
        case .hobby:
            TagColors(background: Color(.Palette.TagBackground.hobby), text: Color(.Palette.TagText.hobby))
        case .health:
            TagColors(background: Color(.Palette.TagBackground.health), text: Color(.Palette.TagText.health))
        case .study:
            TagColors(background: Color(.Palette.TagBackground.study), text: Color(.Palette.TagText.study))
        case .relationship:
            TagColors(background: Color(.Palette.TagBackground.relationship), text: Color(.Palette.TagText.relationship))
        case .shopping:
            TagColors(background: Color(.Palette.TagBackground.shopping), text: Color(.Palette.TagText.shopping))
        case .other:
            TagColors(background: Color(.Palette.TagBackground.other), text: Color(.Palette.TagText.other))
        }
    }
}

extension BookThemeColor {
    /// 表紙の色。本の進捗バーにも使う。
    var cover: Color {
        switch self {
        case .dustyPink: Color(.Palette.BookCover.dustyPink)
        case .sage: Color(.Palette.BookCover.sage)
        case .blue: Color(.Palette.BookCover.blue)
        case .camel: Color(.Palette.BookCover.camel)
        case .lavender: Color(.Palette.BookCover.lavender)
        case .beige: Color(.Palette.BookCover.beige)
        }
    }

    /// 背表紙の色。
    var spine: Color {
        switch self {
        case .dustyPink: Color(.Palette.BookSpine.dustyPink)
        case .sage: Color(.Palette.BookSpine.sage)
        case .blue: Color(.Palette.BookSpine.blue)
        case .camel: Color(.Palette.BookSpine.camel)
        case .lavender: Color(.Palette.BookSpine.lavender)
        case .beige: Color(.Palette.BookSpine.beige)
        }
    }
}
