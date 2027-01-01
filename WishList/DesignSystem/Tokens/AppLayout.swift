import CoreGraphics

/// 余白と間隔。
enum AppSpacing {
    /// 画面の左右の余白
    static let screenHorizontal: CGFloat = 16
    /// カードの内側
    static let cardPadding: CGFloat = 16
    /// カードどうしの間隔
    static let cardGap: CGFloat = 12
    /// 画面の中のまとまりどうしの間隔
    static let section: CGFloat = 24
    /// 本棚の本どうしの間隔
    static let shelfBook: CGFloat = 20
    /// 何もないときの文の上
    static let emptyStateTop: CGFloat = 160
    /// 入力項目の見出しと欄の間
    static let fieldLabel: CGFloat = 6
    /// Wishの行の間隔
    static let wishRow: CGFloat = 6
    /// 本のページの内側。左は綴じ目があるので広い
    static let pageLeading: CGFloat = 24
    static let pageTrailing: CGFloat = 12
    /// カレンダーのマスの間隔
    static let calendarCell: CGFloat = 4
    /// Bingoのマスの間隔。3×3と、それより細かいとき
    static let bingoCell: CGFloat = 9
    static let bingoCellDense: CGFloat = 6
    /// Bingoの一覧の、小さな表のマスの間隔。3×3と、それより細かいとき
    static let bingoMiniCell: CGFloat = 6
    static let bingoMiniCellDense: CGFloat = 4
    /// Bingoの一覧のカードの間隔
    static let bingoCardColumn: CGFloat = 14
    static let bingoCardRow: CGFloat = 20
    /// 「BINGO!」の札の間隔
    static let bingoTile: CGFloat = 5
    /// 開いた本の上から、最初の付箋まで
    static let chapterTabTop: CGFloat = 26
    /// 入力項目どうしの間隔
    static let formItem: CGFloat = 22
    /// 入力項目の中の部品どうしの間隔
    static let formInner: CGFloat = 8
    /// 入力欄の左右の内側
    static let inputHorizontal: CGFloat = 14
}

/// 部品の大きさ。
enum AppSize {
    /// 押せる範囲の最小値。見た目が小さい部品でも、縦横ともこれ以上にする
    static let minimumTapTarget: CGFloat = 44
    static let inputHeight: CGFloat = 48
    /// プロフィールの「設定」の行の、丸いアイコン
    static let settingsIcon: CGFloat = 42
    /// Wishの行の高さ
    static let wishRowHeight: CGFloat = 70
    /// Wishの行に出す代表の写真
    static let wishRowPhoto: CGFloat = 44
    /// プロフィールの画面のアバター
    static let profileAvatar: CGFloat = 88
    /// カレンダーの1日のマス
    static let calendarCellHeight: CGFloat = 46
    /// 編集のシートに並べる写真
    static let photoThumbnail: CGFloat = 84
    /// 複数行の入力欄
    static let multilineInputHeight: CGFloat = 96
    /// 見出しが中に入った欄（開始・終了）
    static let periodFieldHeight: CGFloat = 56
    /// 本の右側の付箋。選んでいるものは、少し外へ出す
    static let chapterTabWidth: CGFloat = 34
    static let chapterTabSelectedWidth: CGFloat = 38
    /// Bingoの達成したマスのチェック。3×3と、それより細かいとき
    static let bingoCheck: CGFloat = 20
    static let bingoCheckDense: CGFloat = 15
    /// Bingoの一覧の、小さな表のチェック
    static let bingoMiniCheck: CGFloat = 20
    static let bingoMiniCheckDense: CGFloat = 12
    /// 「BINGO!」の札
    static let bingoTile = CGSize(width: 41, height: 46)
    /// Bingoの一覧のカードに付ける、本の色の印
    static let bookMark = CGSize(width: 12, height: 16)
    /// 全部のマスを達成したカードの花
    static let bingoCompleteFlower: CGFloat = 34
    /// Bingoの表の上の「2ライン達成」の行
    static let bingoLineCountHeight: CGFloat = 30
    /// 本を選ぶシートに並べる表紙と、シートの高さ
    static let bookThumbnail = CGSize(width: 50, height: 64)
    static let bookPickerHeight: CGFloat = 534
    /// 未作成の画面に置くBingoの絵
    static let bingoIllustration: CGFloat = 206
    /// ナビゲーションの「完了」「保存」の幅
    static let primaryButtonMinWidth: CGFloat = 64

    /// 本棚の本の幅。2冊が画面に収まり、3冊目の端が少し見える大きさにする。
    static func shelfBookWidth(in shelfWidth: CGFloat) -> CGFloat {
        let nextBookPeek: CGFloat = 16
        // 横向きなど幅が広いときに、本が大きくなりすぎないようにする。
        let maximum: CGFloat = 190
        let width = (shelfWidth - AppSpacing.screenHorizontal - AppSpacing.shelfBook * 2 - nextBookPeek) / 2
        return min(max(width, 0), maximum)
    }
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
    /// Bingoの一覧の、小さな表のマス。3×3と、それより細かいとき
    static let bingoMiniCell: CGFloat = 9
    static let bingoMiniCellDense: CGFloat = 6
    static let chapterTab: CGFloat = 6
    /// セグメントの内側
    static let segmentThumb: CGFloat = 11
    static let calendarCell: CGFloat = 10
    /// 本の背表紙側
    static let bookSpine: CGFloat = 4
    /// 本の開く側
    static let bookEdge: CGFloat = 13
    /// 開いた本の背表紙側と、開く側
    static let openBookSpine: CGFloat = 8
    static let openBookEdge: CGFloat = 16
    static let pageSpine: CGFloat = 3
    static let pageEdge: CGFloat = 11
    /// 表紙の白いラベル
    static let bookLabel: CGFloat = 6
}
