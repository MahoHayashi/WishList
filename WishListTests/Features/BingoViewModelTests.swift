import Foundation
import Testing
@testable import WishList

@MainActor
struct BingoViewModelTests {
    private nonisolated func stream<Value: Sendable>(_ value: Value) -> AsyncThrowingStream<Value, any Error> {
        AsyncThrowingStream { $0.yield(value); $0.finish() }
    }

    @Test func Wishから達成とラインを求め置いてあるWishの写真だけを読む() async throws {
        let bookID = UUID()
        let sample = BingoCard.sample(size: .three, bookID: bookID)
        let extra = try Wish(
            id: UUID(), bookID: bookID, title: "置いていないWish", completedDate: LocalDate(year: 2026, month: 12, day: 6),
            sortIndex: 99, createdAt: .now, updatedAt: .now
        )
        var memories: [WishMemory] = []
        for wish in [sample.wishes[0], extra] {
            var memory = WishMemory(for: wish)
            try memory.add(.sample())
            memories.append(memory)
        }
        let preview = AppDependencies.preview()
        let viewModel = BingoViewModel(
            bookID: bookID,
            bingoClient: BingoClient(
                observeAll: { stream([]) }, observe: { _ in stream([sample.card]) }, save: { _ in }, delete: { _ in }
            ),
            wishClient: WishClient(
                observeAll: { stream([]) }, observe: { _ in stream(sample.wishes + [extra]) }, save: { _ in }, delete: { _ in }
            ),
            categoryClient: CategoryClient(observe: { _ in stream([]) }, save: { _ in }, delete: { _ in }),
            memoryClient: MemoryClient(observeAll: { stream([]) }, observe: { [memories] _ in stream(memories) }, save: { _ in }),
            photoClient: preview.photoClient
        )
        #expect(viewModel.phase == .loading)
        await viewModel.observe()

        #expect(viewModel.phase == .loaded)
        let card = try #require(viewModel.card)
        #expect(viewModel.result(of: card).lines == [.row(0)])
        #expect(viewModel.title(of: sample.wishes[0].id) == sample.wishes[0].title)
        #expect(viewModel.photo(of: sample.wishes[0].id) != nil)
        #expect(viewModel.photo(of: extra.id) == nil)
    }

    @Test(.timeLimit(.minutes(1))) func 失敗するとメッセージを出しやり直せる() async {
        let preview = AppDependencies.preview()
        let viewModel = BingoViewModel(
            bookID: UUID(),
            bingoClient: BingoClient(
                observeAll: { AsyncThrowingStream { $0.finish() } },
                observe: { _ in AsyncThrowingStream { $0.finish(throwing: DomainError.storage) } },
                save: { _ in }, delete: { _ in }
            ),
            wishClient: preview.wishClient,
            categoryClient: preview.categoryClient,
            memoryClient: preview.memoryClient,
            photoClient: preview.photoClient
        )
        await viewModel.observe()
        #expect(viewModel.phase == .failed(message: DomainError.storage.localizedDescription))
        viewModel.retry()
        #expect(viewModel.phase == .loading)
        #expect(viewModel.attempt == 1)
    }
}
