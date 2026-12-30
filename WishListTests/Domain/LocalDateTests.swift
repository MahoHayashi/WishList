import Foundation
import Testing
@testable import WishList

struct LocalDateTests {
    @Test(arguments: [
        (2028, 2, 29), // 4で割り切れる年
        (2000, 2, 29), // 400で割り切れる年
        (2027, 4, 30),
        (2027, 12, 31),
    ])
    func 存在する日付を作れる(year: Int, month: Int, day: Int) {
        #expect(LocalDate(year: year, month: month, day: day) != nil)
    }

    @Test(arguments: [
        (2027, 2, 29),
        (2100, 2, 29), // 100で割り切れるが400では割り切れない年
        (2027, 4, 31),
        (2027, 1, 0),
        (2027, 0, 1),
        (2027, 13, 1),
        (0, 1, 1),
        (10000, 1, 1),
    ])
    func 存在しない日付は作れない(year: Int, month: Int, day: Int) {
        #expect(LocalDate(year: year, month: month, day: day) == nil)
    }

    @Test func 文字列にして元に戻せる() throws {
        let date = try #require(LocalDate(year: 2027, month: 1, day: 9))
        #expect(date.string == "2027-01-09")
        #expect(LocalDate(string: date.string) == date)
        #expect(LocalDate(year: 987, month: 1, day: 9)?.string == "0987-01-09")
    }

    @Test(arguments: ["", "2027-1-9", "2027-01", "2027/01/09", "2027-02-30", "+027-01-09", "２０２７-01-09", "2027-01-09-"])
    func 形式が違う文字列は読めない(string: String) {
        #expect(LocalDate(string: string) == nil)
    }

    @Test func 年月日の順に比べる() throws {
        let strings = ["2028-01-01", "2027-12-31", "2027-02-01", "2027-01-31"]
        let dates = strings.compactMap(LocalDate.init(string:))
        #expect(dates.sorted().map(\.string) == strings.reversed())
    }

    @Test func 同じ時刻でもタイムゾーンごとの日付になる() throws {
        // 2026-12-31 15:30 UTC
        let date = Date(timeIntervalSince1970: 1_798_731_000)
        let tokyo = try #require(TimeZone(identifier: "Asia/Tokyo"))
        let newYork = try #require(TimeZone(identifier: "America/New_York"))
        #expect(LocalDate(date, in: tokyo)?.string == "2027-01-01")
        #expect(LocalDate(date, in: newYork)?.string == "2026-12-31")
    }
}

struct YearMonthTests {
    @Test func 文字列にして元に戻せる() throws {
        let month = try #require(YearMonth(year: 2026, month: 4))
        #expect(month.string == "2026-04")
        #expect(YearMonth(string: month.string) == month)
    }

    @Test(arguments: ["2026-00", "2026-13", "2026-4", "2026-04-01", "2026.04"])
    func 正しくない文字列は読めない(string: String) {
        #expect(YearMonth(string: string) == nil)
    }

    @Test func 年をまたいで比べる() throws {
        let december = try #require(YearMonth(year: 2026, month: 12))
        let january = try #require(YearMonth(year: 2027, month: 1))
        #expect(december < january)
    }
}
