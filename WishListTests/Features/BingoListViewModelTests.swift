import Foundation
import Testing
@testable import WishList

@MainActor
struct BingoListViewModelTests {
    private nonisolated func stream<Value: Sendable>(_ value: Value) -> AsyncThrowingStream<Value, any Error> {
        AsyncThrowingStream { $0.yield(value); $0.finish() }
    }

    private func makeBook(_ title: String, type: BookType = .personal, deletedAt: Date? = nil) throws -> WishBook {
        try WishBook(
            id: UUID(), title: title, type: type, themeColor: .sage, decoration: .plain, period: nil,
            createdAt: .now, updatedAt: .now, deletedAt: deletedAt
        )
    }

    private func makeViewModel(books: [WishBook], cards: [BingoCard], wishes: [Wish]) -> BingoListViewModel {
        BingoListViewModel(
            bookClient: BookClient(
                observe: { stream(books) }, save: { _ in }, delete: { _ in }, deleteExpired: { _ in }
            ),
            bingoClient: BingoClient(
                observeAll: { stream(cards) }, observe: { _ in stream([]) }, save: { _ in }, delete: { _ in }
            ),
            wishClient: WishClient(
                observeAll: { stream(wishes) }, observe: { _ in stream([]) }, save: { _ in }, delete: { _ in }
            )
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

    @Test func ゴミ箱の本とアーカイブした本と共有の本のBingoは並べない() async throws {
        let trashed = try makeBook("ゴミ箱の本", deletedAt: .now)
        let shared = try makeBook("共有の本", type: .shared)
        var archived = try makeBook("アーカイブ")
        archived.archivedAt = .now
        let cards = [trashed, archived, shared].map { BingoCard.sample(size: .three, bookID: $0.id).card }
        let viewModel = makeViewModel(books: [trashed, archived, shared], cards: cards, wishes: [])
        await viewModel.observe()
        #expect(viewModel.phase == .loaded)
        #expect(viewModel.items.isEmpty)
        // 閉じる途中の画面のために、ゴミ箱に入れた本も引ける。
        #expect(viewModel.book(id: trashed.id) == trashed)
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
            bingoClient: BingoClient(
                observeAll: { AsyncThrowingStream { $0.finish(throwing: DomainError.storage) } },
                observe: { _ in AsyncThrowingStream { $0.finish() } },
                save: { _ in }, delete: { _ in }
            ),
            wishClient: preview.wishClient
        )
        await viewModel.observe()
        #expect(viewModel.phase == .failed(message: DomainError.storage.localizedDescription))
        viewModel.retry()
        #expect(viewModel.phase == .loading)
        #expect(viewModel.attempt == 1)
    }

    @Test func ゴミ箱に入れられないとメッセージを出す() async throws {
        let preview = AppDependencies.preview()
        let viewModel = BingoListViewModel(
            bookClient: BookClient(
                observe: preview.bookClient.observe, save: { _ in throw DomainError.storage },
                delete: { _ in }, deleteExpired: { _ in }
            ),
            bingoClient: preview.bingoClient,
            wishClient: preview.wishClient
        )
        await viewModel.moveToTrash(try makeBook("本"))
        #expect(viewModel.actionError == .trash(DomainError.storage))
    }
}
