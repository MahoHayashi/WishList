import Foundation

/// やりたいこと。達成状態の正本はこの型だけが持つ。
nonisolated struct Wish: Identifiable, Equatable, Sendable {
    let id: UUID
    let bookID: UUID
    private(set) var title: String
    /// `nil`はカテゴリ未選択。
    var categoryID: UUID?
    var plannedDate: LocalDate?
    var dueDate: LocalDate?
    /// 達成日。`nil`は未達成。
    var completedDate: LocalDate?
    var sortIndex: Int
    let createdAt: Date
    var updatedAt: Date

    /// 「達成済みなのに達成日がない」状態を作らないよう、達成日から求める。
    var isCompleted: Bool { completedDate != nil }

    init(
        id: UUID,
        bookID: UUID,
        title: String,
        categoryID: UUID? = nil,
        plannedDate: LocalDate? = nil,
        dueDate: LocalDate? = nil,
        completedDate: LocalDate? = nil,
        sortIndex: Int,
        createdAt: Date,
        updatedAt: Date
    ) throws(DomainError) {
        self.id = id
        self.bookID = bookID
        self.title = try title.trimmedOrThrow(.emptyWishTitle)
        self.categoryID = categoryID
        self.plannedDate = plannedDate
        self.dueDate = dueDate
        self.completedDate = completedDate
        self.sortIndex = sortIndex
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    /// 未達成なら`now`の日付で達成にし、達成済みなら未達成に戻す。
    mutating func toggleCompletion(now: Date, timeZone: TimeZone) {
        completedDate = isCompleted ? nil : LocalDate(now, in: timeZone)
        updatedAt = now
    }

    mutating func rename(to newTitle: String) throws(DomainError) {
        title = try newTitle.trimmedOrThrow(.emptyWishTitle)
    }
}
