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
#endif
