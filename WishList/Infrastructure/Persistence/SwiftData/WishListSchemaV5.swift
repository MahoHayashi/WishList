import Foundation
import SwiftData

/// 保存するデータの形（第5版）。本ごとの、自分だけの設定を追加した。ほかは第4版と同じ。
nonisolated enum WishListSchemaV5: VersionedSchema {
    static let versionIdentifier = Schema.Version(5, 0, 0)

    static var models: [any PersistentModel.Type] {
        WishListSchemaV4.models + [BookPreferenceRecord.self]
    }

    /// 本ごとの、自分だけの設定を保存するための型。設定を変えた本にだけある。
    @Model
    nonisolated final class BookPreferenceRecord {
        @Attribute(.unique) var bookID: UUID
        var archivedAt: Date?
        /// 本棚の並び替えで使う。まだ書き込んでいない。
        var lastOpenedAt: Date?
        var sortIndex: Int?

        init(bookID: UUID, archivedAt: Date? = nil, lastOpenedAt: Date? = nil, sortIndex: Int? = nil) {
            self.bookID = bookID
            self.archivedAt = archivedAt
            self.lastOpenedAt = lastOpenedAt
            self.sortIndex = sortIndex
        }
    }
}
