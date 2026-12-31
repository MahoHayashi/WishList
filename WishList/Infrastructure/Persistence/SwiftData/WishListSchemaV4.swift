import Foundation
import SwiftData

/// 保存するデータの形（第4版）。Bingoを追加した。ほかは第3版と同じ。
nonisolated enum WishListSchemaV4: VersionedSchema {
    static let versionIdentifier = Schema.Version(4, 0, 0)

    static var models: [any PersistentModel.Type] {
        WishListSchemaV3.models + [BingoCardRecord.self]
    }

    /// Bingoを保存するための型。
    @Model
    nonisolated final class BingoCardRecord {
        @Attribute(.unique) var id: UUID
        var bookID: UUID
        /// 一辺のマスの数。
        var size: Int
        var hasFreeCenter: Bool
        /// 左上から順に並べたWishのid。空きマスとFREEは空の文字列。
        var wishIDs: [String]
        var createdAt: Date
        var updatedAt: Date

        init(
            id: UUID,
            bookID: UUID,
            size: Int,
            hasFreeCenter: Bool,
            wishIDs: [String],
            createdAt: Date,
            updatedAt: Date
        ) {
            self.id = id
            self.bookID = bookID
            self.size = size
            self.hasFreeCenter = hasFreeCenter
            self.wishIDs = wishIDs
            self.createdAt = createdAt
            self.updatedAt = updatedAt
        }
    }
}
