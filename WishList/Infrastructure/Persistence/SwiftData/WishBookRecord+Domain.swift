import Foundation

nonisolated extension WishBookRecord {
    convenience init(_ book: WishBook) {
        self.init(
            id: book.id,
            title: book.title,
            type: book.type.rawValue,
            themeColor: book.themeColor.rawValue,
            decoration: book.decoration.rawValue,
            startMonth: book.period?.start.string,
            endMonth: book.period?.end.string,
            createdAt: book.createdAt,
            updatedAt: book.updatedAt,
            deletedAt: book.deletedAt
        )
    }

    /// 作成後に変わらない`id`、`type`、`createdAt`以外を書き換える。
    func update(from book: WishBook) {
        title = book.title
        themeColor = book.themeColor.rawValue
        decoration = book.decoration.rawValue
        startMonth = book.period?.start.string
        endMonth = book.period?.end.string
        updatedAt = book.updatedAt
        deletedAt = book.deletedAt
    }

    /// 保存された値が読めないときは、別の値で補わずにエラーにする。
    func makeBook() throws(DomainError) -> WishBook {
        guard let type = BookType(rawValue: type),
              let themeColor = BookThemeColor(rawValue: themeColor),
              let decoration = BookDecoration(rawValue: decoration) else {
            throw .storage
        }
        return try WishBook(
            id: id,
            title: title,
            type: type,
            themeColor: themeColor,
            decoration: decoration,
            period: makePeriod(),
            createdAt: createdAt,
            updatedAt: updatedAt,
            deletedAt: deletedAt
        )
    }

    private func makePeriod() throws(DomainError) -> BookPeriod? {
        if startMonth == nil, endMonth == nil { return nil }
        guard let start = startMonth.flatMap(YearMonth.init(string:)),
              let end = endMonth.flatMap(YearMonth.init(string:)) else {
            throw .storage
        }
        return try BookPeriod(start: start, end: end)
    }
}
