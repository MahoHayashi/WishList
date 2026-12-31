import Foundation
import Testing
@testable import WishList

struct CalendarEventBuilderTests {
    private func makeWish(_ title: String, planned: String? = nil, due: String? = nil, completed: String? = nil) throws -> Wish {
        try Wish(
            id: UUID(), bookID: UUID(), title: title,
            plannedDate: planned.flatMap(LocalDate.init(string:)),
            dueDate: due.flatMap(LocalDate.init(string:)),
            completedDate: completed.flatMap(LocalDate.init(string:)),
            sortIndex: 0, createdAt: .now, updatedAt: .now
        )
    }

    @Test func 日ごとにまとめて種類の順に並べる() throws {
        let due = try makeWish("期限", due: "2026-12-19")
        let both = try makeWish("両方", planned: "2026-12-19", due: "2026-12-22")
        let none = try makeWish("日付なし")
        let events = CalendarEventBuilder.eventsByDate(wishes: [due, both, none])

        let first = try #require(LocalDate(string: "2026-12-19"))
        let second = try #require(LocalDate(string: "2026-12-22"))
        #expect(events[first] == [CalendarEvent(wish: both, kind: .planned), CalendarEvent(wish: due, kind: .due)])
        #expect(events[second] == [CalendarEvent(wish: both, kind: .due)])
        #expect(events.count == 2)
    }

    @Test func 達成済みは達成日だけを出す() throws {
        let wish = try makeWish("達成", planned: "2026-12-01", due: "2026-12-31", completed: "2026-12-06")
        let date = try #require(LocalDate(string: "2026-12-06"))
        #expect(CalendarEventBuilder.eventsByDate(wishes: [wish]) == [date: [CalendarEvent(wish: wish, kind: .completed)]])
    }

    /// 2027年から2030年までの全部の月を、標準のカレンダーと比べる。うるう年（2028年）を含む。
    @Test func マスは日曜日から始まる() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        for offset in 0..<48 {
            let month = try #require(YearMonth(year: 2027, month: 1)).adding(months: offset)
            let first = try #require(calendar.date(from: DateComponents(year: month.year, month: month.month, day: 1)))
            let cells = month.calendarCells
            #expect(cells.prefix { $0 == nil }.count == calendar.component(.weekday, from: first) - 1, "\(month.string)")
            #expect(cells.compactMap(\.self).map(\.day) == Array(1...month.numberOfDays))
        }
        // 100で割り切れても、うるう年でない年。
        #expect(try #require(YearMonth(year: 2100, month: 3)).calendarCells.prefix { $0 == nil }.count == 1)
    }
}
