import Foundation
import Testing
@testable import WishList

@MainActor
struct BingoListViewModelTests {
    /// カテゴリを読めない本のid。
    private nonisolated static let unreadableBookID = UUID()

    private var categoryClient: CategoryClient {
        var client = AppDependencies.preview().categoryClient
        client.observe = { bookID in
            AsyncThrowingStream {
                if bookID == Self.unreadableBookID {
                    $0.finish(throwing: DomainError.storage)
                } else {
                    $0.yield((try? WishList.Category.presets(for: bookID)) ?? []) // 終わらない購読
                }
            }
        }
        return client
    }

    private nonisolated func stream<Value: Sendable>(_ value: Value) -> AsyncThrowingStream<Value, any Error> {
        AsyncThrowingStream { $0.yield(value); $0.finish() }
    }

    private func makeBook(_ title: String, type: BookType = .personal) throws -> WishBook {
        try WishBook(
            id: UUID(), title: title, type: type, themeColor: .sage, decoration: .plain, period: nil,
            createdAt: .now, updatedAt: .now
        )
    }

    private func makeViewModel(books: [WishBook], cards: [BingoCard], wishes: [Wish], sortPreferenceClient: SortPreferenceClient = .inMemory()) -> BingoListViewModel {
        BingoListViewModel(
            bookClient: BookClient(
                observe: { stream(books) }, save: { _ in }, delete: { _ in }
            ),
            categoryClient: categoryClient,
            bingoClient: BingoClient(
                observeAll: { stream(cards) }, observe: { _ in stream([]) }, save: { _ in }, delete: { _ in }
            ),
            wishClient: WishClient(
                observeAll: { stream(wishes) }, observe: { _ in stream([]) }, save: { _ in }, reorder: { _, _ in }, delete: { _ in }
            ),
            sortPreferenceClient: sortPreferenceClient
        )
    }

    @Test func 本棚の順に並べ同じ本の何枚目かを数える() async throws {
        let first = try makeBook("1冊目")
        let second = try makeBook("2冊目")
        let empty = try makeBook("Bingoのない本")
        // Bingoは作った順に届くので、本の順とは限らない。
        let samples = [second, first, second].map { BingoCard.sample(size: .three, bookID: $0.id) }
        let viewModel = makeViewModel(
            books: [first, empty, second], cards: samples.map(\.card), wishes: samples.flatMap(\.wishes)
        )
        #expect(viewModel.phase == .loading)
        await viewModel.observe()

        #expect(viewModel.phase == .loaded)
        #expect(viewModel.items.map(\.id) == [samples[1], samples[0], samples[2]].map(\.card.id))
        #expect(viewModel.items.map(\.number) == [1, 1, 2])
        #expect(viewModel.items.map(\.result.lines) == Array(repeating: [.row(0)], count: 3))
        #expect(viewModel.items.allSatisfy { !$0.isComplete })
    }

    @Test func 共有の本のBingoは並べない() async throws {
        let shared = try makeBook("共有の本", type: .shared)
        let cards = [shared].map { BingoCard.sample(size: .three, bookID: $0.id).card }
        let viewModel = makeViewModel(books: [shared], cards: cards, wishes: [])
        await viewModel.observe()
        #expect(viewModel.phase == .loaded)
        #expect(viewModel.items.isEmpty)
    }

    @Test func 選んだ本のWishとカテゴリで作成画面を開く() async throws {
        let first = try makeBook("1冊目")
        let second = try makeBook("2冊目")
        let shared = try makeBook("共有の本", type: .shared)
        let samples = [first, second].map { BingoCard.sample(size: .three, bookID: $0.id) }
        let viewModel = makeViewModel(books: [first, shared, second], cards: [], wishes: samples.flatMap(\.wishes))
        await viewModel.observe()
        #expect(viewModel.creatableBooks == [first, second])
        #expect(viewModel.wishCount(of: second) == samples[1].wishes.count)
        #expect(viewModel.wishCount(of: shared) == 0)

        await viewModel.startCreation(in: second)
        let creation = try #require(viewModel.creation)
        #expect(creation.book == second)
        #expect(creation.wishes == samples[1].wishes)
        #expect(!creation.categories.isEmpty)
        #expect(creation.categories.allSatisfy { $0.bookID == second.id })
        #expect(viewModel.creationErrorMessage == nil)
    }

