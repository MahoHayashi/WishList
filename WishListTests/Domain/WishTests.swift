import Foundation
import Testing
@testable import WishList

struct WishTests {
    private func makeWish(title: String = "紅葉を見に行く", completedDate: LocalDate? = nil) throws -> Wish {
        try Wish(
            id: UUID(),
            bookID: UUID(),
            title: title,
            completedDate: completedDate,
            sortIndex: 0,
            createdAt: Date(timeIntervalSince1970: 0),
            updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    @Test func 空白だけのタイトルでは作れない() {
        #expect(throws: DomainError.validation(.emptyWishTitle)) {
            try makeWish(title: "　 ")
        }
    }

    @Test func 達成日があるときだけ達成済みになる() throws {
        var wish = try makeWish()
        #expect(!wish.isCompleted)
        wish.completedDate = LocalDate(year: 2026, month: 12, day: 6)
        #expect(wish.isCompleted)
        wish.completedDate = nil
        #expect(!wish.isCompleted)
    }

    @Test func Wishが0件の進捗は0になる() {
        let progress = WishProgress(wishes: [])
        #expect(progress.totalCount == 0)
        #expect(progress.fraction == 0)
    }

    @Test func 達成を取り消すと進捗も戻る() throws {
        let date = try #require(LocalDate(year: 2026, month: 12, day: 6))
        var wishes = [try makeWish(completedDate: date), try makeWish(), try makeWish(), try makeWish()]
        #expect(WishProgress(wishes: wishes).completedCount == 1)
        #expect(WishProgress(wishes: wishes).fraction == 0.25)
        wishes[0].completedDate = nil
        #expect(WishProgress(wishes: wishes).fraction == 0)
    }

    @Test func すべて達成すると進捗は1になる() throws {
        let date = try #require(LocalDate(year: 2026, month: 12, day: 6))
        let wishes = [try makeWish(completedDate: date), try makeWish(completedDate: date)]
        #expect(WishProgress(wishes: wishes).fraction == 1)
    }
}

struct CategoryTests {
    @Test func 空白だけの名前では作れない() {
        #expect(throws: DomainError.validation(.emptyCategoryName)) {
            try WishList.Category(id: UUID(), bookID: UUID(), name: " ", sortIndex: 0)
        }
    }
}
