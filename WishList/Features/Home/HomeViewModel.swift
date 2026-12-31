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
    /// 個人の本。作成日順。ゴミ箱の本と、アーカイブした本は含まない。
    var personalBooks: [WishBook] { books.filter(\.isOnShelf) }
    var archivedBookCount: Int { books.count { $0.deletedAt == nil && $0.archivedAt != nil } }
    /// ゴミ箱の本の数。元に戻せなくなった本は含まない。
    var trashedBookCount: Int { books.count { $0.deletedAt != nil && !$0.isTrashExpired(at: now()) } }
    /// アーカイブやゴミ箱の操作に失敗したときの内容。画面が閉じると`nil`に戻す。
    var actionError: BookActionError?
    /// 値を変えると、画面が購読をやり直す。
    private(set) var attempt = 0
    /// 個人の本。ゴミ箱の本と、アーカイブした本も含む。
    private var books: [WishBook] = []
    private var progressByBook: [UUID: WishProgress]?
    private var hasBooks = false
    private let bookClient: BookClient
    private let wishClient: WishClient
    private let now: () -> Date

    init(bookClient: BookClient, wishClient: WishClient, now: @escaping () -> Date = { .now }) {
        self.now = now
        self.bookClient = bookClient
        self.wishClient = wishClient
    }

    func progress(of book: WishBook) -> WishProgress {
        progressByBook?[book.id] ?? WishProgress(wishes: [])
    }

    /// 開いている本。閉じる途中でも表示が消えないよう、ゴミ箱に入れるかアーカイブした直後の本も返す。
    func book(id: UUID) -> WishBook? {
        books.first { $0.id == id }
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

    /// 期限が過ぎた本を完全に削除する。起動したときと、アプリに戻ったときに呼ぶ。
    ///
    /// 失敗しても画面には出さない。期限が過ぎた本はもう見えず、次に開いたときにやり直すため。
    func deleteExpiredBooks() async {
        try? await bookClient.deleteExpired(now())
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
