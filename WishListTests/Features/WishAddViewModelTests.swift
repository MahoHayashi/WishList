import Foundation
import Testing
@testable import WishList

/// 保存された値を順に記録する。
private actor Recorder<Value: Sendable> {
    private(set) var values: [Value] = []
    func record(_ value: Value) { values.append(value) }
}

@MainActor
struct WishAddViewModelTests {
    private let id = UUID()
    private let bookID = UUID()
    private let categoryID = UUID()
    /// 日本時間では2026年12月31日0時。
    private let now = Date(timeIntervalSince1970: 1_798_642_800)

    private func makeViewModel(
        categoryID: UUID? = nil,
        save: @escaping @Sendable (Wish) async throws -> Void = { _ in }
    ) throws -> WishAddViewModel {
        var client = WishClient.preview([])
        client.save = save
        return WishAddViewModel(
            bookID: bookID,
            categoryID: categoryID,
            sortIndex: 5,
            wishClient: client,
            timeZone: try #require(TimeZone(identifier: "Asia/Tokyo")),
            now: { [now] in now },
            makeID: { [id] in id }
        )
    }

    @Test(arguments: ["", " 　\n"])
    func 叶えたいことが空だと保存できない(title: String) async throws {
        let viewModel = try makeViewModel(save: { _ in Issue.record("保存してはいけない") })
        viewModel.title = title
        #expect(!viewModel.canSave)
        #expect(await viewModel.save() == nil)
    }

    @Test(arguments: [WishDateKind.none, .planned, .due])
    func 選んだ種類の日付だけを保存する(kind: WishDateKind) async throws {
        let recorder = Recorder<Wish>()
        let viewModel = try makeViewModel(categoryID: categoryID, save: { await recorder.record($0) })
        #expect(viewModel.date.string == "2026-12-31")
        let date = try #require(LocalDate(string: "2027-02-14"))
        viewModel.title = " 海の見える宿に泊まる "
        viewModel.date = date
        viewModel.dateKind = kind

        #expect(await viewModel.save() == id)
        let expected = try Wish(
            id: id,
            bookID: bookID,
            title: "海の見える宿に泊まる",
            categoryID: categoryID,
            plannedDate: kind == .planned ? date : nil,
            dueDate: kind == .due ? date : nil,
            sortIndex: 5,
            createdAt: now,
            updatedAt: now
        )
        #expect(await recorder.values == [expected])
    }

    @Test func 選んだカテゴリをもう一度押すと未選択に戻る() throws {
        let viewModel = try makeViewModel()
        #expect(viewModel.categoryID == nil)
        viewModel.toggleCategory(categoryID)
        #expect(viewModel.categoryID == categoryID)
        let other = UUID()
        viewModel.toggleCategory(other)
        #expect(viewModel.categoryID == other)
        viewModel.toggleCategory(other)
        #expect(viewModel.categoryID == nil)
    }

    @Test(.timeLimit(.minutes(5))) func 続けて押しても1つだけ保存する() async throws {
        let (gate, open) = AsyncStream.makeStream(of: Void.self)
        let viewModel = try makeViewModel(save: { _ in for await _ in gate {} })
        viewModel.title = "Wish"

        let first = Task { await viewModel.save() }
        while !viewModel.isSaving { await Task.yield() }
        #expect(await viewModel.save() == nil)
        open.finish()
        #expect(await first.value == id)
    }

    @Test func 保存に失敗すると理由を出し入力は残る() async throws {
        let viewModel = try makeViewModel(save: { _ in throw DomainError.storage })
        viewModel.title = "Wish"
        #expect(await viewModel.save() == nil)
        #expect(viewModel.saveErrorMessage == DomainError.storage.localizedDescription)
        #expect(viewModel.title == "Wish")
        #expect(viewModel.canSave)
    }
}

@MainActor
struct CategoryFormViewModelTests {
    private let id = UUID()
    private let bookID = UUID()

    private func makeViewModel(save: @escaping @Sendable (WishList.Category) async throws -> Void) -> CategoryFormViewModel {
        var client = CategoryClient.preview([])
        client.save = save
        return CategoryFormViewModel(bookID: bookID, sortIndex: 8, categoryClient: client, makeID: { [id] in id })
    }

    @Test func 名前の前後の空白を除いて保存する() async throws {
        let recorder = Recorder<WishList.Category>()
        let viewModel = makeViewModel(save: { await recorder.record($0) })
        viewModel.name = " "
        #expect(!viewModel.canSave)
        viewModel.name = "推し活 "

        #expect(await viewModel.save() == id)
        let category = try WishList.Category(id: id, bookID: bookID, name: "推し活", sortIndex: 8)
        #expect(await recorder.values == [category])
    }

    @Test func 保存に失敗すると理由を出し入力は残る() async {
        let viewModel = makeViewModel(save: { _ in throw DomainError.storage })
        viewModel.name = "推し活"
        #expect(await viewModel.save() == nil)
        #expect(viewModel.saveErrorMessage == DomainError.storage.localizedDescription)
        #expect(viewModel.name == "推し活")
    }

    @Test func 名前を変えても種類と並び順は変わらない() async throws {
        let recorder = Recorder<WishList.Category>()
        var client = CategoryClient.preview([])
        client.save = { await recorder.record($0) }
        var category = try WishList.Category.presets(for: bookID)[1]
        let viewModel = CategoryFormViewModel(editing: category, categoryClient: client)
        #expect(viewModel.isEditing)
        #expect(viewModel.name == "Food")

        viewModel.name = " ごはん "
        #expect(await viewModel.save() == category.id)
        try category.rename(to: "ごはん")
        #expect(await recorder.values == [category])
    }
}
