import Foundation
import Testing
@testable import WishList

struct SortPreferenceTests {
    private let bookID = UUID()

    private func makeBook(_ title: String, createdAt: TimeInterval) throws -> WishBook {
        try WishBook(
            id: UUID(), title: title, type: .personal, themeColor: .sage, decoration: .plain, period: nil,
            createdAt: Date(timeIntervalSince1970: createdAt), updatedAt: Date(timeIntervalSince1970: createdAt)
        )
    }

    private func makeWish(
        _ title: String, createdAt: TimeInterval, sortIndex: Int, category: UUID? = nil, completed: Bool = false
    ) throws -> Wish {
        try Wish(
            id: UUID(), bookID: bookID, title: title, categoryID: category,
            completedDate: completed ? LocalDate(year: 2026, month: 12, day: 6) : nil, sortIndex: sortIndex,
            createdAt: Date(timeIntervalSince1970: createdAt), updatedAt: Date(timeIntervalSince1970: createdAt)
        )
    }

    @Test func 本を4つの順に並べる() throws {
        let first = try makeBook("本10", createdAt: 1)
        let second = try makeBook("本\n2", createdAt: 2)
        let third = try makeBook("本3", createdAt: 3)
        let books = [third, first, second]
        let preference = SortPreference(
            openedAt: [first.id: Date(timeIntervalSince1970: 10)], manualBookIDs: [second.id, first.id]
        )
        #expect(preference.sorted(books, by: .created) == [first, second, third])
        // 開いていない本は、作った時刻の新しい順。
        #expect(preference.sorted(books, by: .lastOpened) == [first, third, second])
        // 数字は大きさで比べ、表紙の改行は無視する。
        #expect(preference.sorted(books, by: .title) == [second, third, first])
        // 順番を決めた後に作った本は最後。
        #expect(preference.sorted(books, by: .manual) == [second, first, third])
    }

    @Test func Wishを4つの順に並べる() throws {
        let food = try WishList.Category(id: UUID(), bookID: bookID, name: "Food", sortIndex: 1)
        let travel = try WishList.Category(id: UUID(), bookID: bookID, name: "Travel", sortIndex: 0)
        let a = try makeWish("a", createdAt: 1, sortIndex: 3, category: food.id, completed: true)
        let b = try makeWish("b", createdAt: 2, sortIndex: 1)
        let c = try makeWish("c", createdAt: 3, sortIndex: 2, category: travel.id)
        func titles(_ order: WishSortOrder) -> [String] {
            order.sorted([c, b, a], categories: [food, travel]).map(\.title)
        }
        #expect(titles(.created) == ["a", "b", "c"])
        #expect(titles(.incompleteFirst) == ["b", "c", "a"])
        #expect(titles(.category) == ["c", "a", "b"])
        #expect(titles(.manual) == ["b", "c", "a"])
    }

    @Test func 設定は保存でき消した本の分だけなくせる() {
        let suiteName = "SortPreferenceTests.\(UUID().uuidString)"
        defer { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }
        let client = SortPreferenceClient.local(suiteName: suiteName)
        #expect(client.load() == SortPreference())

        let other = UUID()
        var preference = SortPreference(
            bookOrder: .manual, openedAt: [bookID: Date(timeIntervalSince1970: 5), other: Date(timeIntervalSince1970: 6)],
            manualBookIDs: [other, bookID], wishOrders: [bookID: .category]
        )
        client.save(preference)
        #expect(SortPreferenceClient.local(suiteName: suiteName).load() == preference)

        preference.remove(bookID: bookID)
        #expect(preference == SortPreference(
            bookOrder: .manual, openedAt: [other: Date(timeIntervalSince1970: 6)], manualBookIDs: [other]
        ))
    }
}
