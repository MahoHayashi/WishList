#if DEBUG
import Foundation

// プレビュー用のデータ。アプリの画面には出さない。

nonisolated extension WishClient {
    /// 渡したWishを1回だけ流す。保存と削除はしない。
    static func preview(_ wishes: [Wish]) -> WishClient {
        WishClient(
            observeAll: { AsyncThrowingStream { $0.yield(wishes) } },
            observe: { bookID in
                AsyncThrowingStream { $0.yield(wishes.filter { $0.bookID == bookID }) }
            },
            save: { _ in },
            delete: { _ in }
        )
    }
}

nonisolated extension Wish {
    /// 本ごとに達成数が違うWish。
    static func samples(for books: [WishBook]) -> [Wish] {
        let counts: [(completed: Int, total: Int)] = [(25, 100), (30, 30), (18, 50)]
        return zip(books, counts).flatMap { book, count in
            (0..<count.total).compactMap { index in
                try? Wish(
                    id: UUID(),
                    bookID: book.id,
                    title: "やりたいこと\(index + 1)",
                    completedDate: index < count.completed ? LocalDate(year: 2026, month: 12, day: 6) : nil,
                    sortIndex: index,
                    createdAt: .now,
                    updatedAt: .now
                )
            }
        }
    }
}
#endif
