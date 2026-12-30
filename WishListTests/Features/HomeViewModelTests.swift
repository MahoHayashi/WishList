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
        BookClient(
            observe: {
                AsyncThrowingStream { continuation in
                    snapshots.forEach { continuation.yield($0) }
                    continuation.finish(throwing: error)
                }
            },
            save: { _ in }
        )
    }

    @Test func ゴミ箱の本と共有の本は並べない() async throws {
        let personal = try makeBook("個人の本")
        let trashed = try makeBook("ゴミ箱の本", deletedAt: .now)
        let shared = try makeBook("共有の本", type: .shared)
        let viewModel = HomeViewModel(bookClient: makeClient([[personal, trashed, shared]]))

        await viewModel.observe()

        #expect(viewModel.phase == .loaded)
        #expect(viewModel.personalBooks == [personal])
    }

    @Test func 本が増えると並びも変わる() async throws {
        let first = try makeBook("1冊目")
        let second = try makeBook("2冊目")
        let viewModel = HomeViewModel(bookClient: makeClient([[], [first], [first, second]]))

        await viewModel.observe()

        #expect(viewModel.personalBooks == [first, second])
    }

    @Test func 失敗するとメッセージを出しやり直せる() async {
        let viewModel = HomeViewModel(bookClient: makeClient([], error: .storage))

        await viewModel.observe()
        #expect(viewModel.phase == .failed(message: DomainError.storage.localizedDescription))

        let attempt = viewModel.attempt
        viewModel.retry()
        #expect(viewModel.phase == .loading)
        #expect(viewModel.attempt != attempt)
    }
}
