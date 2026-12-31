import Foundation
import Testing
@testable import WishList

@MainActor
struct WishListViewModelTests {
    private let bookID = UUID()

    private func makeWishes(_ count: Int, category: WishList.Category? = nil, completed: Int = 0, firstIndex: Int = 0) throws -> [Wish] {
        try (0..<count).map { index in
            try Wish(
                id: UUID(),
                bookID: bookID,
                title: "Wish\(index)",
                categoryID: category?.id,
                completedDate: index < completed ? LocalDate(year: 2026, month: 12, day: 6) : nil,
                sortIndex: firstIndex + index,
                createdAt: Date(timeIntervalSince1970: 0),
                updatedAt: Date(timeIntervalSince1970: 0)
            )
        }
    }

    /// 渡した内容を順に流し、最後に終わる。
    private nonisolated func stream<Value: Sendable>(_ values: [Value], error: DomainError? = nil) -> AsyncThrowingStream<Value, any Error> {
        AsyncThrowingStream { continuation in
            values.forEach { continuation.yield($0) }
            continuation.finish(throwing: error)
        }
    }

    private func makeViewModel(
        wishes: [[Wish]],
        categories: [[WishList.Category]] = [[]],
        error: DomainError? = nil
    ) -> WishListViewModel {
        var wishClient = WishClient.preview([])
        wishClient.observe = { _ in stream(wishes, error: error) }
        return WishListViewModel(
            bookID: bookID,
            wishClient: wishClient,
            categoryClient: CategoryClient(observeAll: { AsyncThrowingStream { $0.finish() } }, observe: { _ in stream(categories) }, save: { _ in }, delete: { _ in }), memoryClient: MemoryClient(observeAll: { AsyncThrowingStream { $0.finish() } }, observe: { _ in stream([[]]) }, save: { _ in }), photoClient: .preview, sortPreferenceClient: .inMemory()
        )
    }

    @Test(arguments: [(0, 1), (1, 1), (6, 1), (7, 2), (12, 2), (13, 3)])
    func 件数に合わせてページに分ける(count: Int, pages: Int) async throws {
        let wishes = try makeWishes(count)
        let viewModel = makeViewModel(wishes: [wishes])
        await viewModel.observe()

        #expect(viewModel.phase == .loaded)
        #expect(viewModel.pages.count == pages)
        #expect(viewModel.pages.flatMap(\.self) == wishes)
    }

    @Test func ページは最初と最後で止まる() async throws {
        let viewModel = makeViewModel(wishes: [try makeWishes(13)])
        await viewModel.observe()

        viewModel.goToPage(-1)
        #expect(viewModel.currentPage == 0)
        viewModel.goToPage(1)
        #expect(viewModel.currentPage == 1)
        viewModel.goToPage(99)
        #expect(viewModel.currentPage == 2)
    }

    @Test func カテゴリで絞り込むと最初のページに戻り進捗は本全体のまま() async throws {
        let categories = try WishList.Category.presets(for: bookID)
        let travel = try makeWishes(8, category: categories[0], completed: 2)
        let food = try makeWishes(3, category: categories[1], firstIndex: travel.count)
        let viewModel = makeViewModel(wishes: [travel + food], categories: [categories])
        await viewModel.observe()
        viewModel.goToPage(1)

        viewModel.select(categoryID: categories[1].id)
        #expect(viewModel.pages == [food])
        #expect(viewModel.currentPage == 0)
        #expect(viewModel.progress == WishProgress(completedCount: 2, totalCount: 11))

        viewModel.select(categoryID: categories[2].id)
        #expect(viewModel.pages == [[]])

        viewModel.select(categoryID: nil)
        #expect(viewModel.pages.flatMap(\.self) == travel + food)
    }

