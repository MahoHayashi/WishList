import Foundation
import Observation

/// ゴミ箱の本の表示、復元、完全な削除を受け持つ。
@MainActor
@Observable
final class TrashViewModel {
    enum Phase: Equatable {
        case loading
        case loaded
        case failed(message: String)
    }

    private(set) var phase = Phase.loading
    /// 新しく入れた順。元に戻せなくなった本は含まない。
    private(set) var books: [WishBook] = []
    /// 値を変えると、画面が購読をやり直す。
    private(set) var attempt = 0
    /// 復元や削除に失敗したときのメッセージ。画面が閉じると`nil`に戻す。
    var errorMessage: String?
    private(set) var errorTitle = ""
    /// 復元か削除をしている途中の本。
    private(set) var processingIDs: Set<UUID> = []

    private let bookClient: BookClient
    private let now: () -> Date

    init(bookClient: BookClient, now: @escaping () -> Date = { .now }) {
        self.bookClient = bookClient
        self.now = now
    }

    func remainingDays(of book: WishBook) -> Int {
        book.remainingTrashDays(at: now()) ?? 0
    }

    func restore(_ book: WishBook) async {
        await perform(on: book, errorTitle: "元に戻せませんでした") {
            // 画面を開いたままにしている間に、期限が過ぎることがある。
            guard !book.isTrashExpired(at: now()) else { throw DomainError.notFound }
            var restored = book
            restored.deletedAt = nil
            restored.updatedAt = now()
            try await bookClient.save(restored)
        }
    }

    func delete(_ book: WishBook) async {
        await perform(on: book, errorTitle: "削除できませんでした") {
            try await bookClient.delete(book.id)
        }
    }

    private func perform(on book: WishBook, errorTitle: String, _ action: () async throws -> Void) async {
        guard !processingIDs.contains(book.id) else { return }
        processingIDs.insert(book.id)
        defer { processingIDs.remove(book.id) }
        do {
            try await action()
        } catch {
            self.errorTitle = errorTitle
            errorMessage = error.localizedDescription
        }
    }

    /// 変更を受け取り続ける。画面が閉じると終わる。
    func observe() async {
        do {
            for try await books in bookClient.observe() {
                self.books = books
                    .filter { $0.type == .personal && $0.deletedAt != nil && !$0.isTrashExpired(at: now()) }
                    .sorted { ($0.deletedAt ?? .distantPast) > ($1.deletedAt ?? .distantPast) }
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
