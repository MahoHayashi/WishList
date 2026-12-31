import CoreGraphics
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

    private var cards: [BingoCard]?
    private var storedWishes: [Wish]?
    private var hasCategories = false
    private var memories: [UUID: WishMemory]?
    /// 達成したマスに出す写真。
    private var photos: [WishPhoto: CGImage] = [:]
    /// 3×3のマスに、細長い写真を切り抜いて出しても粗くならない大きさ。
    private static let photoPixelSize = 480

    private let bookID: UUID
    private let bingoClient: BingoClient
    private let wishClient: WishClient
    private let categoryClient: CategoryClient
    private let memoryClient: MemoryClient
    private let photoClient: PhotoClient

    init(
        bookID: UUID,
        bingoClient: BingoClient,
        wishClient: WishClient,
        categoryClient: CategoryClient,
        memoryClient: MemoryClient,
        photoClient: PhotoClient
    ) {
        self.bookID = bookID
        self.bingoClient = bingoClient
        self.wishClient = wishClient
        self.categoryClient = categoryClient
        self.memoryClient = memoryClient
        self.photoClient = photoClient
    }

    // MARK: - 表示する内容

    /// 表示するBingo。`nil`はまだ作っていない。
    var card: BingoCard? { cards?.first }

    var wishes: [Wish] { storedWishes ?? [] }

    func result(of card: BingoCard) -> BingoResult {
        BingoEngine.evaluate(card, wishes: wishes)
    }

    func title(of wishID: UUID) -> String? {
        wishes.first { $0.id == wishID }?.title
    }

    /// 思い出の代表の写真。
    func photo(of wishID: UUID) -> CGImage? {
        memories?[wishID]?.representativePhoto.flatMap { photos[$0] }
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
        cards = nil
        storedWishes = nil
        hasCategories = false
        memories = nil
        attempt += 1
    }

    private func observeCards() async throws {
        for try await cards in bingoClient.observe(bookID) {
            self.cards = cards
            showIfReady()
            await loadPhotos()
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
            await loadPhotos()
        }
    }

    /// Bingoに置いてあるWishの写真だけを読む。
    private func loadPhotos() async {
        let placed = (cards ?? []).reduce(into: Set<UUID>()) { $0.formUnion($1.placedWishIDs) }
        let needed = Set(placed.compactMap { memories?[$0]?.representativePhoto })
        photos = photos.filter { needed.contains($0.key) }
        for photo in needed where photos[photo] == nil {
            // 読めない写真があっても、チェックで達成したことは分かる。思い出の画面では理由を出す。
            photos[photo] = try? await photoClient.load(photo, Self.photoPixelSize)
        }
    }

    private func showIfReady() {
        if cards != nil, storedWishes != nil, hasCategories, memories != nil { phase = .loaded }
    }
}
