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
            reorder: { _, _ in },
            delete: { _ in }
        )
    }
}

nonisolated extension CategoryClient {
    /// 渡したカテゴリを1回だけ流す。保存と削除はしない。
    static func preview(_ categories: [Category]) -> CategoryClient {
        CategoryClient(
            observeAll: { AsyncThrowingStream { $0.yield(categories) } },
            observe: { bookID in
                AsyncThrowingStream { $0.yield(categories.filter { $0.bookID == bookID }) }
            },
            save: { _ in },
            delete: { _ in }
        )
    }
}

nonisolated extension Wish {
    /// いろいろな状態のWish。すべてのカテゴリの色を確かめられる。
    static func detailSamples(for book: WishBook, categories: [Category]) -> [Wish] {
        let samples: [(title: String, preset: CategoryPreset?, planned: String?, due: String?, completed: String?)] = [
            ("京都の紅葉を見に行く", .travel, nil, nil, "2026-12-06"),
            ("いちご狩りに行く", .food, nil, nil, "2026-04-29"),
            ("手打ちパスタを作る", .food, "2027-01-19", nil, nil),
            ("陶芸教室でマグカップを作る", .hobby, nil, "2027-03-31", nil),
            ("早朝ランニングを1ヶ月続ける", .health, nil, nil, nil),
            ("英語の本を1冊読みきる", .study, nil, nil, nil),
            ("家族に手紙を書く", .relationship, "2027-05-01", "2027-05-09", nil),
            ("長く使えるかばんを、お店でじっくり選んで買う", .shopping, nil, nil, nil),
            ("部屋の模様替えをする", .other, nil, nil, nil),
            ("星がよく見える場所に行く", nil, nil, nil, nil),
        ]
        return (0..<25).compactMap { index in
            let sample = samples[index % samples.count]
            return try? Wish(
                id: UUID(),
                bookID: book.id,
                title: sample.title,
                categoryID: categories.first { $0.preset != nil && $0.preset == sample.preset }?.id,
                plannedDate: sample.planned.flatMap(LocalDate.init(string:)),
                dueDate: sample.due.flatMap(LocalDate.init(string:)),
                completedDate: sample.completed.flatMap(LocalDate.init(string:)),
                sortIndex: index,
                createdAt: .now,
                updatedAt: .now
            )
        }
    }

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
