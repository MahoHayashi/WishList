import Foundation

nonisolated extension BingoCardRecord {
    convenience init(_ card: BingoCard) {
        self.init(
            id: card.id,
            bookID: card.bookID,
            size: card.size.rawValue,
            hasFreeCenter: card.hasFreeCenter,
            wishIDs: Self.makeStrings(card.wishIDs),
            createdAt: card.createdAt,
            updatedAt: card.updatedAt
        )
    }

    /// 作成後に変わらない`id`、`bookID`、`size`、`hasFreeCenter`、`createdAt`以外を書き換える。
    func update(from card: BingoCard) {
        wishIDs = Self.makeStrings(card.wishIDs)
        updatedAt = card.updatedAt
    }

    /// 保存された値が読めないときは、別の値で補わずにエラーにする。
    func makeCard() throws(DomainError) -> BingoCard {
        guard let size = BingoSize(rawValue: size) else { throw .storage }
        var ids: [UUID?] = []
        for string in wishIDs {
            let id = UUID(uuidString: string)
            if id == nil, !string.isEmpty { throw .storage }
            ids.append(id)
        }
        return try BingoCard(
            id: id,
            bookID: bookID,
            size: size,
            hasFreeCenter: hasFreeCenter,
            wishIDs: ids,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }

    private static func makeStrings(_ ids: [UUID?]) -> [String] {
        ids.map { $0?.uuidString ?? "" }
    }
}
