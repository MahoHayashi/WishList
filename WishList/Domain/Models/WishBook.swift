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
    /// アーカイブした時刻。`nil`はしていない。共有の本でも、ほかのメンバーには影響しない。
    var archivedAt: Date?

    init(
        id: UUID,
        title: String,
        type: BookType,
        themeColor: BookThemeColor,
        decoration: BookDecoration,
        period: BookPeriod?,
        createdAt: Date,
        updatedAt: Date,
        deletedAt: Date? = nil,
        archivedAt: Date? = nil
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
        self.archivedAt = archivedAt
    }

    /// 本棚に並べるか。ゴミ箱の本と、アーカイブした本は並べない。
    var isOnShelf: Bool { deletedAt == nil && archivedAt == nil }

    // MARK: - ゴミ箱

    /// ゴミ箱に入れてから、元に戻せる日数。
    static let trashRetentionDays = 30
    private static let secondsPerDay: TimeInterval = 24 * 60 * 60

    /// ゴミ箱に入れてから30日たち、元に戻せなくなったか。
    func isTrashExpired(at now: Date) -> Bool {
        guard let deletedAt else { return false }
        return now.timeIntervalSince(deletedAt) >= Double(Self.trashRetentionDays) * Self.secondsPerDay
    }

    /// 完全に削除されるまでの日数。残りが1日に満たないときも1とする。ゴミ箱にない本は`nil`。
    func remainingTrashDays(at now: Date) -> Int? {
        guard let deletedAt else { return nil }
        let elapsedDays = now.timeIntervalSince(deletedAt) / Self.secondsPerDay
        // 端末の時計を戻しても、30日より長くは見せない。
        return min(max(Int((Double(Self.trashRetentionDays) - elapsedDays).rounded(.up)), 0), Self.trashRetentionDays)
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
