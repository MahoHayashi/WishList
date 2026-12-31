#if DEBUG
import Foundation

nonisolated extension BingoClient {
    /// 渡したBingoを1回だけ流す。保存と削除はしない。
    static func preview(_ cards: [BingoCard]) -> BingoClient {
        BingoClient(
            observeAll: { AsyncThrowingStream { $0.yield(cards) } },
            observe: { bookID in
                AsyncThrowingStream { $0.yield(cards.filter { $0.bookID == bookID }) }
            },
            save: { _ in },
            delete: { _ in }
        )
    }
}

nonisolated extension BingoCard {
    /// 1ライン達成していて、空きマスもあるBingoと、置いてあるWish。
    static func sample(size: BingoSize, bookID: UUID = UUID()) -> (card: BingoCard, wishes: [Wish]) {
        var card = BingoCard(id: UUID(), bookID: bookID, size: size, prefersFreeCenter: true, createdAt: .now)
        let titles = ["京都の紅葉を見に行く", "いちご狩りに行く", "手打ちパスタを作る", "陶芸でマグカップを作る", "朝ランを1ヶ月続ける"]
        var wishes: [Wish] = []
        for position in 0..<size.cellCount - 1 where position != card.freePosition {
            guard let wish = try? Wish(
                id: UUID(), bookID: bookID, title: titles[position % titles.count],
                completedDate: position <= size.rawValue ? LocalDate(year: 2026, month: 12, day: 6) : nil,
                sortIndex: position, createdAt: .now, updatedAt: .now
            ) else { continue }
            try? card.place(wish.id, at: position)
            wishes.append(wish)
        }
        return (card, wishes)
    }
}
#endif
