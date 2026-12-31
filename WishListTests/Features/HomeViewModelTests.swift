import Foundation
import Testing
@testable import WishList

@MainActor
struct HomeViewModelTests {
    private func makeBook(_ title: String, type: BookType = .personal) throws -> WishBook {
        try WishBook(
            id: UUID(),
            title: title,
            type: type,
            themeColor: .sage,
            decoration: .plain,
            period: nil,
            createdAt: Date(timeIntervalSince1970: 0),
            updatedAt: Date(timeIntervalSince1970: 0)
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

        let viewModel = HomeViewModel(bookClient: books, wishClient: makeWishClient([[wish] + others]), sortPreferenceClient: .inMemory())
        await viewModel.observe()
        #expect(viewModel.progress(of: first) == WishProgress(completedCount: 1, totalCount: 2))
        #expect(viewModel.progress(of: second) == WishProgress(completedCount: 1, totalCount: 1))
        #expect(viewModel.progress(of: empty) == WishProgress(completedCount: 0, totalCount: 0))

        let before = [wish] + others
        wish.completedDate = nil
        let updated = HomeViewModel(bookClient: books, wishClient: makeWishClient([before, [wish] + others]), sortPreferenceClient: .inMemory())
        await updated.observe()
        #expect(updated.progress(of: first) == WishProgress(completedCount: 0, totalCount: 2))
    }

    @Test func 本だけ届いたときはまだ表示しない() async throws {
        let viewModel = HomeViewModel(bookClient: makeClient([[try makeBook("本")]]), wishClient: makeWishClient([]), sortPreferenceClient: .inMemory())
        await viewModel.observe()
        #expect(viewModel.phase == .loading)
    }

    @Test(.timeLimit(.minutes(5))) func Wishの読み込みに失敗してもメッセージを出す() async throws {
        let viewModel = HomeViewModel(
            bookClient: .preview([try makeBook("本")]), // 終わらない購読
            wishClient: makeWishClient([], error: .storage),
            sortPreferenceClient: .inMemory()
        )
        await viewModel.observe()
        #expect(viewModel.phase == .failed(message: DomainError.storage.localizedDescription))
    }

    @Test func 共有の本は並べない() async throws {
        let personal = try makeBook("個人の本")
        let shared = try makeBook("共有の本", type: .shared)
        let viewModel = HomeViewModel(bookClient: makeClient([[personal, shared]]), wishClient: makeWishClient([[]]), sortPreferenceClient: .inMemory())

        await viewModel.observe()

        #expect(viewModel.phase == .loaded)
        #expect(viewModel.personalBooks == [personal])
    }

    @Test func 本が増えると並びも変わる() async throws {
        let first = try makeBook("1冊目")
        let second = try makeBook("2冊目")
        let viewModel = HomeViewModel(bookClient: makeClient([[], [first], [first, second]]), wishClient: makeWishClient([[]]), sortPreferenceClient: .inMemory())

        await viewModel.observe()

        #expect(viewModel.personalBooks == [first, second])
    }

    @Test func 失敗するとメッセージを出しやり直せる() async {
        let viewModel = HomeViewModel(bookClient: makeClient([], error: .storage), wishClient: makeWishClient([[]]), sortPreferenceClient: .inMemory())

        await viewModel.observe()
        #expect(viewModel.phase == .failed(message: DomainError.storage.localizedDescription))

        let attempt = viewModel.attempt
        viewModel.retry()
        #expect(viewModel.phase == .loading)
        #expect(viewModel.attempt != attempt)
    }

    @Test func 削除すると本棚から消える() async throws {
        let book = try makeBook("消す本")
        let other = try makeBook("残す本")
        let updates = AsyncThrowingStream.makeStream(of: [WishBook].self)
        var client = makeClient([])
        client.observe = { updates.stream }
        client.delete = { id in updates.continuation.yield([book, other].filter { $0.id != id }) }
        let viewModel = HomeViewModel(bookClient: client, wishClient: makeWishClient([[]]), sortPreferenceClient: .inMemory())
        updates.continuation.yield([book, other])
        let observation = Task { await viewModel.observe() }
        while viewModel.phase == .loading { await Task.yield() }
        #expect(viewModel.personalBooks == [book, other])

        await viewModel.delete(book)
        while viewModel.personalBooks.count == 2 { await Task.yield() }
        #expect(viewModel.personalBooks == [other])
        #expect(viewModel.book(id: book.id) == nil)
        #expect(viewModel.deleteErrorMessage == nil)
        updates.continuation.finish()
        await observation.value
    }

    @Test func 削除できないと理由を出す() async throws {
        var client = makeClient([])
        client.delete = { _ in throw DomainError.storage }
        let viewModel = HomeViewModel(bookClient: client, wishClient: makeWishClient([]), sortPreferenceClient: .inMemory())
        await viewModel.delete(try makeBook("本"))
        #expect(viewModel.deleteErrorMessage == DomainError.storage.localizedDescription)
    }

    @Test func 並び順を選ぶと本棚が並び替わり次に開いたときも残る() async throws {
        let first = try makeBook("B")
        let second = try makeBook("A")
        let preferences = SortPreferenceClient.inMemory()
        let viewModel = HomeViewModel(
            bookClient: makeClient([[first, second]]), wishClient: makeWishClient([[]]), sortPreferenceClient: preferences
        )
        await viewModel.observe()
        #expect(viewModel.personalBooks == [first, second])

        viewModel.setSortOrder(.title)
        #expect(viewModel.personalBooks == [second, first])

        viewModel.reorder([second, first])
        viewModel.setSortOrder(.manual)
        let reopened = HomeViewModel(
            bookClient: makeClient([[first, second]]), wishClient: makeWishClient([[]]), sortPreferenceClient: preferences
        )
        await reopened.observe()
        #expect(reopened.sortOrder == .manual)
        #expect(reopened.personalBooks == [second, first])
    }

    @Test func 最近開いた順は本棚に戻ったときに変わる() async throws {
        let books = [try makeBook("1冊目"), try makeBook("2冊目")]
        let preferences = SortPreferenceClient.inMemory()
        let viewModel = HomeViewModel(
            bookClient: makeClient([books]), wishClient: makeWishClient([[]]), sortPreferenceClient: preferences,
            now: { Date(timeIntervalSince1970: 100) }
        )
        await viewModel.observe()
        viewModel.setSortOrder(.lastOpened)
        viewModel.markOpened(bookID: books[1].id)
        #expect(viewModel.personalBooks == books)
        viewModel.reloadPreference()
        #expect(viewModel.personalBooks == books.reversed())
    }

    @Test func 本を削除すると並び替えの設定も消える() async throws {
        let book = try makeBook("本")
        let preferences = SortPreferenceClient.inMemory(SortPreference(
            openedAt: [book.id: .now], manualBookIDs: [book.id], wishOrders: [book.id: .category]
        ))
        let viewModel = HomeViewModel(
            bookClient: makeClient([[book]]), wishClient: makeWishClient([[]]), sortPreferenceClient: preferences
        )
        await viewModel.delete(book)
        #expect(preferences.load() == SortPreference())
    }
}
