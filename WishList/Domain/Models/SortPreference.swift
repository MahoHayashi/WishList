import Foundation

/// 本棚の並び順。
///
/// rawValueは保存に使う。変えると、選んだ並び順が元に戻る。
nonisolated enum BookSortOrder: String, CaseIterable, Codable, Sendable {
    case created
    case lastOpened
    case title
    case manual
}

/// 本の中のWishの並び順。
///
/// rawValueは保存に使う。変えると、選んだ並び順が元に戻る。
nonisolated enum WishSortOrder: String, CaseIterable, Codable, Sendable {
    case created
    case incompleteFirst
    case category
    case manual

    func sorted(_ wishes: [Wish], categories: [Category]) -> [Wish] {
        let positions = Dictionary(categories.map { ($0.id, $0.sortIndex) }, uniquingKeysWith: { first, _ in first })
        return wishes.sorted { first, second in
            func key(_ wish: Wish) -> Int {
                switch self {
                case .created: 0
                case .incompleteFirst: wish.isCompleted ? 1 : 0
                // カテゴリのないWishは最後に並べる。
                case .category: wish.categoryID.flatMap { positions[$0] } ?? .max
                case .manual: wish.sortIndex
                }
            }
            return (key(first), first.createdAt, first.sortIndex) < (key(second), second.createdAt, second.sortIndex)
        }
    }
}

/// 並び替えの設定。自分だけのもので、本のデータには含めない。
nonisolated struct SortPreference: Equatable, Codable, Sendable {
    var bookOrder = BookSortOrder.created
    /// 本を最後に開いた時刻。
    var openedAt: [UUID: Date] = [:]
    /// 手動で決めた本の順。
    var manualBookIDs: [UUID] = []
    /// 本ごとの、Wishの並び順。ない本は作成順。
    var wishOrders: [UUID: WishSortOrder] = [:]

    func sorted(_ books: [WishBook], by order: BookSortOrder) -> [WishBook] {
        let byCreation = books.sorted { $0.createdAt < $1.createdAt }
        switch order {
        case .created:
            return byCreation
        case .lastOpened:
            // まだ開いていない本は、作った時刻で比べる。
            return byCreation.sorted { (openedAt[$0.id] ?? $0.createdAt) > (openedAt[$1.id] ?? $1.createdAt) }
        case .title:
            return byCreation.sorted {
                $0.title.replacing("\n", with: "").localizedStandardCompare($1.title.replacing("\n", with: "")) == .orderedAscending
            }
        case .manual:
            // 順番を決めた後に作った本は、最後に並べる。
            let positions = Dictionary(
                manualBookIDs.enumerated().map { ($0.element, $0.offset) }, uniquingKeysWith: { first, _ in first }
            )
            return byCreation.sorted { (positions[$0.id] ?? .max, $0.createdAt) < (positions[$1.id] ?? .max, $1.createdAt) }
        }
    }

    /// 削除した本の設定を消す。
    mutating func remove(bookID: UUID) {
        openedAt[bookID] = nil
        manualBookIDs.removeAll { $0 == bookID }
        wishOrders[bookID] = nil
    }
}
