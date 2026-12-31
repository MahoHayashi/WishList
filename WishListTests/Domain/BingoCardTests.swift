import Foundation
import Testing
@testable import WishList

struct BingoCardTests {
    /// 毎回同じ順番の乱数。
    private struct SeededGenerator: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var value = state
            value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
            value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
            return value ^ (value >> 31)
        }
    }

    private func makeCard(_ size: BingoSize, free: Bool = false, wishIDs: [UUID?]? = nil) throws(DomainError) -> BingoCard {
        try BingoCard(
            id: UUID(), bookID: UUID(), size: size, hasFreeCenter: free, wishIDs: wishIDs,
            createdAt: Date(timeIntervalSince1970: 0), updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    private func makeIDs(_ count: Int) -> [UUID] { (0..<count).map { _ in UUID() } }

    @Test(arguments: [
        (BingoSize.three, false, 9, nil), (.three, true, 8, 4),
        (.four, false, 16, nil),
        (.five, false, 25, nil), (.five, true, 24, 12),
    ] as [(BingoSize, Bool, Int, Int?)])
    func 大きさとFREEで置けるマスの数が決まる(size: BingoSize, free: Bool, count: Int, freePosition: Int?) throws {
        let card = try makeCard(size, free: free)
        #expect(card.wishCellCount == count)
        #expect(card.freePosition == freePosition)
        #expect(card.placedCount == 0)
    }

    @Test func 正しくない形のBingoは作れない() {
        let id = UUID()
        #expect(throws: DomainError.validation(.invalidBingoLayout)) { try makeCard(.four, free: true) }
        #expect(throws: DomainError.validation(.invalidBingoLayout)) { try makeCard(.three, wishIDs: [id]) }
        #expect(throws: DomainError.validation(.invalidBingoLayout)) {
            try makeCard(.three, free: true, wishIDs: [nil, nil, nil, nil, id, nil, nil, nil, nil])
        }
        #expect(throws: DomainError.validation(.wishAlreadyInBingo)) {
            try makeCard(.three, wishIDs: [id, id, nil, nil, nil, nil, nil, nil, nil])
        }
    }

    @Test func Wishを置く_置き換える_外す() throws {
        let ids = makeIDs(2)
        var card = try makeCard(.three)
        try card.place(ids[0], at: 0)
        try card.place(ids[0], at: 0)
        #expect(card.placedCount == 1)
        try card.place(ids[1], at: 0)
        #expect(card.wishIDs[0] == ids[1])
        card.remove(ids[1])
        #expect(card.placedCount == 0)
    }

    @Test func 同じWishやFREEと範囲の外には置けない() throws {
        let id = UUID()
        var card = try makeCard(.three, free: true)
        try card.place(id, at: 0)
        #expect(throws: DomainError.validation(.wishAlreadyInBingo)) { try card.place(id, at: 1) }
        for position in [-1, 4, 9] {
            #expect(throws: DomainError.validation(.invalidBingoLayout)) { try card.place(UUID(), at: position) }
        }
        #expect(card.placedCount == 1)
    }

    @Test func ランダム配置は置いたマスを残して空きマスだけ埋める() throws {
        var generator = SeededGenerator(state: 1)
        let ids = makeIDs(20)
        var card = try makeCard(.three, free: true)
        try card.place(ids[0], at: 8)
        card.placeRandomly(from: ids, using: &generator)
        #expect(card.wishIDs[8] == ids[0])
        #expect(card.wishIDs[4] == nil)
        // 重複があれば、種類の数が減る。
        #expect(card.placedWishIDs.count == 8)
        #expect(card.placedWishIDs.isSubset(of: ids))
    }

    @Test func 埋めるマスがないときのランダム配置は並べ直す() throws {
        var generator = SeededGenerator(state: 1)
        let ids = makeIDs(20)
        var card = try makeCard(.three)
        card.placeRandomly(from: ids, using: &generator)
        let before = card.wishIDs
        card.placeRandomly(from: ids, using: &generator)
        #expect(card.wishIDs != before)
        #expect(card.placedWishIDs.count == 9)
    }

    @Test func Wishが足りないときのランダム配置はあるだけ置く() throws {
        var generator = SeededGenerator(state: 1)
        let ids = makeIDs(3)
        var card = try makeCard(.three)
        // もう一度押すと、同じWishのまま場所だけが変わる。
        for _ in 0..<2 {
            card.placeRandomly(from: ids, using: &generator)
            #expect(card.placedWishIDs == Set(ids))
        }
        card.placeRandomly(from: [], using: &generator)
        #expect(card.placedWishIDs == Set(ids))
    }
}
