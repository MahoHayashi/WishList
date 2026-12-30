import Foundation
import Observation

/// 本の「WishList」の章を受け持つ。カテゴリでの絞り込みと、ページの分け方を決める。
@MainActor
@Observable
final class WishListViewModel {
    enum Phase: Equatable {
        case loading
        case loaded
        case failed(message: String)
    }

    /// Wishとカテゴリの両方がそろうまでは`loading`。
    private(set) var phase = Phase.loading
    private(set) var categories: [Category] = []
    /// 絞り込んでいるカテゴリ。`nil`は「すべて」。
    private(set) var selectedCategoryID: UUID?
    /// 値を変えると、画面が購読をやり直す。
    private(set) var attempt = 0

    private var wishes: [Wish]?
    private var hasCategories = false
    private var requestedPage = 0
    private var pageSize = 6
    private let bookID: UUID
    private let wishClient: WishClient
    private let categoryClient: CategoryClient

    init(bookID: UUID, wishClient: WishClient, categoryClient: CategoryClient) {
        self.bookID = bookID
        self.wishClient = wishClient
        self.categoryClient = categoryClient
    }

    // MARK: - 表示する内容

    /// 絞り込みに関係なく、本全体の進捗。
    var progress: WishProgress { WishProgress(wishes: wishes ?? []) }

    /// 絞り込んだWishを、1ページ分ずつに分けたもの。Wishがないときも、空の1ページがある。
    var pages: [[Wish]] {
        let filtered = (wishes ?? []).filter { selectedCategoryID == nil || $0.categoryID == selectedCategoryID }
        guard !filtered.isEmpty else { return [[]] }
        return stride(from: 0, to: filtered.count, by: pageSize).map { start in
            Array(filtered[start..<min(start + pageSize, filtered.count)])
        }
    }

    /// 今のページ。0から数える。件数が減ってページがなくなったら、最後のページにする。
    var currentPage: Int { min(requestedPage, pages.count - 1) }

    func category(of wish: Wish) -> Category? {
        categories.first { $0.id == wish.categoryID }
    }

    // MARK: - 操作

    /// 絞り込みを変え、最初のページに戻す。
    func select(categoryID: UUID?) {
        selectedCategoryID = categoryID
        requestedPage = 0
    }

    /// 範囲の外を指定しても、最初か最後のページで止まる。
    func goToPage(_ page: Int) {
        requestedPage = min(max(page, 0), pages.count - 1)
    }

    /// 1ページに入る件数を、画面の高さに合わせて変える。見ていたWishがあるページにとどまる。
    func setPageSize(_ newSize: Int) {
        let newSize = max(newSize, 1)
        guard newSize != pageSize else { return }
        let firstVisibleIndex = currentPage * pageSize
        pageSize = newSize
        goToPage(firstVisibleIndex / newSize)
    }

    // MARK: - 購読

    /// Wishとカテゴリの変更を受け取り続ける。画面が閉じると終わる。
    func observe() async {
        do {
            // どちらかが失敗したら、もう片方も止める。
            try await withThrowingTaskGroup(of: Void.self) { group in
                group.addTask { try await self.observeWishes() }
                group.addTask { try await self.observeCategories() }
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
        wishes = nil
        hasCategories = false
        attempt += 1
    }

    private func observeWishes() async throws {
        for try await wishes in wishClient.observe(bookID) {
            self.wishes = wishes
            showIfReady()
        }
    }

    private func observeCategories() async throws {
        for try await categories in categoryClient.observe(bookID) {
            self.categories = categories
            hasCategories = true
            // 絞り込んでいたカテゴリがなくなったら、「すべて」に戻す。
            if let selectedCategoryID, !categories.contains(where: { $0.id == selectedCategoryID }) {
                select(categoryID: nil)
            }
            showIfReady()
        }
    }

    private func showIfReady() {
        if wishes != nil, hasCategories { phase = .loaded }
    }
}
