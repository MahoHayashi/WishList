import Foundation
import SwiftData

/// 保存するデータの形（第3版）。思い出と写真を追加した。ほかは第2版と同じ。
nonisolated enum WishListSchemaV3: VersionedSchema {
    static let versionIdentifier = Schema.Version(3, 0, 0)

    static var models: [any PersistentModel.Type] {
        WishListSchemaV2.models + [WishMemoryRecord.self, WishPhotoRecord.self]
    }

    /// 思い出を保存するための型。1つのWishに1件まで。
    @Model
    nonisolated final class WishMemoryRecord {
        @Attribute(.unique) var wishID: UUID
        var bookID: UUID
        var comment: String
        var representativePhotoID: UUID?

        init(wishID: UUID, bookID: UUID, comment: String, representativePhotoID: UUID?) {
            self.wishID = wishID
            self.bookID = bookID
            self.comment = comment
            self.representativePhotoID = representativePhotoID
        }
    }

    /// 写真の場所を保存するための型。画像そのものはファイルにある。
    @Model
    nonisolated final class WishPhotoRecord {
        @Attribute(.unique) var id: UUID
        var wishID: UUID
        var bookID: UUID
        /// 写真のフォルダからの相対パス。
        var path: String
        var thumbnailPath: String
        var sortIndex: Int

        init(id: UUID, wishID: UUID, bookID: UUID, path: String, thumbnailPath: String, sortIndex: Int) {
            self.id = id
            self.wishID = wishID
            self.bookID = bookID
            self.path = path
            self.thumbnailPath = thumbnailPath
            self.sortIndex = sortIndex
        }
    }
}
