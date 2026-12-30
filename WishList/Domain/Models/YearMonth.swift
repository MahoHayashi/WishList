import Foundation

/// 日を持たない年月。本の期間に使う。
nonisolated struct YearMonth: Hashable, Sendable {
    let year: Int
    let month: Int

    /// 存在しない年月のときは`nil`を返す。
    init?(year: Int, month: Int) {
        guard (1...9999).contains(year), (1...12).contains(month) else { return nil }
        self.year = year
        self.month = month
    }

    /// `YYYY-MM`形式の文字列から作る。
    init?(string: String) {
        guard let numbers = CalendarText.numbers(in: string, digits: [4, 2]) else { return nil }
        self.init(year: numbers[0], month: numbers[1])
    }

    /// 保存に使う`YYYY-MM`形式の文字列。
    var string: String {
        CalendarText.string(from: [(year, 4), (month, 2)])
    }

    /// その月の日数（28〜31）。
    var numberOfDays: Int {
        switch month {
        case 2: isLeapYear ? 29 : 28
        case 4, 6, 9, 11: 30
        default: 31
        }
    }

    private var isLeapYear: Bool {
        (year.isMultiple(of: 4) && !year.isMultiple(of: 100)) || year.isMultiple(of: 400)
    }
}

nonisolated extension YearMonth: Comparable {
    static func < (lhs: YearMonth, rhs: YearMonth) -> Bool {
        (lhs.year, lhs.month) < (rhs.year, rhs.month)
    }
}

/// 年月と日付を、桁数の決まった文字列と相互に変換する。
nonisolated enum CalendarText {
    static func string(from parts: [(value: Int, digits: Int)]) -> String {
        parts.map { part in
            let text = String(part.value)
            return String(repeating: "0", count: max(0, part.digits - text.count)) + text
        }
        .joined(separator: "-")
    }

    /// 桁数が違うものや、半角数字以外を含むものは`nil`にする。
    static func numbers(in string: String, digits: [Int]) -> [Int]? {
        let parts = string.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == digits.count else { return nil }
        var numbers: [Int] = []
        for (part, count) in zip(parts, digits) {
            guard part.count == count,
                  part.allSatisfy({ $0.isASCII && $0.isNumber }),
                  let number = Int(part) else { return nil }
            numbers.append(number)
        }
        return numbers
    }
}