    @Test func Wishが減ってページがなくなると最後のページになる() async throws {
        let (updates, continuation) = AsyncThrowingStream.makeStream(of: [Wish].self)
        var wishClient = WishClient.preview([])
        wishClient.observe = { _ in updates }
        let viewModel = WishListViewModel(bookID: bookID, wishClient: wishClient, categoryClient: CategoryClient(observeAll: { AsyncThrowingStream { $0.finish() } }, observe: { _ in stream([[]]) }, save: { _ in }, delete: { _ in }), memoryClient: MemoryClient(observeAll: { AsyncThrowingStream { $0.finish() } }, observe: { _ in stream([[]]) }, save: { _ in }), photoClient: .preview, sortPreferenceClient: .inMemory())
        let wishes = try makeWishes(13)
        let observation = Task { await viewModel.observe() }
        continuation.yield(wishes)
        while viewModel.phase == .loading { await Task.yield() }
        viewModel.goToPage(2)
        #expect(viewModel.currentPage == 2)

        continuation.yield(Array(wishes.prefix(6)))
        continuation.finish()
        await observation.value
        #expect(viewModel.pages.count == 1)
        #expect(viewModel.currentPage == 0)
    }

    @Test func 一ページの件数が変わっても見ていたWishのページにとどまる() async throws {
        let wishes = try makeWishes(24)
        let viewModel = makeViewModel(wishes: [wishes])
        await viewModel.observe()
        viewModel.goToPage(2) // 13件目から

        viewModel.setPageSize(8)
        #expect(viewModel.pages.count == 3)
        #expect(viewModel.pages[viewModel.currentPage].contains(wishes[12]))

        viewModel.setPageSize(0) // 画面がとても低いとき
        #expect(viewModel.pages.count == 24)
    }

    @Test func 絞り込んでいたカテゴリがなくなるとすべてに戻る() async throws {
        let categories = try WishList.Category.presets(for: bookID)
        let (updates, continuation) = AsyncThrowingStream.makeStream(of: [WishList.Category].self)
        var wishClient = WishClient.preview([])
        wishClient.observe = { _ in stream([[]]) }
        let viewModel = WishListViewModel(bookID: bookID, wishClient: wishClient, categoryClient: CategoryClient(observeAll: { AsyncThrowingStream { $0.finish() } }, observe: { _ in updates }, save: { _ in }, delete: { _ in }), memoryClient: MemoryClient(observeAll: { AsyncThrowingStream { $0.finish() } }, observe: { _ in stream([[]]) }, save: { _ in }), photoClient: .preview, sortPreferenceClient: .inMemory())
        let observation = Task { await viewModel.observe() }
        continuation.yield(categories)
        while viewModel.phase == .loading { await Task.yield() }
        viewModel.select(categoryID: categories[0].id)

        continuation.yield(Array(categories.dropFirst()))
        continuation.finish()
        await observation.value
        #expect(viewModel.selectedCategoryID == nil)
    }

    @Test(.timeLimit(.minutes(5))) func 失敗するとメッセージを出しやり直せる() async {
        let viewModel = makeViewModel(wishes: [], error: .storage)
        await viewModel.observe()
        #expect(viewModel.phase == .failed(message: DomainError.storage.localizedDescription))

        let attempt = viewModel.attempt
        viewModel.retry()
        #expect(viewModel.phase == .loading)
        #expect(viewModel.attempt != attempt)
    }

    @Test func 追加したWishのページを開き絞り込みで隠れるときはすべてに戻す() async throws {
        let categories = try WishList.Category.presets(for: bookID)
        let wishes = try makeWishes(13, category: categories[0])
        let viewModel = makeViewModel(wishes: [wishes], categories: [categories])
        await viewModel.observe()

        viewModel.select(categoryID: categories[0].id)
        viewModel.reveal(wishID: wishes[12].id)
        #expect(viewModel.selectedCategoryID == categories[0].id)
        #expect(viewModel.currentPage == 2)

        viewModel.select(categoryID: categories[1].id)
        viewModel.reveal(wishID: wishes[7].id)
        #expect(viewModel.selectedCategoryID == nil)
        #expect(viewModel.currentPage == 1)
    }

