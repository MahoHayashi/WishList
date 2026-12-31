import Foundation
import Observation

/// すべての本のBingoの一覧を受け持つ。
@MainActor
@Observable
final class BingoListViewModel {
    enum Phase: Equatable {
        case loading
        case loaded
        case failed(message: String)
    }

    /// 一覧のカード1枚。
    struct Item: Identifiable, Equatable {
        let card: BingoCard
        let book: WishBook
        let result: BingoResult
        /// 同じ本の中で何枚目か。1から数える。
        let number: Int

        var id: UUID { card.id }
        /// FREEを除く、すべてのマスを達成したか。
        var isComplete: Bool { result.progress.completedCount == result.progress.totalCount }
    }

    /// 本、Bingo、Wishがすべてそろうまでは`loading`。
    private(set) var phase = Phase.loading
    /// アーカイブやゴミ箱の操作に失敗したときの内容。画面が閉じると`nil`に戻す。
    var actionError: BookActionError?
    /// 値を変えると、画面が購読をやり直す。
    private(set) var attempt = 0

    /// ゴミ箱の本と、アーカイブした本も含む。
    private var books: [WishBook]?
    private var cards: [BingoCard]?
    private var wishesByBook: [UUID: [Wish]]?

    private let bookClient: BookClient
    private let bingoClient: BingoClient
    private let wishClient: WishClient
    private let now: () -> Date

    init(
        bookClient: BookClient,
        bingoClient: BingoClient,
        wishClient: WishClient,
        now: @escaping () -> Date = { .now }
    ) {
        self.bookClient = bookClient
        self.bingoClient = bingoClient
        self.wishClient = wishClient
        self.now = now
    }

    /// 本棚と同じ本の順。同じ本の中では作った順。ゴミ箱の本、アーカイブした本、共有の本のBingoは含まない。
    var items: [Item] {
        let cardsByBook = Dictionary(grouping: cards ?? [], by: \.bookID)
        return (books ?? []).filter { $0.isOnShelf && $0.type == .personal }.flatMap { book in
            (cardsByBook[book.id] ?? []).enumerated().map { index, card in
                Item(
                    card: card,
                    book: book,
                    result: BingoEngine.evaluate(card, wishes: wishesByBook?[book.id] ?? []),
                    number: index + 1
                )
            }
        }
    }

    /// 開いている本。閉じる途中でも表示が消えないよう、ゴミ箱に入れるかアーカイブした直後の本も返す。
    func book(id: UUID) -> WishBook? {
        books?.first { $0.id == id }
    }

    func moveToTrash(_ book: WishBook) async {
        do {
            try await bookClient.moveToTrash(book, at: now())
        } catch {
            actionError = .trash(error)
        }
    }

    func setArchived(_ isArchived: Bool, _ book: WishBook) async {
        do {
            try await bookClient.setArchived(isArchived, book, at: now())
        } catch {
            actionError = .archive(error, isArchived: isArchived)
        }
    }

    /// 変更を受け取り続ける。画面が閉じると終わる。
    func observe() async {
        do {
            // どれかが失敗したら、残りも止める。
            try await withThrowingTaskGroup(of: Void.self) { group in
                group.addTask { try await self.observeBooks() }
                group.addTask { try await self.observeCards() }
                group.addTask { try await self.observeWishes() }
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
        books = nil
        cards = nil
        wishesByBook = nil
        attempt += 1
    }

    private func observeBooks() async throws {
        for try await books in bookClient.observe() {
            self.books = books
            showIfReady()
        }
    }

    private func observeCards() async throws {
        for try await cards in bingoClient.observeAll() {
            self.cards = cards
            showIfReady()
        }
    }

    private func observeWishes() async throws {
        for try await wishes in wishClient.observeAll() {
            wishesByBook = Dictionary(grouping: wishes, by: \.bookID)
            showIfReady()
        }
    }

    private func showIfReady() {
        if books != nil, cards != nil, wishesByBook != nil { phase = .loaded }
    }
}
