import Foundation

/// Bingoの縦・横・斜めの1列。
nonisolated enum BingoLine: Hashable, Sendable {
    case row(Int)
    case column(Int)
    /// 左上から右下。
    case diagonal
    /// 右上から左下。
    case antiDiagonal

    static func all(in size: BingoSize) -> [BingoLine] {
        let indices = 0..<size.rawValue
        return indices.map(BingoLine.row) + indices.map(BingoLine.column) + [.diagonal, .antiDiagonal]
    }

    /// この列に入るマスの位置。
    func positions(in size: BingoSize) -> [Int] {
        let side = size.rawValue
        return (0..<side).map { index in
            switch self {
            case .row(let row): row * side + index
            case .column(let column): index * side + column
            case .diagonal: index * side + index
            case .antiDiagonal: index * side + (side - 1 - index)
            }
        }
    }
}

/// Bingoの達成状況。保存せず、Wishからその都度計算する。
nonisolated struct BingoResult: Equatable, Sendable {
    /// 達成したマスの位置。FREEも入る。
    let completedPositions: Set<Int>
    /// そろったライン。
    let lines: Set<BingoLine>
    /// 達成したWishの数と、Wishを置けるマスの数。FREEは入らず、空きマスは未達成に数える。
    let progress: WishProgress
}

/// Bingoの判定。
nonisolated enum BingoEngine {
    /// `wishes`にないWishのマスは、未達成として扱う。
    static func evaluate(_ card: BingoCard, wishes: [Wish]) -> BingoResult {
        let completedIDs = Set(wishes.filter(\.isCompleted).map(\.id))
        let wishPositions = card.wishIDs.indices.filter { position in
            card.wishIDs[position].map(completedIDs.contains) ?? false
        }
        var completed = Set(wishPositions)
        if let freePosition = card.freePosition { completed.insert(freePosition) }

        return BingoResult(
            completedPositions: completed,
            lines: Set(BingoLine.all(in: card.size).filter { completed.isSuperset(of: $0.positions(in: card.size)) }),
            progress: WishProgress(completedCount: wishPositions.count, totalCount: card.wishCellCount)
        )
    }
}