    @Test func 追加したWishが後から届いてもそのページを開く() async throws {
        let wishes = try makeWishes(7)
        let viewModel = makeViewModel(wishes: [Array(wishes.prefix(6)), wishes])
        viewModel.reveal(wishID: wishes[6].id)
        await viewModel.observe()
        #expect(viewModel.currentPage == 1)
        #expect(viewModel.nextWishSortIndex == 7)
        #expect(viewModel.nextCategorySortIndex == 0)
    }

    @Test func 達成を押すと今日の日付が付きもう一度押すと消える() async throws {
        let wish = try #require(try makeWishes(1).first)
        let saved = AsyncStream.makeStream(of: Wish.self)
        let updates = AsyncThrowingStream<[Wish], any Error>.makeStream()
        updates.continuation.yield([wish])
        var client = WishClient.preview([])
        client.observe = { _ in updates.stream }
        client.save = {
            saved.continuation.yield($0)
            updates.continuation.yield([$0])
        }
        // 日本時間では2026年12月31日0時。
        let now = Date(timeIntervalSince1970: 1_798_642_800)
        let viewModel = WishListViewModel(
            bookID: bookID,
            wishClient: client,
            categoryClient: .preview([]),
            memoryClient: .preview([]),
            photoClient: .preview, sortPreferenceClient: .inMemory(),
            timeZone: try #require(TimeZone(identifier: "Asia/Tokyo")),
            now: { now }
        )
        let observing = Task { await viewModel.observe() }
        defer { observing.cancel() }
        while viewModel.phase != .loaded { await Task.yield() }

        await viewModel.toggleCompletion(wishID: wish.id)
        while viewModel.progress.completedCount == 0 { await Task.yield() }
        #expect(viewModel.celebration == 1)
        await viewModel.toggleCompletion(wishID: wish.id)
        // 取り消したら、お祝いも消す。
        #expect(viewModel.celebration == nil)
        saved.continuation.finish()

        var results: [Wish] = []
        for await value in saved.stream { results.append(value) }
        #expect(results.map { $0.completedDate?.string } == ["2026-12-31", nil])
        #expect(results.allSatisfy { $0.updatedAt == now && $0.title == wish.title })
    }

    @Test func 達成を保存できないと理由を出し元のままにする() async throws {
        let wishes = try makeWishes(1)
        var client = WishClient.preview(wishes)
        client.observe = { _ in stream([wishes]) }
        client.save = { _ in throw DomainError.storage }
        let viewModel = WishListViewModel(
            bookID: bookID,
            wishClient: client,
            categoryClient: CategoryClient(observeAll: { AsyncThrowingStream { $0.finish() } }, observe: { _ in stream([[]]) }, save: { _ in }, delete: { _ in }), memoryClient: MemoryClient(observeAll: { AsyncThrowingStream { $0.finish() } }, observe: { _ in stream([[]]) }, save: { _ in }), photoClient: .preview, sortPreferenceClient: .inMemory()
        )
        await viewModel.observe()
        await viewModel.toggleCompletion(wishID: wishes[0].id)
        #expect(viewModel.completionErrorMessage == DomainError.storage.localizedDescription)
        #expect(viewModel.progress.completedCount == 0)
        #expect(viewModel.celebration == nil)
    }

    @Test func 全部達成したときだけお祝いを出す() async throws {
        let categories = try WishList.Category.presets(for: bookID)
        var wishes = try makeWishes(3, category: categories[0], completed: 1)
        wishes[1].categoryID = categories[1].id
        let viewModel = makeViewModel(wishes: [wishes], categories: [categories])
        await viewModel.observe()

        // 絞り込んだ中では全部でも、本全体で残っていれば出さない。
        viewModel.select(categoryID: categories[1].id)
        await viewModel.toggleCompletion(wishID: wishes[1].id)
        #expect(viewModel.completionCount == 1)
        #expect(viewModel.celebration == nil)
    }

