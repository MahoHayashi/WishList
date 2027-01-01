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
                observeAll: { stream([]) }, observe: { _ in stream(sample.wishes) }, save: { _ in }, reorder: { _, _ in }, delete: { _ in }
            ),
            categoryClient: CategoryClient(observeAll: { AsyncThrowingStream { $0.finish() } }, observe: { _ in stream([]) }, save: { _ in }, delete: { _ in })
        )
        #expect(viewModel.phase == .loading)
        await viewModel.observe()

        #expect(viewModel.phase == .loaded)
        let card = try #require(viewModel.currentCard)
        #expect(viewModel.result(of: card).lines == [.row(0)])
        #expect(viewModel.title(of: sample.wishes[0].id) == sample.wishes[0].title)
    }

    @Test(.timeLimit(.minutes(5))) func 失敗するとメッセージを出しやり直せる() async {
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

    // MARK: - 変更

    /// 保存と購読を本物の保存処理で行う。
    private func makeSavedViewModel(cardCount: Int) async throws -> (
        viewModel: BingoViewModel, dependencies: AppDependencies, wishes: [Wish], cards: [BingoCard]
    ) {
        let dependencies = AppDependencies(
            repository: await .make(container: try LocalStore.makeContainer(at: .inMemory)),
            photoStore: PhotoStore(folder: .temporaryDirectory),
            calendarFilterClient: .preview,
            sortPreferenceClient: .inMemory(),
            profileClient: .inMemory(),
            reminderClient: .preview(),
            reminderSettingsClient: .inMemory()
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
            timeZone: .gmt,
            now: { Date(timeIntervalSince1970: 0) }
        )
        return (viewModel, dependencies, wishes, cards)
    }

    /// 購読しながら操作し、条件を満たすまで待つ。
    private func wait(until condition: () -> Bool) async throws {
        while !condition() { try await Task.sleep(for: .milliseconds(5)) }
    }

    @Test(.timeLimit(.minutes(5))) func マスのWishを変えて外せる() async throws {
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

    @Test(.timeLimit(.minutes(5))) func Bingoから達成にして取り消せる() async throws {
        let (viewModel, dependencies, wishes, cards) = try await makeSavedViewModel(cardCount: 1)
        let observation = Task { await viewModel.observe() }
        defer { observation.cancel() }
        try await wait { viewModel.phase == .loaded }

        await viewModel.toggleCompletion(wishID: wishes[0].id, cardID: cards[0].id)
        try await wait { viewModel.wish(id: wishes[0].id)?.isCompleted == true }
        #expect(viewModel.completionCount == 1)
        #expect(viewModel.result(of: try #require(viewModel.currentCard)).progress.completedCount == 1)
        // WishListが読むのと同じ場所に保存される。
        var saved = dependencies.wishClient.observeAll().makeAsyncIterator()
        #expect(try await saved.next()?.first?.completedDate == LocalDate(year: 1970, month: 1, day: 1))

        await viewModel.toggleCompletion(wishID: wishes[0].id, cardID: cards[0].id)
        try await wait { viewModel.wish(id: wishes[0].id)?.isCompleted == false }
        #expect(viewModel.completionCount == 1)
    }

    @Test(.timeLimit(.minutes(5))) func 作ったBingoのページを開き削除すると前のページになる() async throws {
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

    // MARK: - お祝い

    /// 中央がFREEの3×3。2行目の左にWish0(未達成)、右にWish1(達成済み)があり、Wish0を達成するとそろう。
    ///
    /// 保存した内容は流さない。届く前でも、正しく数えられることを確かめる。
    private func makeCelebrationViewModel(
        wishCount: Int = 3, completed: Set<Int> = [1], leavesLeftEmpty: Bool = false
    ) async throws -> (viewModel: BingoViewModel, card: BingoCard, wishes: [Wish]) {
        let bookID = UUID()
        let date = LocalDate(year: 2026, month: 12, day: 6)
        let wishes = try (0..<wishCount).map {
            try Wish(
                id: UUID(), bookID: bookID, title: "Wish\($0)", completedDate: completed.contains($0) ? date : nil,
                sortIndex: $0, createdAt: .now, updatedAt: .now
            )
        }
        var card = BingoCard(id: UUID(), bookID: bookID, size: .three, prefersFreeCenter: true, createdAt: .now)
        if !leavesLeftEmpty { try card.place(wishes[0].id, at: 3) }
        try card.place(wishes[1].id, at: 5)
        let saved = card
        let viewModel = BingoViewModel(
            bookID: bookID,
            bingoClient: BingoClient(
                observeAll: { stream([]) }, observe: { _ in stream([saved]) }, save: { _ in }, delete: { _ in }
            ),
            wishClient: WishClient(
                observeAll: { stream([]) }, observe: { _ in stream(wishes) }, save: { _ in }, reorder: { _, _ in }, delete: { _ in }
            ),
            categoryClient: CategoryClient(observeAll: { AsyncThrowingStream { $0.finish() } }, observe: { _ in stream([]) }, save: { _ in }, delete: { _ in })
        )
        await viewModel.observe()
        return (viewModel, card, wishes)
    }

    @Test func 新しいラインがそろうとお祝いしそろわなければしない() async throws {
        let (viewModel, card, wishes) = try await makeCelebrationViewModel()
        await viewModel.toggleCompletion(wishID: wishes[0].id, cardID: card.id)
        let celebration = try #require(viewModel.celebration)
        #expect(celebration.kind == .bingo(cardID: card.id, lineCount: 1))

        viewModel.finishCelebration(id: celebration.id + 1)
        #expect(viewModel.celebration == celebration)
        viewModel.finishCelebration(id: celebration.id)
        #expect(viewModel.celebration == nil)

        // もう一度そろったときも出す。
        await viewModel.toggleCompletion(wishID: wishes[0].id, cardID: card.id)
        #expect(viewModel.celebration?.id == celebration.id + 1)
        // 達成を取り消したときは出さず、出ているものは片付ける。
        await viewModel.toggleCompletion(wishID: wishes[1].id, cardID: card.id)
        #expect(viewModel.celebration == nil)
        // このBingoに置いていないWishではそろわない。
        await viewModel.toggleCompletion(wishID: wishes[2].id, cardID: card.id)
        #expect(viewModel.celebration == nil)
    }

    @Test func 本のWishを全部達成したらBINGOは出さない() async throws {
        let (viewModel, card, wishes) = try await makeCelebrationViewModel(wishCount: 2)
        await viewModel.toggleCompletion(wishID: wishes[0].id, cardID: card.id)
        #expect(viewModel.celebration?.kind == .allWishes)
    }

    @Test func 達成済みのWishを置いてそろったときもお祝いする() async throws {
        let (viewModel, card, wishes) = try await makeCelebrationViewModel(completed: [0, 1], leavesLeftEmpty: true)
        await viewModel.place(wishes[0].id, at: 0, cardID: card.id)
        #expect(viewModel.celebration == nil)
        await viewModel.place(wishes[0].id, at: 3, cardID: card.id)
        #expect(viewModel.celebration?.kind == .bingo(cardID: card.id, lineCount: 1))
    }
}
