import Foundation
import Testing
import UserNotifications
@testable import WishList

struct ReminderPlannerTests {
    private let timeZone = TimeZone(identifier: "Asia/Tokyo") ?? .current

    private func date(_ string: String) throws -> LocalDate { try #require(LocalDate(string: string)) }

    private func wish(_ title: String, planned: String? = nil, due: String? = nil, completed: String? = nil) throws -> Wish {
        try Wish(
            id: UUID(), bookID: UUID(), title: title,
            plannedDate: planned.map(date), dueDate: due.map(date), completedDate: completed.map(date),
            sortIndex: 0, createdAt: .now, updatedAt: .now
        )
    }

    /// 日本時間の日時。
    private func time(_ string: String) throws -> Date {
        try #require(try? Date("\(string):00+09:00", strategy: .iso8601))
    }

    private func reminders(
        _ wishes: [Wish], settings: ReminderSettings = ReminderSettings(), now: String = "2027-01-01T10:00"
    ) throws -> [Reminder] {
        ReminderPlanner.reminders(for: wishes, settings: settings, now: try time(now), timeZone: timeZone)
    }

    @Test func 近い日から並べ達成済みは含まない() throws {
        let result = try reminders([
            wish("海", due: "2027-03-01"),
            wish("宿", planned: "2027-01-05"),
            wish("紅葉", due: "2027-01-10", completed: "2027-01-01"),
            wish("日付なし"),
        ])
        #expect(result == [
            Reminder(date: try date("2027-01-05"), hour: 20, minute: 0, title: "明日は予定日です", body: "「宿」"),
            Reminder(date: try date("2027-03-01"), hour: 20, minute: 0, title: "明日は期限です", body: "「海」"),
        ])
    }

    @Test(arguments: [
        ("2027-01-01T19:59", ["2027-01-02", "2027-01-03"]),
        ("2027-01-01T20:00", ["2027-01-03"]),
        ("2027-01-02T10:00", ["2027-01-03"]),
        ("2027-01-03T10:00", []),
    ])
    func 前日の時刻を過ぎたものは含まない(now: String, expected: [String]) throws {
        let wishes = try [wish("海", due: "2027-01-02"), wish("宿", due: "2027-01-03")]
        #expect(try reminders(wishes, now: now).map(\.date.string) == expected)
    }

    @Test func 同じ日のWishを1つにまとめる() throws {
        let titles = try reminders([
            wish("A", due: "2027-02-01"), wish("B", due: "2027-02-01"),
            wish("C", planned: "2027-02-02"), wish("D", planned: "2027-02-02"),
            wish("E", planned: "2027-02-03"), wish("F", due: "2027-02-03"),
            wish("G", planned: "2027-02-04", due: "2027-02-04"),
        ])
        #expect(titles.map(\.title) == [
            "明日が期限のWishが2個あります", "明日が予定日のWishが2個あります", "明日のWishが2個あります", "明日は期限です",
        ])
        #expect(titles.map(\.body) == ["「A」「B」", "「C」「D」", "「E」「F」", "「G」"])
    }

    @Test func オフにした種類は知らせない() throws {
        let wishes = try [wish("宿", planned: "2027-01-05"), wish("海", due: "2027-01-05")]
        #expect(try reminders(wishes, settings: ReminderSettings(notifiesDueDate: false)).map(\.body) == ["「宿」"])
        #expect(try reminders(wishes, settings: ReminderSettings(notifiesPlannedDate: false)).map(\.body) == ["「海」"])
        let off = ReminderSettings(notifiesDueDate: false, notifiesPlannedDate: false)
        #expect(try reminders(wishes, settings: off).isEmpty)
    }

    @Test func iPhoneの上限までの近い日だけを予約する() throws {
        let first = try date("2027-02-01")
        let dates = sequence(first: first) { date in
            LocalDate(year: date.year, month: date.month, day: date.day + 1)
                ?? LocalDate(year: date.year, month: date.month + 1, day: 1)
        }.prefix(80)
        let wishes = try dates.reversed().map { try wish($0.string, due: $0.string) }
        #expect(try reminders(wishes).map(\.date) == Array(dates.prefix(64)))
    }

    @Test(arguments: [("2027-01-02", "2027-01-01"), ("2027-01-01", "2026-12-31"), ("2028-03-01", "2028-02-29")])
    func 前の日を求める(date: String, expected: String) throws {
        #expect(try self.date(date).previousDay.string == expected)
    }

    @Test func 前日の時刻に予約し識別子から日付に戻せる() throws {
        let reminder = Reminder(date: try date("2027-01-01"), hour: 7, minute: 30, title: "題", body: "本文")
        let request = LocalNotificationCenter.request(for: reminder)
        #expect(request.content.title == "題")
        #expect(request.content.body == "本文")
        #expect(LocalNotificationCenter.date(fromIdentifier: request.identifier) == reminder.date)
        #expect(LocalNotificationCenter.date(fromIdentifier: "other-2027-01-01") == nil)
        let trigger = try #require(request.trigger as? UNCalendarNotificationTrigger)
        #expect(!trigger.repeats)
        let components = trigger.dateComponents
        #expect([components.year, components.month, components.day, components.hour, components.minute] == [2026, 12, 31, 7, 30])
        #expect(components.calendar?.identifier == .gregorian)
    }
}
