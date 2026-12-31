import Foundation
import Observation

/// 新しいBingoを作る画面を受け持つ。
@MainActor
@Observable
final class BingoEditorViewModel {
    private(set) var card: BingoCard
    private(set) var isSaving = false
    /// 保存に失敗したときのメッセージ。画面が閉じると`nil`に戻す。
    var saveErrorMessage: String?

    /// 置けるWish。本のWishListの順。
    let wishes: [Wish]
    let categories: [Category]

    /// 4×4から戻したときに、選んでいたFREEも戻せるよう、`card`とは別に覚えておく。
    private var prefersFreeCenter = false
    private let bingoClient: BingoClient
    private let now: () -> Date

    init(
        bookID: UUID,
        wishes: [Wish],
        categories: [Category],
        bingoClient: BingoClient,
        now: @escaping () -> Date = { .now }
    ) {
        self.wishes = wishes
        self.categories = categories
        self.bingoClient = bingoClient
        self.now = now
        card = BingoCard(id: UUID(), bookID: bookID, size: .three, prefersFreeCenter: false, createdAt: now())
    }

    var size: BingoSize {
        get { card.size }
        set { card = card.rebuilt(size: newValue, prefersFreeCenter: prefersFreeCenter) }
    }

    var hasFreeCenter: Bool {
        get { card.hasFreeCenter }
        set {
            prefersFreeCenter = newValue
            card = card.rebuilt(size: card.size, prefersFreeCenter: newValue)
        }
    }

    var canHaveFreeCenter: Bool { card.size.center != nil }

    /// 全部のマスを埋めなくても、1マス置けば作れる。
    var canSave: Bool { card.placedCount > 0 && !isSaving }

    func title(of wishID: UUID) -> String? {
        wishes.first { $0.id == wishID }?.title
    }

    /// マスにWishを置く。`nil`を渡すと、マスを空ける。
    func place(_ wishID: UUID?, at position: Int) {
        if let wishID {
            // 選ぶ画面では、配置ずみのWishとFREEのマスを選べない。
            try? card.place(wishID, at: position)
        } else if let current = card.wishIDs[position] {
            card.remove(current)
        }
    }

    func placeRandomly() {
        var generator = SystemRandomNumberGenerator()
        card.placeRandomly(from: wishes.map(\.id), using: &generator)
    }

    /// 保存できたら`true`を返す。
    func save() async -> Bool {
        guard canSave else { return false }
        isSaving = true
        defer { isSaving = false }
        do {
            card.updatedAt = now()
            try await bingoClient.save(card)
            return true
        } catch {
            saveErrorMessage = error.localizedDescription
            return false
        }
    }
}
