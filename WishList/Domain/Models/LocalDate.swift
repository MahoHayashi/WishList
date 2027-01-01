import Foundation

/// 時刻を持たない日付。予定日、期限、達成日に使う。
///
/// タイムゾーンが変わっても日付がずれないよう、`Date`ではなく年月日で持つ。
nonisolated struct LocalDate: Hashable, Sendable {
    let yearMonth: YearMonth
    let day: Int

    var year: Int { yearMonth.year }
    var month: Int { yearMonth.month }

    /// 存在しない日付のときは`nil`を返す。
    init?(year: Int, month: Int, day: Int) {
        guard let yearMonth = YearMonth(year: year, month: month),
              (1...yearMonth.numberOfDays).contains(day) else { return nil }
        self.yearMonth = yearMonth
        self.day = day
    }

    /// `YYYY-MM-DD`形式の文字列から作る。
    init?(string: String) {
        guard let numbers = CalendarText.numbers(in: string, digits: [4, 2, 2]) else { return nil }
        self.init(year: numbers[0], month: numbers[1], day: numbers[2])
    }

    /// ある時刻の、指定したタイムゾーンでの日付。
    ///
    /// 端末の設定が和暦でも西暦の年になるよう、グレゴリオ暦に固定する。
    init(_ date: Date, in timeZone: TimeZone) {
        yearMonth = YearMonth(date, in: timeZone)
        day = min(Self.calendar(in: timeZone).component(.day, from: date), yearMonth.numberOfDays)
    }

    /// 指定したタイムゾーンでの、その日の正午。日付を選ぶ部品に渡すときに使う。
    ///
    /// 夏時間の切り替えで0時がない日もあるため、正午にする。
    func noon(in timeZone: TimeZone) -> Date? {
        Self.calendar(in: timeZone).date(from: DateComponents(year: year, month: month, day: day, hour: 12))
    }

    /// 前の日。
    var previousDay: LocalDate {
        if day > 1 { return LocalDate(yearMonth: yearMonth, day: day - 1) }
        let previousMonth = yearMonth.adding(months: -1)
        return LocalDate(yearMonth: previousMonth, day: previousMonth.numberOfDays)
    }

    private init(yearMonth: YearMonth, day: Int) {
        self.yearMonth = yearMonth
        self.day = day
    }

    private static func calendar(in timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    /// 保存に使う`YYYY-MM-DD`形式の文字列。
    var string: String {
        CalendarText.string(from: [(year, 4), (month, 2), (day, 2)])
    }
}

nonisolated extension LocalDate: Comparable {
    static func < (lhs: LocalDate, rhs: LocalDate) -> Bool {
        (lhs.yearMonth, lhs.day) < (rhs.yearMonth, rhs.day)
    }
}
