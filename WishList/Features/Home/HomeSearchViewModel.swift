import CoreGraphics
import Foundation
import Observation

/// Homeの検索を受け持つ。
@MainActor
@Observable
final class HomeSearchViewModel {
    enum Phase: Equatable {
        case loading
        case loaded
        case failed(message: String)
    }

    var query = ""
    /// Wish、カテゴリ、思い出がすべてそろうまでは`loading`。
    private(set) var phase = Phase.loading
    /// 値を変えると、画面が購読をやり直す。
    private(set) var attempt = 0

    private var wishes: [Wish]?
    private var categories: [Category]?
    private var memories: [UUID: WishMemory]?
    private var photos: [WishPhoto: CGImage] = [:]
    private static let rowPhotoPixelSize = 240

    private let wishClient: WishClient
    private let categoryClient: CategoryClient
    private let memoryClient: MemoryClient
    private let photoClient: PhotoClient

    init(wishClient: WishClient, categoryClient: CategoryClient, memoryClient: MemoryClient, photoClient: PhotoClient) {
        self.wishClient = wishClient
        self.categoryClient = categoryClient
        self.memoryClient = memoryClient
        self.photoClient = photoClient
    }

    /// 空白だけのときは、まだ探していない。
    var isSearching: Bool { !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    func sections(in books: [WishBook]) -> [WishSearch.Section] {
        WishSearch.sections(matching: query, books: books, wishes: wishes ?? [], categories: categories ?? [])
    }

    func wish(id: UUID) -> Wish? { wishes?.first { $0.id == id } }

    func categories(in bookID: UUID) -> [Category] { (categories ?? []).filter { $0.bookID == bookID } }

    func category(of wish: Wish) -> Category? { categories?.first { $0.id == wish.categoryID } }

    func memory(of wish: Wish) -> WishMemory { memories?[wish.id] ?? WishMemory(for: wish) }

    // MARK: - 写真

    /// 達成済みのWishの行に出す代表の写真。
    func representativePhoto(of wish: Wish) -> WishPhoto? {
        wish.isCompleted ? memories?[wish.id]?.representativePhoto : nil
    }

    func rowPhoto(of wish: Wish) -> CGImage? { representativePhoto(of: wish).flatMap { photos[$0] } }

    /// 行が画面に出るときに呼ぶ。読めないときは、花のスタンプのままにする。
    func loadRowPhoto(of wish: Wish) async {
        guard let photo = representativePhoto(of: wish), photos[photo] == nil else { return }
        photos[photo] = try? await photoClient.load(photo, Self.rowPhotoPixelSize)
    }

    // MARK: - 購読

    /// 変更を受け取り続ける。検索をやめると終わる。
    func observe() async {
        do {
            // どれかが失敗したら、残りも止める。
            try await withThrowingTaskGroup(of: Void.self) { group in
                group.addTask { try await self.observeWishes() }
                group.addTask { try await self.observeCategories() }
                group.addTask { try await self.observeMemories() }
                // waitForAllは、失敗しても残りが終わるまで待ち続けるので使わない。
                for try await _ in group {}
            }
        } catch is CancellationError {
            // 検索をやめたときの正常な終了
        } catch {
            phase = .failed(message: error.localizedDescription)
        }
    }

    func retry() {
        phase = .loading
        wishes = nil
        categories = nil
        memories = nil
        attempt += 1
    }

    private func observeWishes() async throws {
        for try await wishes in wishClient.observeAll() {
            self.wishes = wishes
            showIfReady()
        }
    }

    private func observeCategories() async throws {
        for try await categories in categoryClient.observeAll() {
            self.categories = categories
            showIfReady()
        }
    }

    private func observeMemories() async throws {
        for try await memories in memoryClient.observeAll() {
            self.memories = Dictionary(memories.map { ($0.wishID, $0) }, uniquingKeysWith: { first, _ in first })
            showIfReady()
        }
    }

    private func showIfReady() {
        if wishes != nil, categories != nil, memories != nil { phase = .loaded }
    }
}
