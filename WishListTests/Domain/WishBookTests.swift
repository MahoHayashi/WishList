import Foundation
import Testing
@testable import WishList

struct WishBookTests {
    private func makeBook(title: String) throws -> WishBook {
        try WishBook(
            id: UUID(),
            title: title,
            type: .personal,
            themeColor: .dustyPink,
            decoration: .plain,
            period: nil,
            createdAt: Date(timeIntervalSince1970: 0),
            updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    @Test func タイトルの前後の空白を除く() throws {
        #expect(try makeBook(title: " 2027年に 叶えたいこと\n").title == "2027年に 叶えたいこと")
    }

    @Test(arguments: ["", "  ", "　", "\n"])
    func 空白だけのタイトルでは作れない(title: String) {
        #expect(throws: DomainError.validation(.emptyBookTitle)) {
            try makeBook(title: title)
        }
    }

    @Test func 空白だけのタイトルに変えようとしても元のまま() throws {
        var book = try makeBook(title: "旅の本")
        #expect(throws: DomainError.validation(.emptyBookTitle)) {
            try book.rename(to: " ")
        }
        #expect(book.title == "旅の本")
    }

    @Test func 開始と終了が同じ月の期間を作れる() throws {
        let month = try #require(YearMonth(year: 2027, month: 1))
        let period = try BookPeriod(start: month, end: month)
        #expect(period.start == period.end)
    }

    @Test func 終了が開始より前の期間は作れない() throws {
        let start = try #require(YearMonth(year: 2027, month: 1))
        let end = try #require(YearMonth(year: 2026, month: 12))
        #expect(throws: DomainError.validation(.periodEndsBeforeStart)) {
            try BookPeriod(start: start, end: end)
        }
    }

    @Test(arguments: [(0.0, 30, false), (0.5, 30, false), (1.0, 29, false), (29.9, 1, false), (30.0, 0, true), (40.0, 0, true), (-2.0, 30, false)])
    func ゴミ箱の残り日数と期限(elapsedDays: Double, remaining: Int, isExpired: Bool) throws {
        let deletedAt = Date(timeIntervalSince1970: 0)
        var book = try WishBook(
            id: UUID(), title: "本", type: .personal, themeColor: .sage, decoration: .plain, period: nil,
            createdAt: deletedAt, updatedAt: deletedAt, deletedAt: deletedAt
        )
        let now = deletedAt.addingTimeInterval(elapsedDays * 86_400)
        #expect(book.remainingTrashDays(at: now) == remaining)
        #expect(book.isTrashExpired(at: now) == isExpired)

        book.deletedAt = nil
        #expect(book.remainingTrashDays(at: now) == nil)
        #expect(!book.isTrashExpired(at: now))
    }
}
