import Foundation
import Testing
@testable import WishList

struct WishSearchTests {
    private func makeBook(_ title: String) throws -> WishBook {
        try WishBook(
            id: UUID(), title: title, type: .personal, themeColor: .sage, decoration: .plain, period: nil,
            createdAt: .now, updatedAt: .now
        )
    }

    private func makeWish(_ title: String, in book: WishBook, category: WishList.Category? = nil) throws -> Wish {
        try Wish(
            id: UUID(), bookID: book.id, title: title, categoryID: category?.id, sortIndex: 0, createdAt: .now, updatedAt: .now
        )
    }

    @Test(arguments: [
        ("ｒａｍｅｎ", ["Ramenを食べる"]), // 全角と小文字
        ("らーめん", ["ラーメン屋を巡る"]), // ひらがな
        ("food", ["Ramenを食べる", "ラーメン屋を巡る"]), // カテゴリの名前
        ("food　巡る", ["ラーメン屋を巡る"]), // 全角の空白で区切って、両方を含むもの
        ("か", []), // 濁点は区別する（が、にはならない）
        ("  ", []),
    ])
    func 名前とカテゴリで探す(query: String, expected: [String]) throws {
        let book = try makeBook("本")
        let food = try WishList.Category(id: UUID(), bookID: book.id, name: "Food", sortIndex: 0)
        let wishes = [
            try makeWish("Ramenを食べる", in: book, category: food),
            try makeWish("ラーメン屋を巡る", in: book, category: food),
            try makeWish("絵を描ガ", in: book),
        ]
        let found = WishSearch.sections(matching: query, books: [book], wishes: wishes, categories: [food])
        #expect(found.flatMap(\.wishes).map(\.title) == expected)
    }

    @Test func 渡した本の順にまとめ結果のない本は含めない() throws {
        let books = [try makeBook("1冊目"), try makeBook("2冊目"), try makeBook("3冊目")]
        let hidden = try makeBook("本棚にない本")
        let wishes = [
            try makeWish("海に行く", in: books[2]), try makeWish("海を描く", in: books[0]),
            try makeWish("山に行く", in: books[1]), try makeWish("海で泳ぐ", in: hidden),
        ]
        let sections = WishSearch.sections(matching: "海", books: books, wishes: wishes, categories: [])
        #expect(sections.map(\.book) == [books[0], books[2]])
    }
}
