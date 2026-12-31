import Foundation
import Testing
@testable import WishList

@MainActor
struct ArchivedBooksViewModelTests {
    private func makeBook(_ title: String, archivedAt: TimeInterval?, deletedAt: Date? = nil) throws -> WishBook {
        try WishBook(
            id: UUID(), title: title, type: .personal, themeColor: .sage, decoration: .plain, period: nil,
            createdAt: Date(timeIntervalSince1970: 0), updatedAt: Date(timeIntervalSince1970: 0),
            deletedAt: deletedAt, archivedAt: archivedAt.map(Date.init(timeIntervalSince1970:))
        )
    }

    private func makeClient(_ books: [WishBook], error: DomainError? = nil) -> BookClient {
        var client = BookClient.preview([])
        client.observe = {
            AsyncThrowingStream {
                $0.yield(books)
                $0.finish(throwing: error)
            }
        }
        return client
    }

    @Test func 新しくアーカイブした順に出しゴミ箱の本は除く() async throws {
        let older = try makeBook("古い", archivedAt: 10)
        let newer = try makeBook("新しい", archivedAt: 86_400)
        let shelved = try makeBook("本棚", archivedAt: nil)
        let trashed = try makeBook("ゴミ箱", archivedAt: 30, deletedAt: .now)
        let viewModel = ArchivedBooksViewModel(
            bookClient: makeClient([older, newer, shelved, trashed]), timeZone: .gmt
        )
        #expect(viewModel.phase == .loading)
        await viewModel.observe()
        #expect(viewModel.phase == .loaded)
        #expect(viewModel.books == [newer, older])
        #expect(viewModel.archivedDate(of: newer) == LocalDate(year: 1970, month: 1, day: 2))
        // 閉じる途中の画面のために、本棚に戻した本も引ける。
        #expect(viewModel.book(id: shelved.id) == shelved)
    }

    @Test func 本棚に戻すとアーカイブだけを外して保存する() async throws {
        let saved = AsyncStream.makeStream(of: WishBook.self)
        var client = makeClient([])
        client.save = { saved.continuation.yield($0) }
        let viewModel = ArchivedBooksViewModel(bookClient: client)
        let book = try makeBook("本", archivedAt: 10)
        await viewModel.setArchived(false, book)
        saved.continuation.finish()
        var expected = book
        expected.archivedAt = nil
        var results: [WishBook] = []
        for await value in saved.stream { results.append(value) }
        #expect(results == [expected])
        #expect(viewModel.actionError == nil)
    }

    @Test func 失敗すると理由を出す() async throws {
        var client = makeClient([], error: .storage)
        client.save = { _ in throw DomainError.storage }
        let viewModel = ArchivedBooksViewModel(bookClient: client)
        await viewModel.setArchived(false, try makeBook("本", archivedAt: 10))
        #expect(viewModel.actionError == .archive(DomainError.storage, isArchived: false))
        await viewModel.observe()
        #expect(viewModel.phase == .failed(message: DomainError.storage.localizedDescription))
        viewModel.retry()
        #expect(viewModel.phase == .loading)
    }
}
