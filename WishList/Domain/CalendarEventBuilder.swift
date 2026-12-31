import Foundation

/// カレンダーに出す予定。Wishから計算し、保存はしない。
nonisolated struct CalendarEvent: Identifiable, Equatable, Sendable {
    /// 一覧に並べる順。名前は絞り込みの保存に使うため、変えない。
    enum Kind: String, CaseIterable, Sendable {
        case planned
        case due
        case completed
    }

    struct ID: Hashable, Sendable {
        let wishID: UUID
        let kind: Kind
    }

    let wish: Wish
    let kind: Kind

    var id: ID { ID(wishID: wish.id, kind: kind) }
}

/// Wishの日付を、カレンダーの予定に変える。
nonisolated enum CalendarEventBuilder {
    /// 日ごとの予定。種類の順、同じ種類の中は渡した順に並べる。
    ///
    /// 達成済みのWishは、一覧の行と同じく達成日だけを出す。
    static func eventsByDate(wishes: [Wish]) -> [LocalDate: [CalendarEvent]] {
        var events: [LocalDate: [CalendarEvent]] = [:]
        for kind in CalendarEvent.Kind.allCases {
            for wish in wishes {
                if let date = date(of: kind, in: wish) {
                    events[date, default: []].append(CalendarEvent(wish: wish, kind: kind))
                }
            }
        }
        return events
    }

    private static func date(of kind: CalendarEvent.Kind, in wish: Wish) -> LocalDate? {
        switch kind {
        case .planned: wish.isCompleted ? nil : wish.plannedDate
        case .due: wish.isCompleted ? nil : wish.dueDate
        case .completed: wish.completedDate
        }
    }
}

nonisolated extension YearMonth {
    /// 日曜日から始まるカレンダーのマス。1日より前のマスは`nil`。
    var calendarCells: [LocalDate?] {
        let days = (1...numberOfDays).map { LocalDate(year: year, month: month, day: $0) }
        return Array(repeating: nil, count: firstWeekday) + days
    }

    /// 1日の曜日。日曜日が0。
    private var firstWeekday: Int {
        // ツェラーの公式。1月と2月は、前の年の13月と14月として数える。
        let y = month < 3 ? year - 1 : year
        let m = month < 3 ? month + 12 : month
        let saturdayBased = (1 + 13 * (m + 1) / 5 + y + y / 4 - y / 100 + y / 400) % 7
        return (saturdayBased + 6) % 7
    }
}
