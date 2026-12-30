import Foundation
import Testing
@testable import WishList

@MainActor
struct WishEditViewModelTests {
    private let now = Date(timeIntervalSince1970: 1_798_642_800)

    private func makeWish() throws -> Wish {
        try Wish(
            id: UUID(),
            bookID: UUID(),
            title: "手打ちパスタを作る",
            categoryID: UUID(),
            plannedDate: LocalDate(string: "2027-01-19"),
            completedDate: LocalDate(string: "2027-01-20"),
            sortIndex: 3,
            createdAt: Date(timeIntervalSince1970: 0),
            updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    private func makeViewModel(_ wish: Wish, client: WishClient) -> WishEditViewModel {
        WishEditViewModel(wish: wish, wishClient: client, now: { [now] in now })
    }

    @Test func 編集した内容だけが変わり予定日を期限に変えられる() async throws {
        let wish = try makeWish()
        let saved = AsyncStream.makeStream(of: Wish.self)
        var client = WishClient.preview([])
        client.save = { saved.continuation.yield($0) }
        let viewModel = makeViewModel(wish, client: client)
        #expect(viewModel.title == wish.title)
        #expect(viewModel.categoryID == wish.categoryID)
        #expect(viewModel.dateKind == .planned)
        #expect(viewModel.date == wish.plannedDate)

        let dueDate = try #require(LocalDate(string: "2027-02-28"))
        viewModel.title = " ラザニアを作る "
        viewModel.toggleCategory(try #require(wish.categoryID))
        viewModel.dateKind = .due
        viewModel.date = dueDate
        #expect(await viewModel.save())
        saved.continuation.finish()

        var expected = wish
        try expected.rename(to: "ラザニアを作る")
        expected.categoryID = nil
        expected.plannedDate = nil
        expected.dueDate = dueDate
        expected.updatedAt = now
        var results: [Wish] = []
        for await value in saved.stream { results.append(value) }
        #expect(results == [expected])
    }

    @Test func 付いている日付の種類から始まり日付がなければ今日にする() throws {
        let tokyo = try #require(TimeZone(identifier: "Asia/Tokyo"))
        var wish = try makeWish()
        wish.plannedDate = nil
        wish.dueDate = LocalDate(string: "2027-03-31")
        let withDue = WishEditViewModel(wish: wish, wishClient: .preview([]), timeZone: tokyo, now: { [now] in now })
        #expect(withDue.dateKind == .due)
        #expect(withDue.date == wish.dueDate)

        wish.dueDate = nil
        let withoutDate = WishEditViewModel(wish: wish, wishClient: .preview([]), timeZone: tokyo, now: { [now] in now })
        #expect(withoutDate.dateKind == .none)
        #expect(withoutDate.date.string == "2026-12-31")
    }

    @Test func 達成日を変えて保存する() async throws {
        let wish = try makeWish()
        let saved = AsyncStream.makeStream(of: Wish.self)
        var client = WishClient.preview([])
        client.save = { saved.continuation.yield($0) }
        let viewModel = makeViewModel(wish, client: client)
        #expect(viewModel.completedDate == wish.completedDate)

        let date = try #require(LocalDate(string: "2026-12-06"))
        viewModel.completedDate = date
        #expect(await viewModel.save())
        saved.continuation.finish()
        var dates: [LocalDate?] = []
        for await value in saved.stream { dates.append(value.completedDate) }
        #expect(dates == [date])
    }

    @Test func 叶えたいことが空だと保存できない() async throws {
        var client = WishClient.preview([])
        client.save = { _ in Issue.record("保存してはいけない") }
        let viewModel = makeViewModel(try makeWish(), client: client)
        viewModel.title = " "
        #expect(!viewModel.canSave)
        #expect(await viewModel.save() == false)
    }

    @Test func 編集中のWishを削除する() async throws {
        let wish = try makeWish()
        let deleted = AsyncStream.makeStream(of: UUID.self)
        var client = WishClient.preview([])
        client.delete = { deleted.continuation.yield($0) }
        #expect(await makeViewModel(wish, client: client).delete())
        deleted.continuation.finish()
        var ids: [UUID] = []
        for await id in deleted.stream { ids.append(id) }
        #expect(ids == [wish.id])
    }

    @Test func 失敗すると保存と削除で違う見出しと理由を出す() async throws {
        var client = WishClient.preview([])
        client.save = { _ in throw DomainError.notFound }
        client.delete = { _ in throw DomainError.storage }
        let viewModel = makeViewModel(try makeWish(), client: client)

        #expect(await viewModel.save() == false)
        #expect(viewModel.errorTitle == "保存できませんでした")
        #expect(viewModel.errorMessage == DomainError.notFound.localizedDescription)
        #expect(await viewModel.delete() == false)
        #expect(viewModel.errorTitle == "削除できませんでした")
        #expect(viewModel.errorMessage == DomainError.storage.localizedDescription)
        #expect(viewModel.canSave)
    }
}
