import Foundation
import SwiftData

/// 保存するデータの形（第2版）。Wishとカテゴリを追加した。本は第1版と同じ。
///
/// 本との結び付きは`bookID`で持つ。本を完全に削除するときは、Wishとカテゴリも忘れずに削除する。
nonisolated enum WishListSchemaV2: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 0, 0)

    static var models: [any PersistentModel.Type] {
        [WishListSchemaV1.WishBookRecord.self, WishRecord.self, CategoryRecord.self]
    }

    /// Wishを保存するための型。アプリの中では`Wish`に変換して使う。
    @Model
    nonisolated final class WishRecord {
        @Attribute(.unique) var id: UUID
        var bookID: UUID
        var title: String
        var categoryID: UUID?
        /// 日付はどれも`YYYY-MM-DD`。
        var plannedDate: String?
        var dueDate: String?
        /// `nil`は未達成。
        var completedDate: String?
        var sortIndex: Int
        var createdAt: Date
        var updatedAt: Date

        init(
            id: UUID,
            bookID: UUID,
            title: String,
            categoryID: UUID?,
            plannedDate: String?,
            dueDate: String?,
            completedDate: String?,
            sortIndex: Int,
            createdAt: Date,
            updatedAt: Date
        ) {
            self.id = id
            self.bookID = bookID
            self.title = title
            self.categoryID = categoryID
            self.plannedDate = plannedDate
            self.dueDate = dueDate
            self.completedDate = completedDate
            self.sortIndex = sortIndex
            self.createdAt = createdAt
            self.updatedAt = updatedAt
        }
    }

    /// カテゴリを保存するための型。アプリの中では`Category`に変換して使う。
    @Model
    nonisolated final class CategoryRecord {
        @Attribute(.unique) var id: UUID
        var bookID: UUID
        var name: String
        var emoji: String?
        /// `nil`は自分で追加したカテゴリ。
        var preset: String?
        var sortIndex: Int

        init(id: UUID, bookID: UUID, name: String, emoji: String?, preset: String?, sortIndex: Int) {
            self.id = id
            self.bookID = bookID
            self.name = name
            self.emoji = emoji
            self.preset = preset
            self.sortIndex = sortIndex
        }
    }
}
