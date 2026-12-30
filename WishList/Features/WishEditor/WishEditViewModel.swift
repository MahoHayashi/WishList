import Foundation
import Observation

/// Wishを編集するシートの入力、保存、削除を受け持つ。
@MainActor
@Observable
final class WishEditViewModel {
    var title: String
    /// `nil`はカテゴリ未選択。
    private(set) var categoryID: UUID?
    var dateKind: WishDateKind
    var date: LocalDate
    /// 達成日。`nil`は未達成。達成の切り替えは一覧の丸で行い、ここでは日付だけを変える。
    var completedDate: LocalDate?
    /// 達成日に選べる最後の日。
    let today: LocalDate
    /// 保存や削除に失敗したときのメッセージ。画面が閉じると`nil`に戻す。
    var errorMessage: String?
    private(set) var errorTitle = ""
    private(set) var isSaving = false

    private let wish: Wish
    private let wishClient: WishClient
    private let now: () -> Date

    init(
        wish: Wish,
        wishClient: WishClient,
        timeZone: TimeZone = .current,
        now: @escaping () -> Date = { .now }
    ) {
        self.wish = wish
        self.wishClient = wishClient
        self.now = now
        title = wish.title
        categoryID = wish.categoryID
        dateKind = wish.plannedDate != nil ? .planned : wish.dueDate != nil ? .due : .none
        today = LocalDate(now(), in: timeZone)
        date = wish.plannedDate ?? wish.dueDate ?? today
        completedDate = wish.completedDate
    }

    var canSave: Bool {
        !isSaving && !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// 選んでいるカテゴリをもう一度押すと、未選択に戻す。
    func toggleCategory(_ id: UUID) {
        categoryID = categoryID == id ? nil : id
    }

    /// 保存できたら`true`を返す。できなかったときは、理由を`errorMessage`に入れる。
    func save() async -> Bool {
        guard canSave else { return false }
        return await perform(errorTitle: "保存できませんでした") {
            var edited = wish
            try edited.rename(to: title)
            edited.categoryID = categoryID
            edited.plannedDate = dateKind == .planned ? date : nil
            edited.dueDate = dateKind == .due ? date : nil
            edited.completedDate = completedDate
            edited.updatedAt = now()
            try await wishClient.save(edited)
        }
    }

    /// 完全に削除できたら`true`を返す。できなかったときは、理由を`errorMessage`に入れる。
    func delete() async -> Bool {
        guard !isSaving else { return false }
        return await perform(errorTitle: "削除できませんでした") {
            try await wishClient.delete(wish.id)
        }
    }

    private func perform(errorTitle: String, _ action: () async throws -> Void) async -> Bool {
        isSaving = true
        defer { isSaving = false }
        do {
            try await action()
            return true
        } catch {
            self.errorTitle = errorTitle
            errorMessage = error.localizedDescription
            return false
        }
    }
}
