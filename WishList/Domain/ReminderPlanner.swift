import Foundation

/// 1回分の通知。同じ日のWishは1つにまとめる。
nonisolated struct Reminder: Equatable, Sendable {
    /// Wishの期限か予定日。通知はこの前の日に出す。
    let date: LocalDate
    let hour: Int
    let minute: Int
    let title: String
    let body: String
}

/// Wishから、予約する通知を計算する。
nonisolated enum ReminderPlanner {
    /// iPhoneが一度に予約できる通知は64個まで。
    static let maximumCount = 64

    /// 近い日から順に並べる。もう時刻を過ぎたものと、達成済みのWishは含まない。
    static func reminders(
        for wishes: [Wish], settings: ReminderSettings, now: Date, timeZone: TimeZone
    ) -> [Reminder] {
        let today = LocalDate(now, in: timeZone)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let time = calendar.dateComponents([.hour, .minute], from: now)
        let isPastTimeToday = (time.hour ?? 0, time.minute ?? 0) >= (settings.hour, settings.minute)

        return CalendarEventBuilder.eventsByDate(wishes: wishes)
            .filter { date, _ in
                let day = date.previousDay
                return day > today || (day == today && !isPastTimeToday)
            }
            .sorted { $0.key < $1.key }
            .compactMap { reminder(on: $0.key, events: $0.value, settings: settings) }
            .prefix(maximumCount)
            .map(\.self)
    }

    private static func reminder(on date: LocalDate, events: [CalendarEvent], settings: ReminderSettings) -> Reminder? {
        let events = events.filter { settings.kinds.contains($0.kind) }
        var titles: [String] = []
        var countedIDs: Set<UUID> = []
        // 期限と予定日が同じ日のWishは、1つと数える。
        for event in events where countedIDs.insert(event.wish.id).inserted { titles.append(event.wish.title) }
        guard !titles.isEmpty else { return nil }

        let title: String
        switch (titles.count, events.allSatisfy { $0.kind == .due }, events.allSatisfy { $0.kind == .planned }) {
        case (1, _, true): title = "明日は予定日です"
        case (1, _, _): title = "明日は期限です"
        case (let count, true, _): title = "明日が期限のWishが\(count)個あります"
        case (let count, _, true): title = "明日が予定日のWishが\(count)個あります"
        case (let count, _, _): title = "明日のWishが\(count)個あります"
        }
        return Reminder(
            date: date, hour: settings.hour, minute: settings.minute,
            title: title, body: titles.map { "「\($0)」" }.joined()
        )
    }
}
