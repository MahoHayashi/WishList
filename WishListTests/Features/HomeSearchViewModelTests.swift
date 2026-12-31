import Foundation
import Testing
@testable import WishList

@MainActor
struct HomeSearchViewModelTests {
    @Test(.timeLimit(.minutes(5))) func 探したWishのカテゴリと写真を出す() async throws {
        let book = try #require(WishBook.samples.first)
        let categories = try WishList.Category.presets(for: book.id)
        let wishes = Array(Wish.detailSamples(for: book, categories: categories).prefix(3))
        let photo = WishPhoto.sample()
        let memory = WishMemory(wishID: wishes[0].id, bookID: book.id, photos: [photo])
        let dependencies = AppDependencies.preview(books: [book], wishes: wishes, categories: categories, memories: [memory])
        let viewModel = HomeSearchViewModel(
            wishClient: dependencies.wishClient, categoryClient: dependencies.categoryClient,
            memoryClient: dependencies.memoryClient, photoClient: dependencies.photoClient
        )
        viewModel.query = "  "
        #expect(!viewModel.isSearching)
        viewModel.query = "travel"
        #expect(viewModel.isSearching)

        let observation = Task { await viewModel.observe() }
        while viewModel.phase == .loading { await Task.yield() }
        #expect(viewModel.sections(in: [book]).map(\.wishes) == [[wishes[0]]])
        #expect(viewModel.category(of: wishes[0])?.preset == .travel)
        #expect(viewModel.memory(of: wishes[0]) == memory)
        #expect(viewModel.rowPhoto(of: wishes[0]) == nil)
        await viewModel.loadRowPhoto(of: wishes[0])
        #expect(viewModel.rowPhoto(of: wishes[0]) != nil)
        observation.cancel()
        await observation.value
    }

    @Test func 読み込みに失敗すると理由を出しやり直せる() async {
        let dependencies = AppDependencies.preview()
        var wishClient = dependencies.wishClient
        wishClient.observeAll = { AsyncThrowingStream { $0.finish(throwing: DomainError.storage) } }
        let viewModel = HomeSearchViewModel(
            wishClient: wishClient, categoryClient: dependencies.categoryClient,
            memoryClient: dependencies.memoryClient, photoClient: dependencies.photoClient
        )
        await viewModel.observe()
        #expect(viewModel.phase == .failed(message: DomainError.storage.localizedDescription))
        viewModel.retry()
        #expect(viewModel.phase == .loading)
        #expect(viewModel.attempt == 1)
    }
}
