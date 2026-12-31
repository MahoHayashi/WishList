import Foundation
import Observation

/// アーカイブした本の一覧と、本棚に戻す操作を受け持つ。
@MainActor
@Observable
final class ArchivedBooksViewModel {
    enum Phase: Equatable {
        case loading
        case loaded
        case failed(message: String)
    }

    private(set) var phase = Phase.loading
    /// 値を変えると、画面が購読をやり直す。
    private(set) var attempt = 0
    /// 操作に失敗したときの内容。画面が閉じると`nil`に戻す。
    var actionError: BookActionError?

    private var allBooks: [WishBook] = []
    private let bookClient: BookClient
    private let timeZone: TimeZone
    private let now: () -> Date

    init(bookClient: BookClient, timeZone: TimeZone = .current, now: @escaping () -> Date = { .now }) {
        self.bookClient = bookClient
        self.timeZone = timeZone
        self.now = now
    }

    /// 新しくアーカイブした順。ゴミ箱の本は含まない。
    var books: [WishBook] {
        allBooks
            .filter { $0.type == .personal && $0.deletedAt == nil && $0.archivedAt != nil }
            .sorted { ($0.archivedAt ?? .distantPast) > ($1.archivedAt ?? .distantPast) }
    }

    /// 開いている本。閉じる途中でも表示が消えないよう、本棚に戻した直後の本も返す。
    func book(id: UUID) -> WishBook? {
        allBooks.first { $0.id == id }
    }

    func archivedDate(of book: WishBook) -> LocalDate? {
        book.archivedAt.map { LocalDate($0, in: timeZone) }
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
            for try await books in bookClient.observe() {
                allBooks = books
                phase = .loaded
            }
        } catch is CancellationError {
            // 画面を閉じたときの正常な終了
        } catch {
            phase = .failed(message: error.localizedDescription)
        }
    }

    func retry() {
        phase = .loading
        attempt += 1
    }
}
