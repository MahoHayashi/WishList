#if DEBUG
import Foundation

// プレビュー用のデータ。アプリの画面には出さない。

nonisolated extension BookClient {
    /// 渡した本を1回だけ流す。保存と削除はしない。
    static func preview(_ books: [WishBook]) -> BookClient {
        BookClient(
            observe: { AsyncThrowingStream { $0.yield(books) } },
            save: { _ in },
            delete: { _ in },
            deleteExpired: { _ in }
        )
    }
}

nonisolated extension WishBook {
    static var samples: [WishBook] {
        [
            sample("2027年に\n叶えたいこと", .dustyPink, .photoAndFlower, from: "2026-04", to: "2027-03"),
            sample("夏休みにしたい\n30のこと", .sage, .bouquet, from: "2026-07", to: "2026-08"),
            sample("いつか行きたい場所", .blue, .photo),
        ].compactMap(\.self)
    }

    private static func sample(
        _ title: String,
        _ themeColor: BookThemeColor,
        _ decoration: BookDecoration,
        from start: String = "",
        to end: String = ""
    ) -> WishBook? {
        var period: BookPeriod?
        if let start = YearMonth(string: start), let end = YearMonth(string: end) {
            period = try? BookPeriod(start: start, end: end)
        }
        return try? WishBook(
            id: UUID(),
            title: title,
            type: .personal,
            themeColor: themeColor,
            decoration: decoration,
            period: period,
            createdAt: .now,
            updatedAt: .now
        )
    }
}
#endif
