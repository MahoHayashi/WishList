import Foundation

/// Wishのカテゴリ。本ごとに持つ。
nonisolated struct Category: Identifiable, Equatable, Sendable {
    let id: UUID
    let bookID: UUID
    private(set) var name: String
    var emoji: String?
    /// 最初から用意されているカテゴリの種類。`nil`は自分で追加したカテゴリ。
    let preset: CategoryPreset?
    var sortIndex: Int

    init(
        id: UUID,
        bookID: UUID,
        name: String,
        emoji: String? = nil,
        preset: CategoryPreset? = nil,
        sortIndex: Int
    ) throws(DomainError) {
        self.id = id
        self.bookID = bookID
        self.name = try name.trimmedOrThrow(.emptyCategoryName)
        self.emoji = emoji
        self.preset = preset
        self.sortIndex = sortIndex
    }

    mutating func rename(to newName: String) throws(DomainError) {
        name = try newName.trimmedOrThrow(.emptyCategoryName)
    }
}

/// 最初から用意するカテゴリ。並びはデザインのチップの順。
///
/// rawValueは保存に使う。変えると、保存済みのカテゴリが読めなくなる。
nonisolated enum CategoryPreset: String, CaseIterable, Sendable {
    case travel
    case food
    case hobby
    case health
    case study
    case relationship
    case shopping
    case other

    var name: String {
        switch self {
        case .travel: "Travel"
        case .food: "Food"
        case .hobby: "Hobby"
        case .health: "Health"
        case .study: "Study"
        case .relationship: "Relationship"
        case .shopping: "Shopping"
        case .other: "Other"
        }
    }
}
