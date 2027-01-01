import Foundation
import Testing
@testable import WishList

@MainActor
struct CalendarViewModelTests {
    /// 日本時間では2026年12月31日0時。
    private let now = Date(timeIntervalSince1970: 1_798_642_800)

    private func makeBook() throws -> WishBook {
        try WishBook(
            id: UUID(), title: "本", type: .personal, themeColor: .sage, decoration: .plain, period: nil,
            createdAt: now, updatedAt: now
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
        filterClient: CalendarFilterClient = .preview,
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
            filterClient: filterClient,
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

    @Test func 予定と写真を出す() async throws {
        let book = try makeBook()
        let planned = try makeWish(in: book, planned: "2026-12-31")
        let completed = try makeWish(in: book, completed: "2026-12-06")
        var memory = WishMemory(for: completed)
        try memory.add(.sample())
        let viewModel = try makeViewModel(books: [book], wishes: [planned, completed], memories: [memory])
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

    @Test func 本と種類の絞り込みが同時に効き次に開いたときも残る() async throws {
        let suiteName = "CalendarViewModelTests.\(UUID().uuidString)"
        defer { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }
        let client = CalendarFilterClient.local(suiteName: suiteName)
        let (book, other) = (try makeBook(), try makeBook())
        let wish = try makeWish(in: book, planned: "2026-12-31")
        let otherWish = try makeWish(in: other, planned: "2026-12-31")
        let completed = try makeWish(in: book, completed: "2026-12-31")
        let wishes = [wish, otherWish, completed]

        let viewModel = try makeViewModel(books: [book, other], wishes: wishes, filterClient: client)
        await viewModel.observe()
        #expect(viewModel.selectedEvents.count == 3)
        #expect(!viewModel.hidesSelectedEvents)
        viewModel.select(bookID: book.id)
        #expect(viewModel.selectedEvents.map(\.wish) == [wish, completed])
        viewModel.setVisible(false, kind: .planned)
        #expect(viewModel.selectedEvents.map(\.wish) == [completed])
        #expect(viewModel.hidesSelectedEvents)

        let reopened = try makeViewModel(books: [book, other], wishes: wishes, filterClient: client)
        await reopened.observe()
        #expect(reopened.filter == viewModel.filter)
        #expect(reopened.selectedEvents.map(\.wish) == [completed])
        reopened.setVisible(true, kind: .planned)
        reopened.select(bookID: nil)
        #expect(client.load() == CalendarFilter())
    }

    @Test func 絞り込んだ本が削除されるとすべての本に戻る() async throws {
        let deleted = try makeBook()
        let book = try makeBook()
        var client = CalendarFilterClient.preview
        client.load = { [id = deleted.id] in CalendarFilter(bookID: id) }
        let viewModel = try makeViewModel(
            books: [book], wishes: [makeWish(in: book, planned: "2026-12-31")], filterClient: client
        )
        await viewModel.observe()
        #expect(viewModel.selectedBookID == nil)
        #expect(viewModel.selectedEvents.count == 1)
    }

    @Test func 追加する本は1冊のときか絞り込んでいるときだけ選んでおく() async throws {
        let (book, other) = (try makeBook(), try makeBook())
        let single = try makeViewModel(books: [book])
        await single.observe()
        single.startAdding()
        #expect(single.adding?.bookID == book.id)

        let viewModel = try makeViewModel(books: [book, other], wishes: [makeWish(in: other)])
        await viewModel.observe()
        viewModel.startAdding()
        #expect(viewModel.adding?.bookID == nil)
        #expect(viewModel.adding?.date == viewModel.selectedDate)
        viewModel.select(bookID: other.id)
        viewModel.startAdding()
        #expect(viewModel.adding?.bookID == other.id)
        #expect(viewModel.nextWishSortIndex(in: other.id) == 1)
        #expect(viewModel.nextWishSortIndex(in: book.id) == 0)
    }

    @Test func 追加したWishが見えるように絞り込みを外して日を移る() async throws {
        let (book, other) = (try makeBook(), try makeBook())
        let viewModel = try makeViewModel(books: [book, other])
        await viewModel.observe()
        viewModel.select(bookID: book.id)
        viewModel.setVisible(false, kind: .due)
        viewModel.setVisible(false, kind: .completed)
        let date = try #require(LocalDate(string: "2027-02-14"))

        viewModel.reveal(bookID: other.id, kind: .none, date: date)
        #expect(viewModel.selectedDate.string == "2026-12-31")
        #expect(viewModel.selectedBookID == book.id)

        viewModel.reveal(bookID: other.id, kind: .due, date: date)
        #expect(viewModel.selectedDate == date)
        #expect(viewModel.month == date.yearMonth)
        #expect(viewModel.filter == CalendarFilter(hiddenKinds: [.completed]))

        // 押された通知の日を開くときは、知らせたWishが隠れる絞り込みだけを外す。
        viewModel.select(bookID: book.id)
        viewModel.setVisible(false, kind: .due)
        viewModel.setVisible(false, kind: .planned)
        let notified = try #require(LocalDate(string: "2027-04-01"))
        viewModel.showNotified(notified)
        #expect(viewModel.selectedDate == notified)
        #expect(viewModel.month == notified.yearMonth)
        #expect(viewModel.filter == CalendarFilter(hiddenKinds: [.completed]))
    }
}

@MainActor
struct CalendarWishAddViewModelTests {
    private actor Saved {
        private(set) var wishes: [Wish] = []
        func append(_ wish: Wish) { wishes.append(wish) }
    }

    @Test func 選んだ本の最後に予定日を付けて保存する() async throws {
        let books = WishBook.samples
        let (first, second) = (try #require(books.first), try #require(books.dropFirst().first))
        let date = try #require(LocalDate(string: "2027-02-14"))
        let saved = Saved()
        var wishClient = WishClient.preview([])
        wishClient.save = { await saved.append($0) }
        var categoryClient = CategoryClient.preview([])
        categoryClient.observe = { bookID in
            AsyncThrowingStream {
                do { $0.yield(try WishList.Category.presets(for: bookID)) } catch { $0.finish(throwing: error) }
                $0.finish()
            }
        }
        let viewModel = CalendarWishAddViewModel(
            books: books, bookID: nil, date: date,
            nextSortIndex: { $0 == second.id ? 7 : 3 },
            wishClient: wishClient, categoryClient: categoryClient
        )
        viewModel.form.title = "海を見る"
        #expect(!viewModel.form.canSave)
        #expect(await viewModel.form.save() == nil)

        // 本を変えると、前の本のカテゴリは外れること。
        viewModel.select(bookID: first.id)
        await viewModel.observeCategories()
        viewModel.form.toggleCategory(try #require(viewModel.categories.first?.id))
        viewModel.select(bookID: second.id)
        #expect(viewModel.categories.isEmpty)
        #expect(viewModel.form.categoryID == nil)
        await viewModel.observeCategories()
        let category = try #require(viewModel.categories.first)
        #expect(category.bookID == second.id)
        viewModel.form.toggleCategory(category.id)

        #expect(await viewModel.form.save() != nil)
        let wish = try #require(await saved.wishes.first)
        #expect(await saved.wishes.count == 1)
        #expect(wish.bookID == second.id)
        #expect(wish.categoryID == category.id)
        #expect(wish.plannedDate == date)
        #expect(wish.dueDate == nil)
        #expect(wish.sortIndex == 7)
    }
}