    @Test func もう一度全部達成すると新しいお祝いだけが残る() async throws {
        let wishes = try makeWishes(2, completed: 1)
        let viewModel = makeViewModel(wishes: [wishes])
        await viewModel.observe()
        await viewModel.toggleCompletion(wishID: wishes[1].id)
        let first = try #require(viewModel.celebration)
        await viewModel.toggleCompletion(wishID: wishes[1].id)
        let second = try #require(viewModel.celebration)
        #expect(first != second)

        viewModel.finishCelebration(first)
        #expect(viewModel.celebration == second)
        viewModel.finishCelebration(second)
        #expect(viewModel.celebration == nil)
    }

    @Test func 達成済みのWishの行にだけ代表の写真を出す() async throws {
        let wishes = try makeWishes(2, completed: 1)
        let memories = try wishes.map { wish in
            var memory = WishMemory(for: wish)
            try memory.add(.sample())
            return memory
        }
        var wishClient = WishClient.preview([])
        wishClient.observe = { _ in stream([wishes]) }
        let viewModel = WishListViewModel(
            bookID: bookID,
            wishClient: wishClient,
            categoryClient: CategoryClient(observeAll: { AsyncThrowingStream { $0.finish() } }, observe: { _ in stream([[]]) }, save: { _ in }, delete: { _ in }),
            memoryClient: MemoryClient(observeAll: { AsyncThrowingStream { $0.finish() } }, observe: { _ in stream([memories]) }, save: { _ in }),
            photoClient: .preview, sortPreferenceClient: .inMemory()
        )
        await viewModel.observe()
        #expect(viewModel.memory(of: wishes[0]) == memories[0])
        #expect(viewModel.rowPhoto(of: wishes[0]) != nil)
        #expect(viewModel.rowPhoto(of: wishes[1]) == nil)
    }

    @Test func カテゴリごとのWishの数と移動先の名前が分かる() async throws {
        var categories = try WishList.Category.presets(for: bookID)
        let wishes = try makeWishes(3, category: categories[0])
        let viewModel = makeViewModel(wishes: [wishes], categories: [categories])
        #expect(viewModel.otherCategoryName == "Other")
        await viewModel.observe()
        #expect(viewModel.wishCount(in: categories[0]) == 3)
        #expect(viewModel.wishCount(in: categories[1]) == 0)

        try categories[7].rename(to: "その他")
        let renamed = makeViewModel(wishes: [wishes], categories: [categories])
        await renamed.observe()
        #expect(renamed.otherCategoryName == "その他")
    }

    @Test func 並び順は最初のページから並び替わり本ごとに残る() async throws {
        let wishes = try makeWishes(8, completed: 7)
        var wishClient = WishClient.preview([])
        wishClient.observe = { _ in stream([wishes]) }
        let preferences = SortPreferenceClient.inMemory()
        func make(_ id: UUID) -> WishListViewModel {
            WishListViewModel(
                bookID: id, wishClient: wishClient,
                categoryClient: CategoryClient(observeAll: { stream([[]]) }, observe: { _ in stream([[]]) }, save: { _ in }, delete: { _ in }),
                memoryClient: MemoryClient(observeAll: { stream([[]]) }, observe: { _ in stream([[]]) }, save: { _ in }),
                photoClient: .preview, sortPreferenceClient: preferences
            )
        }
        let viewModel = make(bookID)
        await viewModel.observe()
        viewModel.goToPage(1)
        viewModel.setSortOrder(.incompleteFirst)
        #expect(viewModel.currentPage == 0)
        #expect(viewModel.pages[0].first == wishes[7])
        #expect(make(bookID).sortOrder == .incompleteFirst)
        #expect(make(UUID()).sortOrder == .created)
    }
}
