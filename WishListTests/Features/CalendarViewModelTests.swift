import Foundation
import Testing
@testable import WishList

@MainActor
struct CalendarViewModelTests {
    /// 日本時間では2026年12月31日0時。
    private let now = Date(timeIntervalSince1970: 1_798_642_800)

    private func makeBook(deletedAt: Date? = nil) throws -> WishBook {
        try WishBook(
            id: UUID(), title: "本", type: .personal, themeColor: .sage, decoration: .plain, period: nil,
            createdAt: now, updatedAt: now, deletedAt: deletedAt
        )
    }

    private func makeWish(in book: WishBook, planned: String? = nil, completed: String? = nil) throws -> Wish {
        try Wish(
            id: UUID(), bookID: book.id, title: "Wish",
            plannedDate: planned.flatMap(LocalDate.init(string:)),
            completedDate: completed.flatMap(LocalDate.init(string:)),
            sortIndex: 0, createdAt: now, updatedAt: now
        )
    }

    private nonisolated func stream<Value: Sendable>(_ value: Value, error: DomainError? = nil) -> AsyncThrowingStream<Value, any Error> {
        AsyncThrowingStream {
            $0.yield(value)
            $0.finish(throwing: error)
        }
    }

    private func makeViewModel(
        books: [WishBook] = [],
        wishes: [Wish] = [],
        categories: [WishList.Category] = [],
        memories: [WishMemory] = [],
        error: DomainError? = nil
    ) throws -> CalendarViewModel {
        var bookClient = BookClient.preview([])
        bookClient.observe = { stream(books, error: error) }
        var wishClient = WishClient.preview([])
        wishClient.observeAll = { stream(wishes) }
        var memoryClient = MemoryClient.preview([])
        memoryClient.observeAll = { stream(memories) }
        return CalendarViewModel(
            bookClient: bookClient,
            wishClient: wishClient,
            categoryClient: .preview(categories),
            memoryClient: memoryClient,
            timeZone: try #require(TimeZone(identifier: "Asia/Tokyo")),
            now: now
        )
    }

    @Test func 今日を選んで始まり月を移ると1日か今日を選ぶ() throws {
        let viewModel = try makeViewModel()
        #expect(viewModel.selectedDate.string == "2026-12-31")
        #expect(viewModel.month.string == "2026-12")

        viewModel.moveMonth(by: 1)
        #expect(viewModel.month.string == "2027-01")
        #expect(viewModel.selectedDate.string == "2027-01-01")
        viewModel.moveMonth(by: -1)
        #expect(viewModel.selectedDate.string == "2026-12-31")
    }

    @Test func 日付が変わると今日を進め選んだほかの日はそのままにする() throws {
        let viewModel = try makeViewModel()
        viewModel.refreshToday(now: now.addingTimeInterval(86_400))
        #expect(viewModel.today.string == "2027-01-01")
        #expect(viewModel.selectedDate == viewModel.today)
        #expect(viewModel.month.string == "2027-01")

        let other = try #require(LocalDate(string: "2027-01-19"))
        viewModel.select(other)
        viewModel.refreshToday(now: now.addingTimeInterval(86_400 * 2))
        #expect(viewModel.today.string == "2027-01-02")
        #expect(viewModel.selectedDate == other)
    }

    @Test func ゴミ箱の本を除いて予定と写真を出す() async throws {
        let book = try makeBook()
        let trashed = try makeBook(deletedAt: now)
        let planned = try makeWish(in: book, planned: "2026-12-31")
        let completed = try makeWish(in: book, completed: "2026-12-06")
        let hidden = try makeWish(in: trashed, planned: "2026-12-31")
        var memory = WishMemory(for: completed)
        try memory.add(.sample())
        let viewModel = try makeViewModel(books: [book, trashed], wishes: [planned, completed, hidden], memories: [memory])
        await viewModel.observe()

        #expect(viewModel.phase == .loaded)
        #expect(viewModel.selectedEvents.map(\.wish) == [planned])
        #expect(viewModel.photo(on: viewModel.selectedDate) == nil)
        let date = try #require(LocalDate(string: "2026-12-06"))
        #expect(viewModel.photo(on: date) == memory.photos.first)
        viewModel.select(date)
        #expect(viewModel.selectedEvents.map(\.kind) == [.completed])
    }

    @Test func 開くとその本のカテゴリを渡す() async throws {
        let book = try makeBook()
        let wish = try makeWish(in: book, planned: "2026-12-31")
        let categories = try WishList.Category.presets(for: book.id)
        let viewModel = try makeViewModel(books: [book], wishes: [wish], categories: categories)
        await viewModel.open(wish)
        #expect(viewModel.opened?.id == wish.id)
        #expect(viewModel.opened?.categories == categories)
    }

    @Test func 読み込みに失敗すると理由を出す() async throws {
        let viewModel = try makeViewModel(error: .storage)
        await viewModel.observe()
        #expect(viewModel.phase == .failed(message: DomainError.storage.localizedDescription))
    }
}
