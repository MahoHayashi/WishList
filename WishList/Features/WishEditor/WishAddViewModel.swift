import Foundation
import Observation

/// Wishを追加するシートの入力と保存を受け持つ。
@MainActor
@Observable
final class WishAddViewModel {
    var title = ""
    /// `nil`はカテゴリ未選択。
    private(set) var categoryID: UUID?
    var dateKind = WishDateKind.none
    var date: LocalDate
    /// 保存に失敗したときのメッセージ。画面が閉じると`nil`に戻す。
    var saveErrorMessage: String?
    private(set) var isSaving = false

    /// 追加する本。`nil`のときは、選ぶまで保存できない。
    private(set) var bookID: UUID?
    private var sortIndex: Int
    private let wishClient: WishClient
    private let now: () -> Date
    private let makeID: () -> UUID

    /// - Parameters:
    ///   - categoryID: 最初に選んでおくカテゴリ。
    ///   - sortIndex: 追加するWishの並び順。
    ///   - plannedDate: 予定日の初期値。`nil`のときは「指定なし」で始める。
    init(
        bookID: UUID?,
        categoryID: UUID?,
        sortIndex: Int,
        plannedDate: LocalDate? = nil,
        wishClient: WishClient,
        timeZone: TimeZone = .current,
        now: @escaping () -> Date = { .now },
        makeID: @escaping () -> UUID = { UUID() }
    ) {
        self.bookID = bookID
        self.categoryID = categoryID
        self.sortIndex = sortIndex
        self.wishClient = wishClient
        self.now = now
        self.makeID = makeID
        date = plannedDate ?? LocalDate(now(), in: timeZone)
        dateKind = plannedDate == nil ? .none : .planned
    }

    var canSave: Bool {
        !isSaving && bookID != nil && !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// 追加する本を変える。カテゴリは本ごとに違うので、未選択に戻す。
    func move(to bookID: UUID, sortIndex: Int) {
        self.bookID = bookID
        self.sortIndex = sortIndex
        categoryID = nil
    }

    /// 選んでいるカテゴリをもう一度押すと、未選択に戻す。
    func toggleCategory(_ id: UUID) {
        categoryID = categoryID == id ? nil : id
    }

    /// Wishを保存し、そのidを返す。保存できなかったときは`nil`を返し、理由を`saveErrorMessage`に入れる。
    func save() async -> UUID? {
        // 続けて押されても、同じWishを2つ作らない。
        guard canSave, let bookID else { return nil }
        isSaving = true
        defer { isSaving = false }

        do {
            let createdAt = now()
            let wish = try Wish(
                id: makeID(),
                bookID: bookID,
                title: title,
                categoryID: categoryID,
                plannedDate: dateKind == .planned ? date : nil,
                dueDate: dateKind == .due ? date : nil,
                sortIndex: sortIndex,
                createdAt: createdAt,
                updatedAt: createdAt
            )
            try await wishClient.save(wish)
            return wish.id
        } catch {
            saveErrorMessage = error.localizedDescription
            return nil
        }
    }
}
