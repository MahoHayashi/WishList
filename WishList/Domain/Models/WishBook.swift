import Foundation

/// 一冊の本。
nonisolated struct WishBook: Identifiable, Equatable, Sendable {
    let id: UUID
    private(set) var title: String
    let type: BookType
    var themeColor: BookThemeColor
    var decoration: BookDecoration
    /// 目標期間。`nil`は「期限なし」。
    var period: BookPeriod?
    let createdAt: Date
    var updatedAt: Date
    /// ゴミ箱に入れた時刻。`nil`は削除されていない。
    var deletedAt: Date?

    init(
        id: UUID,
        title: String,
        type: BookType,
        themeColor: BookThemeColor,
        decoration: BookDecoration,
        period: BookPeriod?,
        createdAt: Date,
        updatedAt: Date,
        deletedAt: Date? = nil
    ) throws(DomainError) {
        self.id = id
        self.title = try title.trimmedOrThrow(.emptyBookTitle)
        self.type = type
        self.themeColor = themeColor
        self.decoration = decoration
        self.period = period
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }

    mutating func rename(to newTitle: String) throws(DomainError) {
        title = try newTitle.trimmedOrThrow(.emptyBookTitle)
    }
}

// 以下のrawValueは保存に使う。変えると、保存済みの本が読めなくなる。

nonisolated enum BookType: String, Sendable {
    case personal
    case shared
}

nonisolated enum BookThemeColor: String, CaseIterable, Sendable {
    case dustyPink
    case sage
    case blue
    case camel
    case lavender
    case beige
}

nonisolated enum BookDecoration: String, CaseIterable, Sendable {
    case plain
    case flower
    case bouquet
    case photo
    case photoAndFlower
    case garland
}

/// 本の目標期間。開始と終了の月を含む。
nonisolated struct BookPeriod: Hashable, Sendable {
    let start: YearMonth
    let end: YearMonth

    init(start: YearMonth, end: YearMonth) throws(DomainError) {
        guard start <= end else { throw .validation(.periodEndsBeforeStart) }
        self.start = start
        self.end = end
    }
}
