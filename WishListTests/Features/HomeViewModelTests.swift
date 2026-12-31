import Foundation
import Testing
@testable import WishList

@MainActor
struct HomeViewModelTests {
    private func makeBook(_ title: String, type: BookType = .personal, deletedAt: Date? = nil) throws -> WishBook {
        try WishBook(
            id: UUID(),
            title: title,
            type: type,
            themeColor: .sage,
            decoration: .plain,
            period: nil,
            createdAt: Date(timeIntervalSince1970: 0),
            updatedAt: Date(timeIntervalSince1970: 0),
            deletedAt: deletedAt
        )
    }

    /// 渡した一覧を順に流し、最後に終わる。
    private func makeClient(_ snapshots: [[WishBook]], error: DomainError? = nil) -> BookClient {
        var client = BookClient.preview([])
        client.observe = {
            AsyncThrowingStream { continuation in
                snapshots.forEach { continuation.yield($0) }
                continuation.finish(throwing: error)
            }
        }
        return client
    }

    private func makeWishClient(_ snapshots: [[Wish]], error: DomainError? = nil) -> WishClient {
        var client = WishClient.preview([])
        client.observeAll = {
            AsyncThrowingStream { continuation in
                snapshots.forEach { continuation.yield($0) }
                continuation.finish(throwing: error)
            }
        }
        return client
    }

    private func makeWish(in book: WishBook, completed: Bool) throws -> Wish {
        try Wish(
            id: UUID(),
            bookID: book.id,
            title: "やりたいこと",
            completedDate: completed ? LocalDate(year: 2026, month: 12, day: 6) : nil,
            sortIndex: 0,
            createdAt: Date(timeIntervalSince1970: 0),
            updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    @Test func 本ごとに進捗を計算し取り消すと戻る() async throws {
        let first = try makeBook("1冊目")
        let second = try makeBook("2冊目")
        let empty = try makeBook("Wishのない本")
        var wish = try makeWish(in: first, completed: true)
        let others = [try makeWish(in: first, completed: false), try makeWish(in: second, completed: true)]
        let books = makeClient([[first, second, empty]])

        let viewModel = HomeViewModel(bookClient: books, wishClient: makeWishClient([[wish] + others]))
        await viewModel.observe()
        #expect(viewModel.progress(of: first) == WishProgress(completedCount: 1, totalCount: 2))
        #expect(viewModel.progress(of: second) == WishProgress(completedCount: 1, totalCount: 1))
        #expect(viewModel.progress(of: empty) == WishProgress(completedCount: 0, totalCount: 0))

        let before = [wish] + others
        wish.completedDate = nil
        let updated = HomeViewModel(bookClient: books, wishClient: makeWishClient([before, [wish] + others]))
        await updated.observe()
        #expect(updated.progress(of: first) == WishProgress(completedCount: 0, totalCount: 2))
    }

    @Test func 本だけ届いたときはまだ表示しない() async throws {
        let viewModel = HomeViewModel(bookClient: makeClient([[try makeBook("本")]]), wishClient: makeWishClient([]))
        await viewModel.observe()
        #expect(viewModel.phase == .loading)
    }

    @Test(.timeLimit(.minutes(5))) func Wishの読み込みに失敗してもメッセージを出す() async throws {
        let viewModel = HomeViewModel(
            bookClient: .preview([try makeBook("本")]), // 終わらない購読
            wishClient: makeWishClient([], error: .storage)
        )
        await viewModel.observe()
        #expect(viewModel.phase == .failed(message: DomainError.storage.localizedDescription))
    }

    @Test func ゴミ箱の本と共有の本は並べない() async throws {
        let personal = try makeBook("個人の本")
        let trashed = try makeBook("ゴミ箱の本", deletedAt: .now)
        let shared = try makeBook("共有の本", type: .shared)
        let viewModel = HomeViewModel(bookClient: makeClient([[personal, trashed, shared]]), wishClient: makeWishClient([[]]))

        await viewModel.observe()

        #expect(viewModel.phase == .loaded)
        #expect(viewModel.personalBooks == [personal])
    }

    @Test func 本が増えると並びも変わる() async throws {
        let first = try makeBook("1冊目")
        let second = try makeBook("2冊目")
        let viewModel = HomeViewModel(bookClient: makeClient([[], [first], [first, second]]), wishClient: makeWishClient([[]]))

        await viewModel.observe()

        #expect(viewModel.personalBooks == [first, second])
    }

    @Test func 失敗するとメッセージを出しやり直せる() async {
        let viewModel = HomeViewModel(bookClient: makeClient([], error: .storage), wishClient: makeWishClient([[]]))

        await viewModel.observe()
        #expect(viewModel.phase == .failed(message: DomainError.storage.localizedDescription))

        let attempt = viewModel.attempt
        viewModel.retry()
        #expect(viewModel.phase == .loading)
        #expect(viewModel.attempt != attempt)
    }

    @Test func ゴミ箱に入れると本棚から消え閉じる途中の本は引ける() async throws {
        let now = Date(timeIntervalSince1970: 100 * 86_400)
        let book = try makeBook("本")
        let expired = try makeBook("期限切れ", deletedAt: Date(timeIntervalSince1970: 0))
        let updates = AsyncThrowingStream.makeStream(of: [WishBook].self)
        var client = makeClient([])
        client.observe = { updates.stream }
        client.save = { updates.continuation.yield([$0, expired]) }
        let viewModel = HomeViewModel(bookClient: client, wishClient: makeWishClient([[]]), now: { now })
        updates.continuation.yield([book, expired])
        let observation = Task { await viewModel.observe() }
        while viewModel.phase == .loading { await Task.yield() }
        #expect(viewModel.personalBooks == [book])
        #expect(viewModel.trashedBookCount == 0)

        await viewModel.moveToTrash(book)
        while !viewModel.personalBooks.isEmpty { await Task.yield() }
        #expect(viewModel.trashedBookCount == 1)
        #expect(viewModel.book(id: book.id)?.deletedAt == now)
        #expect(viewModel.actionError == nil)
        updates.continuation.finish()
        await observation.value
    }

    @Test func ゴミ箱に入れられないと理由を出す() async throws {
        var client = makeClient([])
        client.save = { _ in throw DomainError.storage }
        let viewModel = HomeViewModel(bookClient: client, wishClient: makeWishClient([]))
        await viewModel.moveToTrash(try makeBook("本"))
        #expect(viewModel.actionError == .trash(DomainError.storage))
        await viewModel.setArchived(true, try makeBook("本"))
        #expect(viewModel.actionError == .archive(DomainError.storage, isArchived: true))
    }

    @Test func アーカイブした本は本棚に並べず数だけ出す() async throws {
        let shelved = try makeBook("本棚")
        var archived = try makeBook("アーカイブ")
        archived.archivedAt = .now
        var trashed = try makeBook("アーカイブしてからゴミ箱", deletedAt: .now)
        trashed.archivedAt = .now
        let viewModel = HomeViewModel(
            bookClient: makeClient([[shelved, archived, trashed]]), wishClient: makeWishClient([[]])
        )
        await viewModel.observe()
        #expect(viewModel.personalBooks == [shelved])
        #expect(viewModel.archivedBookCount == 1)
        #expect(viewModel.trashedBookCount == 1)
        #expect(viewModel.book(id: archived.id) == archived)
    }
}
