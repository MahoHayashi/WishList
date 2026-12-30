import Foundation
import Observation

/// カテゴリを追加するシートの入力と保存を受け持つ。
@MainActor
@Observable
final class CategoryAddViewModel {
    var name = ""
    /// 保存に失敗したときのメッセージ。画面が閉じると`nil`に戻す。
    var saveErrorMessage: String?
    private(set) var isSaving = false

    private let bookID: UUID
    private let sortIndex: Int
    private let categoryClient: CategoryClient
    private let makeID: () -> UUID

    init(
        bookID: UUID,
        sortIndex: Int,
        categoryClient: CategoryClient,
        makeID: @escaping () -> UUID = { UUID() }
    ) {
        self.bookID = bookID
        self.sortIndex = sortIndex
        self.categoryClient = categoryClient
        self.makeID = makeID
    }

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
            let category = try Category(id: makeID(), bookID: bookID, name: name, sortIndex: sortIndex)
            try await categoryClient.save(category)
            return category.id
        } catch {
            saveErrorMessage = error.localizedDescription
            return nil
        }
    }
}
