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
    /// 個人の本。作成日順。ゴミ箱の本は含まない。
    private(set) var personalBooks: [WishBook] = []
    /// 値を変えると、画面が購読をやり直す。
    private(set) var attempt = 0
    private var progressByBook: [UUID: WishProgress]?
    private var hasBooks = false
    private let bookClient: BookClient
    private let wishClient: WishClient

    init(bookClient: BookClient, wishClient: WishClient) {
        self.bookClient = bookClient
        self.wishClient = wishClient
    }

    func progress(of book: WishBook) -> WishProgress {
        progressByBook?[book.id] ?? WishProgress(wishes: [])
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
            personalBooks = books.filter { $0.type == .personal && $0.deletedAt == nil }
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
