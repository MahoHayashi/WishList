import Foundation
import Observation

/// Homeの本棚に並べる本を受け持つ。
@MainActor
@Observable
final class HomeViewModel {
    enum Phase: Equatable {
        case loading
        case loaded
        case failed(message: String)
    }

    /// 本とWishの両方がそろうまでは`loading`。先に本だけ出すと、達成数が一瞬0になるため。
    private(set) var phase = Phase.loading
    /// 個人の本。選んだ順に並べる。
    var personalBooks: [WishBook] { preference.sorted(books, by: preference.bookOrder) }
    var sortOrder: BookSortOrder { preference.bookOrder }
    /// 手動で決めた順の本。
    var manuallySortedBooks: [WishBook] { preference.sorted(books, by: .manual) }
    /// 本を削除できなかったときのメッセージ。画面が閉じると`nil`に戻す。
    var deleteErrorMessage: String?
    /// 値を変えると、画面が購読をやり直す。
    private(set) var attempt = 0
    private var books: [WishBook] = []
    private var preference: SortPreference
    private var progressByBook: [UUID: WishProgress]?
    private var hasBooks = false
    private let bookClient: BookClient
    private let wishClient: WishClient
    private let sortPreferenceClient: SortPreferenceClient
    private let now: () -> Date

    init(
        bookClient: BookClient,
        wishClient: WishClient,
        sortPreferenceClient: SortPreferenceClient,
        now: @escaping () -> Date = { .now }
    ) {
        self.sortPreferenceClient = sortPreferenceClient
        self.now = now
        preference = sortPreferenceClient.load()
        self.bookClient = bookClient
        self.wishClient = wishClient
    }

    func progress(of book: WishBook) -> WishProgress {
        progressByBook?[book.id] ?? WishProgress(wishes: [])
    }

    /// 開いている本。
    func book(id: UUID) -> WishBook? {
        books.first { $0.id == id }
    }

    // MARK: - 並び替え

    func setSortOrder(_ order: BookSortOrder) {
        preference = sortPreferenceClient.update { $0.bookOrder = order }
    }

    func reorder(_ books: [WishBook]) {
        preference = sortPreferenceClient.update { $0.manualBookIDs = books.map(\.id) }
    }

    /// 本を開いたことを残す。本棚の順は、戻ってきたときに変える。
    func markOpened(bookID: UUID) {
        sortPreferenceClient.update { $0.openedAt[bookID] = now() }
    }

    /// 本棚が画面に出るたびに呼ぶ。ほかのタブで開いた本も順番に反映する。
    func reloadPreference() {
        let latest = sortPreferenceClient.load()
        if latest != preference { preference = latest }
    }

    /// 本を、中のWishや写真ごと削除する。元には戻せない。
    func delete(_ book: WishBook) async {
        do {
            try await bookClient.delete(book.id)
            preference = sortPreferenceClient.update { $0.remove(bookID: book.id) }
        } catch {
            deleteErrorMessage = error.localizedDescription
        }
    }

    /// 本とWishの変更を受け取り続ける。画面が閉じると終わる。
    func observe() async {
        do {
            // どちらかが失敗したら、もう片方も止める。
            try await withThrowingTaskGroup(of: Void.self) { group in
                group.addTask { try await self.observeBooks() }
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

    private func observeBooks() async throws {
        for try await books in bookClient.observe() {
            self.books = books.filter { $0.type == .personal }
            hasBooks = true
            showIfReady()
        }
    }

    private func observeWishes() async throws {
        for try await wishes in wishClient.observeAll() {
            progressByBook = Dictionary(grouping: wishes, by: \.bookID).mapValues(WishProgress.init(wishes:))
            showIfReady()
        }
    }

    private func showIfReady() {
        if hasBooks, progressByBook != nil { phase = .loaded }
    }

    func retry() {
        phase = .loading
        hasBooks = false
        progressByBook = nil
        attempt += 1
    }
}
