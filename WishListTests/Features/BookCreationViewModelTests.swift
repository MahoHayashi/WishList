import Foundation
import Testing
@testable import WishList

@MainActor
struct BookCreationViewModelTests {
    private let id = UUID()
    /// 日本時間では2026年12月31日、協定世界時では12月30日。
    private let now = Date(timeIntervalSince1970: 1_798_642_800)

    private func makeViewModel(save: @escaping @Sendable (WishBook) async throws -> Void = { _ in }) throws -> BookCreationViewModel {
        var bookClient = BookClient.preview([])
        bookClient.save = save
        return BookCreationViewModel(
            bookClient: bookClient,
            timeZone: try #require(TimeZone(identifier: "Asia/Tokyo")),
            now: { [now] in now },
            makeID: { [id] in id }
        )
    }

    @Test func 期間の初期値は今月から12か月間() throws {
        let viewModel = try makeViewModel()
        #expect(viewModel.periodStart.string == "2026-12")
        #expect(viewModel.periodEnd.string == "2027-11")
        #expect(viewModel.hasPeriod)
    }

    @Test(arguments: ["", "  ", "\n　"])
    func タイトルが空だと保存できない(title: String) async throws {
        let viewModel = try makeViewModel(save: { _ in Issue.record("保存してはいけない") })
        viewModel.title = title
        #expect(!viewModel.canSave)
        #expect(await viewModel.save() == nil)
    }

    @Test func 終了が開始より前だと保存できない() throws {
        let viewModel = try makeViewModel()
        viewModel.title = "本"
        viewModel.periodEnd = viewModel.periodStart
        #expect(viewModel.canSave)

        viewModel.periodEnd = viewModel.periodStart.adding(months: -1)
        #expect(!viewModel.canSave)
        #expect(viewModel.periodErrorMessage == ValidationError.periodEndsBeforeStart.message)

        viewModel.hasPeriod = false
        #expect(viewModel.canSave)
        #expect(viewModel.periodErrorMessage == nil)
    }

    @Test func 入力した内容で個人の本を保存する() async throws {
        let (saved, continuation) = AsyncStream.makeStream(of: WishBook.self)
        let viewModel = try makeViewModel(save: { continuation.yield($0) })
        viewModel.title = " 2027年に叶えたいこと "
        viewModel.themeColor = .camel
        viewModel.decoration = .garland

        #expect(await viewModel.save() == id)
        continuation.finish()

        var books: [WishBook] = []
        for await book in saved { books.append(book) }
        let expected = try WishBook(
            id: id,
            title: "2027年に叶えたいこと",
            type: .personal,
            themeColor: .camel,
            decoration: .garland,
            period: BookPeriod(start: viewModel.periodStart, end: viewModel.periodEnd),
            createdAt: now,
            updatedAt: now
        )
        #expect(books == [expected])
        #expect(!viewModel.isSaving)
    }

    @Test func 期限なしなら期間を保存しない() async throws {
        let (saved, continuation) = AsyncStream.makeStream(of: WishBook.self)
        let viewModel = try makeViewModel(save: { continuation.yield($0) })
        viewModel.title = "いつか行きたい場所"
        viewModel.hasPeriod = false

        _ = await viewModel.save()
        continuation.finish()

        var books: [WishBook] = []
        for await book in saved { books.append(book) }
        #expect(books.count == 1)
        #expect(books.first?.period == nil)
    }

    @Test func 続けて押しても1冊だけ保存する() async throws {
        let (gate, open) = AsyncStream.makeStream(of: Void.self)
        let viewModel = try makeViewModel(save: { _ in for await _ in gate {} })
        viewModel.title = "本"

        let first = Task { await viewModel.save() }
        while !viewModel.isSaving { await Task.yield() }
        #expect(!viewModel.canSave)
        #expect(await viewModel.save() == nil)

        open.finish()
        #expect(await first.value == id)
    }

    @Test func 保存に失敗すると理由を出しやり直せる() async throws {
        let viewModel = try makeViewModel(save: { _ in throw DomainError.storage })
        viewModel.title = "本"

        #expect(await viewModel.save() == nil)
        #expect(viewModel.saveErrorMessage == DomainError.storage.localizedDescription)
        #expect(viewModel.title == "本")
        #expect(viewModel.canSave)
    }

    @Test func 編集すると同じ本の内容だけが変わる() async throws {
        let created = Date(timeIntervalSince1970: 0)
        let start = try #require(YearMonth(string: "2026-04"))
        let book = try WishBook(
            id: UUID(), title: "本", type: .personal, themeColor: .sage, decoration: .flower,
            period: BookPeriod(start: start, end: start.adding(months: 2)), createdAt: created, updatedAt: created
        )
        let (saved, continuation) = AsyncStream.makeStream(of: WishBook.self)
        var client = BookClient.preview([])
        client.save = { continuation.yield($0) }
        let viewModel = BookCreationViewModel(editing: book, bookClient: client, now: { [now] in now })
        #expect(viewModel.isEditing)
        #expect(viewModel.title == "本")
        #expect(viewModel.themeColor == .sage)
        #expect(viewModel.decoration == .flower)
        #expect(viewModel.hasPeriod)
        #expect([viewModel.periodStart, viewModel.periodEnd] == [start, start.adding(months: 2)])

        viewModel.title = "新しい名前"
        viewModel.themeColor = .blue
        viewModel.hasPeriod = false
        #expect(await viewModel.save() == book.id)
        continuation.finish()

        var expected = book
        try expected.rename(to: "新しい名前")
        expected.themeColor = .blue
        expected.period = nil
        expected.updatedAt = now
        var results: [WishBook] = []
        for await value in saved { results.append(value) }
        #expect(results == [expected])
    }
}