    @Test func カテゴリを読めないと作成画面を開かずメッセージを出す() async throws {
        let book = try WishBook(
            id: Self.unreadableBookID, title: "本", type: .personal, themeColor: .sage, decoration: .plain, period: nil,
            createdAt: .now, updatedAt: .now
        )
        let viewModel = makeViewModel(books: [book], cards: [], wishes: [])
        await viewModel.observe()
        await viewModel.startCreation(in: book)
        #expect(viewModel.creation == nil)
        #expect(viewModel.creationErrorMessage == DomainError.storage.localizedDescription)
    }

    @Test func FREEを除く全部のマスを達成すると完成になる() async throws {
        let book = try makeBook("本")
        var card = BingoCard(id: UUID(), bookID: book.id, size: .three, prefersFreeCenter: true, createdAt: .now)
        let wishes = try (0..<8).map {
            try Wish(
                id: UUID(), bookID: book.id, title: "Wish\($0)", completedDate: LocalDate(year: 2026, month: 12, day: 6),
                sortIndex: $0, createdAt: .now, updatedAt: .now
            )
        }
        for (position, wish) in zip([0, 1, 2, 3, 5, 6, 7, 8], wishes) { try card.place(wish.id, at: position) }
        let viewModel = makeViewModel(books: [book], cards: [card], wishes: wishes)
        await viewModel.observe()
        let item = try #require(viewModel.items.first)
        #expect(item.isComplete)
        #expect(item.result.lines.count == 8)
    }

    @Test(.timeLimit(.minutes(5))) func 失敗するとメッセージを出しやり直せる() async {
        let preview = AppDependencies.preview() // 終わらない購読
        let viewModel = BingoListViewModel(
            bookClient: preview.bookClient,
            categoryClient: preview.categoryClient,
            bingoClient: BingoClient(
                observeAll: { AsyncThrowingStream { $0.finish(throwing: DomainError.storage) } },
                observe: { _ in AsyncThrowingStream { $0.finish() } },
                save: { _ in }, delete: { _ in }
            ),
            wishClient: preview.wishClient,
            sortPreferenceClient: .inMemory()
        )
        await viewModel.observe()
        #expect(viewModel.phase == .failed(message: DomainError.storage.localizedDescription))
        viewModel.retry()
        #expect(viewModel.phase == .loading)
        #expect(viewModel.attempt == 1)
    }

    @Test func 本を削除できないとメッセージを出す() async throws {
        let preview = AppDependencies.preview()
        let viewModel = BingoListViewModel(
            bookClient: BookClient(
                observe: preview.bookClient.observe, save: { _ in },
                delete: { _ in throw DomainError.storage }
            ),
            categoryClient: preview.categoryClient,
            bingoClient: preview.bingoClient,
            wishClient: preview.wishClient,
            sortPreferenceClient: .inMemory()
        )
        await viewModel.delete(try makeBook("本"))
        #expect(viewModel.deleteErrorMessage == DomainError.storage.localizedDescription)
    }

    @Test func 本棚で選んだ並び順に合わせる() async throws {
        let books = [try makeBook("B"), try makeBook("A")]
        let samples = books.map { BingoCard.sample(size: .three, bookID: $0.id) }
        let preferences = SortPreferenceClient.inMemory()
        let viewModel = makeViewModel(
            books: books, cards: samples.map(\.card), wishes: samples.flatMap(\.wishes), sortPreferenceClient: preferences
        )
        await viewModel.observe()
        #expect(viewModel.items.map(\.book.title) == ["B", "A"])
        preferences.update { $0.bookOrder = .title }
        viewModel.reloadPreference()
        #expect(viewModel.items.map(\.book.title) == ["A", "B"])
        #expect(viewModel.creatableBooks.map(\.title) == ["A", "B"])
    }
}
