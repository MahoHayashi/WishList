import Foundation
import Observation

/// 本の「Bingo」の章を受け持つ。
@MainActor
@Observable
final class BingoViewModel {
    enum Phase: Equatable {
        case loading
        case loaded
        case failed(message: String)
    }

    /// Bingo、Wish、カテゴリ、思い出がすべてそろうまでは`loading`。
    private(set) var phase = Phase.loading
    private(set) var categories: [Category] = []
    /// 値を変えると、画面が購読をやり直す。
    private(set) var attempt = 0
    /// 変更の保存に失敗したときのメッセージ。画面が閉じると`nil`に戻す。
    var errorMessage: String?
    /// この画面で達成にした回数。増えたときに、軽く振動させる。
    private(set) var completionCount = 0

    private var storedCards: [BingoCard]?
    private var storedWishes: [Wish]?
    private var hasCategories = false
    private var memories: [UUID: WishMemory]?
    private var requestedPage = 0
    /// 作ったばかりのBingo。一覧に届いたら、そのページを開く。
    private var cardToReveal: UUID?
    /// 前の変更を保存している途中か。古い内容で上書きしないよう、終わるまで次を受け付けない。
    private var isSaving = false

    private let bookID: UUID
    private let bingoClient: BingoClient
    private let wishClient: WishClient
    private let categoryClient: CategoryClient
    private let memoryClient: MemoryClient
    private let timeZone: TimeZone
    private let now: () -> Date

    init(
        bookID: UUID,
        bingoClient: BingoClient,
        wishClient: WishClient,
        categoryClient: CategoryClient,
        memoryClient: MemoryClient,
        timeZone: TimeZone = .current,
        now: @escaping () -> Date = { .now }
    ) {
        self.bookID = bookID
        self.bingoClient = bingoClient
        self.wishClient = wishClient
        self.categoryClient = categoryClient
        self.memoryClient = memoryClient
        self.timeZone = timeZone
        self.now = now
    }

    // MARK: - 表示する内容

    /// 作った順のBingo。1枚が1ページになる。
    var cards: [BingoCard] { storedCards ?? [] }

    /// 今のページ。0から数える。Bingoが減ってページがなくなったら、最後のページにする。
    var currentPage: Int { max(min(requestedPage, cards.count - 1), 0) }

    /// 今のページのBingo。`nil`はまだ作っていない。
    var currentCard: BingoCard? { cards.indices.contains(currentPage) ? cards[currentPage] : nil }

    var wishes: [Wish] { storedWishes ?? [] }

    func result(of card: BingoCard) -> BingoResult {
        BingoEngine.evaluate(card, wishes: wishes)
    }

    func title(of wishID: UUID) -> String? {
        wishes.first { $0.id == wishID }?.title
    }

    func wish(id: UUID) -> Wish? {
        wishes.first { $0.id == id }
    }

    /// まだ何も残していないWishには、空の思い出を返す。
    func memory(of wish: Wish) -> WishMemory {
        memories?[wish.id] ?? WishMemory(for: wish)
    }

    // MARK: - ページ

    /// 範囲の外を指定しても、最初か最後のページで止まる。
    func goToPage(_ page: Int) {
        requestedPage = max(min(page, cards.count - 1), 0)
    }

    /// 作ったBingoのページを開く。
    func reveal(cardID: UUID) {
        cardToReveal = cardID
        revealIfPossible()
    }

    private func revealIfPossible() {
        guard let page = cards.firstIndex(where: { $0.id == cardToReveal }) else { return }
        goToPage(page)
        cardToReveal = nil
    }

    // MARK: - 変更

    /// マスにWishを置く。`nil`を渡すと、マスを空ける。
    func place(_ wishID: UUID?, at position: Int, cardID: UUID) async {
        guard var card = cards.first(where: { $0.id == cardID }), card.wishIDs[position] != wishID else { return }
        await change {
            if let wishID {
                try card.place(wishID, at: position)
            } else if let current = card.wishIDs[position] {
                card.remove(current)
            }
            card.updatedAt = now()
            try await bingoClient.save(card)
        }
    }

    /// 未達成なら今日の日付で達成にし、達成済みなら未達成に戻す。
    func toggleCompletion(wishID: UUID) async {
        guard var wish = wish(id: wishID) else { return }
        await change {
            wish.toggleCompletion(now: now(), timeZone: timeZone)
            try await wishClient.save(wish)
            if wish.isCompleted { completionCount += 1 }
        }
    }

    /// Bingoを削除する。Wishは残る。
    func delete(cardID: UUID) async {
        await change { try await bingoClient.delete(cardID) }
    }

    private func change(_ operation: () async throws -> Void) async {
        guard !isSaving else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            try await operation()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - 購読

    /// 変更を受け取り続ける。画面が閉じると終わる。
    func observe() async {
        do {
            // どれかが失敗したら、残りも止める。
            try await withThrowingTaskGroup(of: Void.self) { group in
                group.addTask { try await self.observeCards() }
                group.addTask { try await self.observeWishes() }
                group.addTask { try await self.observeCategories() }
                group.addTask { try await self.observeMemories() }
                // waitForAllは、失敗しても残りが終わるまで待ち続けるので使わない。
                for try await _ in group {}
            }
        } catch is CancellationError {
            // 画面を閉じたときの正常な終了
        } catch {
            phase = .failed(message: error.localizedDescription)
        }
    }

    func retry() {
        phase = .loading
        storedCards = nil
        storedWishes = nil
        hasCategories = false
        memories = nil
        attempt += 1
    }

    private func observeCards() async throws {
        for try await cards in bingoClient.observe(bookID) {
            storedCards = cards
            revealIfPossible()
            showIfReady()
        }
    }

    private func observeWishes() async throws {
        for try await wishes in wishClient.observe(bookID) {
            storedWishes = wishes
            showIfReady()
        }
    }

    private func observeCategories() async throws {
        for try await categories in categoryClient.observe(bookID) {
            self.categories = categories
            hasCategories = true
            showIfReady()
        }
    }

    private func observeMemories() async throws {
        for try await memories in memoryClient.observe(bookID) {
            self.memories = Dictionary(uniqueKeysWithValues: memories.map { ($0.wishID, $0) })
            showIfReady()
        }
    }

    private func showIfReady() {
        if storedCards != nil, storedWishes != nil, hasCategories, memories != nil { phase = .loaded }
    }
}
