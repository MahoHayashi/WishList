import Foundation
import SwiftData

/// 保存するデータの形（第1版）。
///
/// アプリを公開した後は、この中身を変えない。変えるときは新しい版を作り、
/// `WishListMigrationPlan`に移行の手順を足す。
nonisolated enum WishListSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] {
        [WishBookRecord.self]
    }

    /// 本を保存するための型。アプリの中では`WishBook`に変換して使う。
    @Model
    nonisolated final class WishBookRecord {
        @Attribute(.unique) var id: UUID
        var title: String
        var type: String
        var themeColor: String
        var decoration: String
        /// `YYYY-MM`。期限なしのときは、開始と終了の両方が`nil`。
        var startMonth: String?
        var endMonth: String?
        var createdAt: Date
        var updatedAt: Date
        var deletedAt: Date?

        init(
            id: UUID,
            title: String,
            type: String,
            themeColor: String,
            decoration: String,
            startMonth: String?,
            endMonth: String?,
            createdAt: Date,
            updatedAt: Date,
            deletedAt: Date?
        ) {
            self.id = id
            self.title = title
            self.type = type
            self.themeColor = themeColor
            self.decoration = decoration
            self.startMonth = startMonth
            self.endMonth = endMonth
            self.createdAt = createdAt
            self.updatedAt = updatedAt
            self.deletedAt = deletedAt
        }
    }
}

/// 最新の版の型。ほかのコードは版の番号を意識せず、この名前を使う。
typealias WishBookRecord = WishListSchemaV1.WishBookRecord

nonisolated enum WishListMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [WishListSchemaV1.self]
    }

    static var stages: [MigrationStage] {
        []
    }
}
