import Foundation
import Testing
@testable import WishList

@MainActor
struct TrashViewModelTests {
    private let now = Date(timeIntervalSince1970: 100 * 86_400)

    private func makeBook(_ title: String, daysInTrash: Double?) throws -> WishBook {
        try WishBook(
            id: UUID(), title: title, type: .personal, themeColor: .sage, decoration: .plain, period: nil,
            createdAt: Date(timeIntervalSince1970: 0), updatedAt: Date(timeIntervalSince1970: 0),
            deletedAt: daysInTrash.map { now.addingTimeInterval(-$0 * 86_400) }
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

    @Test func 元に戻せる本だけを新しく入れた順に出す() async throws {
        let older = try makeBook("古い", daysInTrash: 29)
        let newer = try makeBook("新しい", daysInTrash: 1)
        let books = [older, newer, try makeBook("期限切れ", daysInTrash: 30), try makeBook("本棚", daysInTrash: nil)]
        let viewModel = TrashViewModel(bookClient: makeClient(books), now: { [now] in now })
        await viewModel.observe()
        #expect(viewModel.phase == .loaded)
        #expect(viewModel.books == [newer, older])
        #expect(viewModel.books.map(viewModel.remainingDays) == [29, 1])
    }

    @Test func 元に戻すとゴミ箱から出し期限切れは戻さない() async throws {
        let saved = AsyncStream.makeStream(of: WishBook.self)
        var client = makeClient([])
        client.save = { saved.continuation.yield($0) }
        let viewModel = TrashViewModel(bookClient: client, now: { [now] in now })
        let book = try makeBook("本", daysInTrash: 3)
        await viewModel.restore(book)
        #expect(viewModel.errorMessage == nil)
        await viewModel.restore(try makeBook("期限切れ", daysInTrash: 30))
        #expect(viewModel.errorMessage == DomainError.notFound.localizedDescription)
        saved.continuation.finish()

        var expected = book
        expected.deletedAt = nil
        expected.updatedAt = now
        var results: [WishBook] = []
        for await value in saved.stream { results.append(value) }
        #expect(results == [expected])
    }

    @Test func 失敗すると理由を出す() async throws {
        var client = makeClient([], error: .storage)
        client.delete = { _ in throw DomainError.storage }
        let viewModel = TrashViewModel(bookClient: client, now: { [now] in now })
        await viewModel.delete(try makeBook("本", daysInTrash: 1))
        #expect(viewModel.errorMessage == DomainError.storage.localizedDescription)
        #expect(viewModel.processingIDs.isEmpty)

        await viewModel.observe()
        #expect(viewModel.phase == .failed(message: DomainError.storage.localizedDescription))
    }
}
