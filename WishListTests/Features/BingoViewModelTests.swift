import Foundation
import Testing
@testable import WishList

@MainActor
struct BingoViewModelTests {
    private nonisolated func stream<Value: Sendable>(_ value: Value) -> AsyncThrowingStream<Value, any Error> {
        AsyncThrowingStream { $0.yield(value); $0.finish() }
    }

    @Test func Wishから達成とラインを求める() async throws {
        let bookID = UUID()
        let sample = BingoCard.sample(size: .three, bookID: bookID)
        let viewModel = BingoViewModel(
            bookID: bookID,
            bingoClient: BingoClient(
                observeAll: { stream([]) }, observe: { _ in stream([sample.card]) }, save: { _ in }, delete: { _ in }
            ),
            wishClient: WishClient(
                observeAll: { stream([]) }, observe: { _ in stream(sample.wishes) }, save: { _ in }, delete: { _ in }
            ),
            categoryClient: CategoryClient(observe: { _ in stream([]) }, save: { _ in }, delete: { _ in })
        )
        #expect(viewModel.phase == .loading)
        await viewModel.observe()

        #expect(viewModel.phase == .loaded)
        let card = try #require(viewModel.card)
        #expect(viewModel.result(of: card).lines == [.row(0)])
        #expect(viewModel.title(of: sample.wishes[0].id) == sample.wishes[0].title)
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
            categoryClient: preview.categoryClient
        )
        await viewModel.observe()
        #expect(viewModel.phase == .failed(message: DomainError.storage.localizedDescription))
        viewModel.retry()
        #expect(viewModel.phase == .loading)
        #expect(viewModel.attempt == 1)
    }
}
