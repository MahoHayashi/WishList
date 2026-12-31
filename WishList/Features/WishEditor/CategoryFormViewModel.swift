import Foundation
import Observation

/// カテゴリを追加するシートと、名前を変えるシートの入力と保存を受け持つ。
@MainActor
@Observable
final class CategoryFormViewModel {
    var name = ""
    /// 保存に失敗したときのメッセージ。画面が閉じると`nil`に戻す。
    var saveErrorMessage: String?
    private(set) var isSaving = false

    private let editingCategory: Category?
    private let bookID: UUID
    private let sortIndex: Int
    private let categoryClient: CategoryClient
    private let makeID: () -> UUID

    /// 今あるカテゴリの名前を変える。
    init(editing category: Category, categoryClient: CategoryClient) {
        editingCategory = category
        bookID = category.bookID
        sortIndex = category.sortIndex
        self.categoryClient = categoryClient
        makeID = { UUID() }
        name = category.name
    }

    /// 新しいカテゴリを追加する。
    init(
        bookID: UUID,
        sortIndex: Int,
        categoryClient: CategoryClient,
        makeID: @escaping () -> UUID = { UUID() }
    ) {
        editingCategory = nil
        self.bookID = bookID
        self.sortIndex = sortIndex
        self.categoryClient = categoryClient
        self.makeID = makeID
    }

    var isEditing: Bool { editingCategory != nil }

    var canSave: Bool {
        !isSaving && !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// カテゴリを保存し、そのidを返す。保存できなかったときは`nil`を返し、理由を`saveErrorMessage`に入れる。
    func save() async -> UUID? {
        // 続けて押されても、同じカテゴリを2つ作らない。
        guard canSave else { return nil }
        isSaving = true
        defer { isSaving = false }

        do {
            // 最初からあるカテゴリも名前だけを変え、タグの色はそのままにする。
            var category = try editingCategory
                ?? Category(id: makeID(), bookID: bookID, name: name, sortIndex: sortIndex)
            try category.rename(to: name)
            try await categoryClient.save(category)
            return category.id
        } catch {
            saveErrorMessage = error.localizedDescription
            return nil
        }
    }
}
