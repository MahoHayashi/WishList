import Foundation
import Testing
@testable import WishList

struct BingoEngineTests {
    /// 指定したマスだけが達成済みのBingoを判定する。`empty`は空きマス。
    private func evaluate(
        _ size: BingoSize, free: Bool = false, completed: Set<Int>, empty: Set<Int> = []
    ) throws -> BingoResult {
        let bookID = UUID()
        var card = try BingoCard(
            id: UUID(), bookID: bookID, size: size, hasFreeCenter: free, createdAt: .now, updatedAt: .now
        )
        var wishes: [Wish] = []
        for position in 0..<size.cellCount where position != card.freePosition && !empty.contains(position) {
            let wish = try Wish(
                id: UUID(), bookID: bookID, title: "Wish",
                completedDate: completed.contains(position) ? LocalDate(year: 2027, month: 1, day: 1) : nil,
                sortIndex: position, createdAt: .now, updatedAt: .now
            )
            try card.place(wish.id, at: position)
            wishes.append(wish)
        }
        return BingoEngine.evaluate(card, wishes: wishes)
    }

    @Test(arguments: [
        (BingoSize.three, BingoLine.row(1), [3, 4, 5]),
        (.three, .column(2), [2, 5, 8]),
        (.three, .diagonal, [0, 4, 8]),
        (.three, .antiDiagonal, [2, 4, 6]),
        (.four, .row(3), [12, 13, 14, 15]),
        (.four, .column(0), [0, 4, 8, 12]),
        (.four, .diagonal, [0, 5, 10, 15]),
        (.four, .antiDiagonal, [3, 6, 9, 12]),
        (.five, .row(0), [0, 1, 2, 3, 4]),
        (.five, .column(4), [4, 9, 14, 19, 24]),
        (.five, .diagonal, [0, 6, 12, 18, 24]),
        (.five, .antiDiagonal, [4, 8, 12, 16, 20]),
    ])
    func 一列そろうとそのラインだけが成立する(size: BingoSize, line: BingoLine, positions: [Int]) throws {
        #expect(try evaluate(size, completed: Set(positions)).lines == [line])
        #expect(try evaluate(size, completed: Set(positions.dropLast())).lines.isEmpty)
    }

    @Test(arguments: BingoSize.allCases)
    func 全部達成するとすべてのラインが成立する(size: BingoSize) throws {
        let result = try evaluate(size, completed: Set(0..<size.cellCount))
        #expect(result.lines.count == size.rawValue * 2 + 2)
        #expect(result.progress.fraction == 1)
    }

    @Test func 一度に複数のラインが成立する() throws {
        #expect(try evaluate(.three, completed: [0, 1, 2, 3, 6]).lines == [.row(0), .column(0)])
    }

    @Test func FREEは達成扱いだが進捗には数えない() throws {
        let result = try evaluate(.three, free: true, completed: [0, 8])
        #expect(result.lines == [.diagonal])
        #expect(result.completedPositions == [0, 4, 8])
        #expect(result.progress == WishProgress(completedCount: 2, totalCount: 8))
    }

    @Test func 空きマスのある列は成立せず未達成に数える() throws {
        let result = try evaluate(.three, completed: [0, 1], empty: [2])
        #expect(result.lines.isEmpty)
        #expect(result.progress == WishProgress(completedCount: 2, totalCount: 9))
    }

    @Test func 見つからないWishのマスは未達成として扱う() throws {
        var card = try BingoCard(
            id: UUID(), bookID: UUID(), size: .three, hasFreeCenter: false, createdAt: .now, updatedAt: .now
        )
        try card.place(UUID(), at: 0)
        #expect(BingoEngine.evaluate(card, wishes: []).completedPositions.isEmpty)
    }
}
