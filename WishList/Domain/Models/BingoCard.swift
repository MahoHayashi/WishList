import Foundation

/// Bingoの一辺のマスの数。
///
/// rawValueは保存に使う。
nonisolated enum BingoSize: Int, CaseIterable, Sendable {
    case three = 3
    case four = 4
    case five = 5

    var cellCount: Int { rawValue * rawValue }

    /// 中央のマスの位置。4×4には中央がないので`nil`。
    var center: Int? { rawValue.isMultiple(of: 2) ? nil : cellCount / 2 }
}

/// 本のWishを並べたBingo。1冊に何枚でも作れる。
///
/// 持つのは「どのマスにどのWishを置いたか」だけ。達成したマスやラインは`BingoEngine`がWishから計算する。
nonisolated struct BingoCard: Identifiable, Equatable, Sendable {
    let id: UUID
    let bookID: UUID
    let size: BingoSize
    /// 中央を、最初から達成扱いのFREEにするか。
    let hasFreeCenter: Bool
    /// 左上から右へ、上の行から順に並べたマス。`nil`は空きマスかFREE。
    private(set) var wishIDs: [UUID?]
    let createdAt: Date
    var updatedAt: Date

    /// `wishIDs`を省くと、すべて空きマスにする。
    init(
        id: UUID,
        bookID: UUID,
        size: BingoSize,
        hasFreeCenter: Bool,
        wishIDs: [UUID?]? = nil,
        createdAt: Date,
        updatedAt: Date
    ) throws(DomainError) {
        self.id = id
        self.bookID = bookID
        self.size = size
        self.hasFreeCenter = hasFreeCenter
        self.wishIDs = wishIDs ?? Array(repeating: nil, count: size.cellCount)
        self.createdAt = createdAt
        self.updatedAt = updatedAt

        guard !hasFreeCenter || size.center != nil, self.wishIDs.count == size.cellCount else {
            throw .validation(.invalidBingoLayout)
        }
        if let freePosition, self.wishIDs[freePosition] != nil { throw .validation(.invalidBingoLayout) }
        guard placedWishIDs.count == placedCount else { throw .validation(.wishAlreadyInBingo) }
    }

    /// 空のBingoを作る。中央のない大きさでは、FREEを望んでも「なし」にする。
    init(id: UUID, bookID: UUID, size: BingoSize, prefersFreeCenter: Bool, createdAt: Date) {
        self.id = id
        self.bookID = bookID
        self.size = size
        hasFreeCenter = prefersFreeCenter && size.center != nil
        wishIDs = Array(repeating: nil, count: size.cellCount)
        self.createdAt = createdAt
        updatedAt = createdAt
    }

    /// 作っている途中で大きさかFREEを変えたBingo。置いてあるWishは、入るだけ引き継ぐ。
    func rebuilt(size newSize: BingoSize, prefersFreeCenter: Bool) -> BingoCard {
        var card = BingoCard(
            id: id, bookID: bookID, size: newSize, prefersFreeCenter: prefersFreeCenter, createdAt: createdAt
        )
        var moved: [UUID] = []
        for (position, wishID) in wishIDs.enumerated() {
            guard let wishID else { continue }
            if newSize == size, position != card.freePosition {
                card.wishIDs[position] = wishID
            } else {
                moved.append(wishID)
            }
        }
        let emptyPositions = card.wishIDs.indices.filter { card.wishIDs[$0] == nil && $0 != card.freePosition }
        for (position, wishID) in zip(emptyPositions, moved) { card.wishIDs[position] = wishID }
        return card
    }

    var freePosition: Int? { hasFreeCenter ? size.center : nil }

    /// Wishを置けるマスの数。FREEは数えない。
    var wishCellCount: Int { size.cellCount - (hasFreeCenter ? 1 : 0) }

    /// Wishを置いてあるマスの数。
    var placedCount: Int { wishIDs.count { $0 != nil } }

    var placedWishIDs: Set<UUID> { Set(wishIDs.compactMap { $0 }) }

    /// マスにWishを置く。すでにWishがあるマスでは置き換える。
    mutating func place(_ wishID: UUID, at position: Int) throws(DomainError) {
        guard wishIDs.indices.contains(position), position != freePosition else {
            throw .validation(.invalidBingoLayout)
        }
        guard wishIDs[position] != wishID else { return }
        guard !placedWishIDs.contains(wishID) else { throw .validation(.wishAlreadyInBingo) }
        wishIDs[position] = wishID
    }

    /// Wishをマスから外す。Wishそのものは消えない。
    mutating func remove(_ wishID: UUID) {
        wishIDs = wishIDs.map { $0 == wishID ? nil : $0 }
    }

    /// 置いてあるWishは動かさず、空きマスを候補から埋める。
    /// 埋められるマスがないときは、候補から選び直して全体を並べ直す。
    mutating func placeRandomly(from candidates: [UUID], using generator: inout some RandomNumberGenerator) {
        guard !candidates.isEmpty else { return }
        let unused = Set(candidates).subtracting(placedWishIDs)
        if placedCount == wishCellCount || unused.isEmpty {
            wishIDs = Array(repeating: nil, count: size.cellCount)
        }
        // 種が同じなら同じ結果になるよう、並びが決まっていないSetは直接混ぜない。
        let placed = placedWishIDs
        var seen: Set<UUID> = []
        let choices = candidates.filter { !placed.contains($0) && seen.insert($0).inserted }.shuffled(using: &generator)
        let emptyPositions = wishIDs.indices
            .filter { wishIDs[$0] == nil && $0 != freePosition }
            .shuffled(using: &generator)
        for (position, wishID) in zip(emptyPositions, choices) { wishIDs[position] = wishID }
    }
}
