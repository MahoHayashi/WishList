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
            categoryClient: CategoryClient(observe: { _ in stream([]) }, save: { _ in }, delete: { _ in }),
            memoryClient: MemoryClient(observeAll: { stream([]) }, observe: { _ in stream([]) }, save: { _ in })
        )
        #expect(viewModel.phase == .loading)
        await viewModel.observe()

        #expect(viewModel.phase == .loaded)
        let card = try #require(viewModel.currentCard)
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
            categoryClient: preview.categoryClient,
            memoryClient: preview.memoryClient
        )
        await viewModel.observe()
        #expect(viewModel.phase == .failed(message: DomainError.storage.localizedDescription))
        viewModel.retry()
        #expect(viewModel.phase == .loading)
        #expect(viewModel.attempt == 1)
    }

    // MARK: - 変更

    /// 保存と購読を本物の保存処理で行う。
    private func makeSavedViewModel(cardCount: Int) async throws -> (
        viewModel: BingoViewModel, dependencies: AppDependencies, wishes: [Wish], cards: [BingoCard]
    ) {
        let dependencies = AppDependencies(
            repository: await .make(container: try LocalStore.makeContainer(at: .inMemory)),
            photoStore: PhotoStore(folder: .temporaryDirectory),
            calendarFilterClient: .preview
        )
        let book = try WishBook(
            id: UUID(), title: "本", type: .personal, themeColor: .sage, decoration: .plain, period: nil,
            createdAt: .now, updatedAt: .now
        )
        try await dependencies.bookClient.save(book)
        let wishes = try (0..<2).map {
            try Wish(id: UUID(), bookID: book.id, title: "Wish\($0)", sortIndex: $0, createdAt: .now, updatedAt: .now)
        }
        for wish in wishes { try await dependencies.wishClient.save(wish) }
        var cards: [BingoCard] = []
        for index in 0..<cardCount {
            var card = BingoCard(
                id: UUID(), bookID: book.id, size: .three, prefersFreeCenter: false,
                createdAt: Date(timeIntervalSince1970: Double(index))
            )
            try card.place(wishes[0].id, at: 0)
            try await dependencies.bingoClient.save(card)
            cards.append(card)
        }
        let viewModel = BingoViewModel(
            bookID: book.id,
            bingoClient: dependencies.bingoClient,
            wishClient: dependencies.wishClient,
            categoryClient: dependencies.categoryClient,
            memoryClient: dependencies.memoryClient,
            timeZone: .gmt,
            now: { Date(timeIntervalSince1970: 0) }
        )
        return (viewModel, dependencies, wishes, cards)
    }

    /// 購読しながら操作し、条件を満たすまで待つ。
    private func wait(until condition: () -> Bool) async throws {
        while !condition() { try await Task.sleep(for: .milliseconds(5)) }
    }

    @Test(.timeLimit(.minutes(1))) func マスのWishを変えて外せる() async throws {
        let (viewModel, _, wishes, cards) = try await makeSavedViewModel(cardCount: 1)
        let observation = Task { await viewModel.observe() }
        defer { observation.cancel() }
        try await wait { viewModel.phase == .loaded }

        await viewModel.place(wishes[1].id, at: 0, cardID: cards[0].id)
        try await wait { viewModel.currentCard?.wishIDs[0] == wishes[1].id }
        await viewModel.place(wishes[0].id, at: 3, cardID: cards[0].id)
        try await wait { viewModel.currentCard?.placedCount == 2 }
        await viewModel.place(nil, at: 0, cardID: cards[0].id)
        try await wait { viewModel.currentCard?.placedWishIDs == [wishes[0].id] }

        // 同じWishは2回置けない。
        await viewModel.place(wishes[0].id, at: 1, cardID: cards[0].id)
        #expect(viewModel.errorMessage == ValidationError.wishAlreadyInBingo.message)
    }

    @Test(.timeLimit(.minutes(1))) func Bingoから達成にして取り消せる() async throws {
        let (viewModel, dependencies, wishes, _) = try await makeSavedViewModel(cardCount: 1)
        let observation = Task { await viewModel.observe() }
        defer { observation.cancel() }
        try await wait { viewModel.phase == .loaded }

        await viewModel.toggleCompletion(wishID: wishes[0].id)
        try await wait { viewModel.wish(id: wishes[0].id)?.isCompleted == true }
        #expect(viewModel.completionCount == 1)
        #expect(viewModel.result(of: try #require(viewModel.currentCard)).progress.completedCount == 1)
        // WishListが読むのと同じ場所に保存される。
        var saved = dependencies.wishClient.observeAll().makeAsyncIterator()
        #expect(try await saved.next()?.first?.completedDate == LocalDate(year: 1970, month: 1, day: 1))

        await viewModel.toggleCompletion(wishID: wishes[0].id)
        try await wait { viewModel.wish(id: wishes[0].id)?.isCompleted == false }
        #expect(viewModel.completionCount == 1)
    }

    @Test(.timeLimit(.minutes(1))) func 作ったBingoのページを開き削除すると前のページになる() async throws {
        let (viewModel, dependencies, wishes, cards) = try await makeSavedViewModel(cardCount: 2)
        let observation = Task { await viewModel.observe() }
        defer { observation.cancel() }
        try await wait { viewModel.phase == .loaded }
        #expect(viewModel.currentPage == 0)
        viewModel.goToPage(5)
        #expect(viewModel.currentPage == 1)
        viewModel.goToPage(-1)
        #expect(viewModel.currentPage == 0)

        let new = BingoCard(id: UUID(), bookID: cards[0].bookID, size: .five, prefersFreeCenter: true, createdAt: .now)
        viewModel.reveal(cardID: new.id)
        try await dependencies.bingoClient.save(new)
        try await wait { viewModel.cards.count == 3 }
        #expect(viewModel.currentPage == 2)

        await viewModel.delete(cardID: new.id)
        try await wait { viewModel.cards.count == 2 }
        #expect(viewModel.currentCard?.id == cards[1].id)
        for card in cards { await viewModel.delete(cardID: card.id) }
        try await wait { viewModel.cards.isEmpty }
        #expect(viewModel.currentPage == 0)
        #expect(viewModel.currentCard == nil)
        #expect(viewModel.wishes.map(\.id) == wishes.map(\.id))
    }
}
