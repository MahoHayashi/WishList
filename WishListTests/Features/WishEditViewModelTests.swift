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

    @Test func 編集した内容だけが変わり予定日と期限を両方付けられる() async throws {
        let wish = try makeWish()
        let saved = AsyncStream.makeStream(of: Wish.self)
        var client = WishClient.preview([])
        client.save = { saved.continuation.yield($0) }
        let viewModel = makeViewModel(wish, client: client)
        #expect(viewModel.title == wish.title)
        #expect(viewModel.categoryID == wish.categoryID)
        #expect(viewModel.plannedDate == wish.plannedDate)
        #expect(viewModel.dueDate == nil)

        let dueDate = try #require(LocalDate(string: "2027-02-28"))
        viewModel.title = " ラザニアを作る "
        viewModel.toggleCategory(try #require(wish.categoryID))
        viewModel.dueDate = dueDate
        #expect(await viewModel.save())
        saved.continuation.finish()

        var expected = wish
        try expected.rename(to: "ラザニアを作る")
        expected.categoryID = nil
        expected.dueDate = dueDate
        expected.updatedAt = now
        var results: [Wish] = []
        for await value in saved.stream { results.append(value) }
        #expect(results == [expected])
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
