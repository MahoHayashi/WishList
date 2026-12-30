import Testing
@testable import WishList

struct PeriodDisplayTests {
    @Test func 期間を年月で表示する() throws {
        let period: BookPeriod? = try BookPeriod(
            start: try #require(YearMonth(year: 2026, month: 4)),
            end: try #require(YearMonth(year: 2027, month: 3))
        )
        #expect(period.displayText == "2026.04 – 2027.03")
    }

    @Test func 期間がないときは期限なしと表示する() {
        let period: BookPeriod? = nil
        #expect(period.displayText == "期限なし")
    }
}
