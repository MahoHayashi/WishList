import SwiftData

// 最新の版の型。ほかのコードは版の番号を意識せず、この名前を使う。
typealias WishBookRecord = WishListSchemaV1.WishBookRecord
typealias WishRecord = WishListSchemaV2.WishRecord
typealias CategoryRecord = WishListSchemaV2.CategoryRecord

/// 古い版で保存されたデータを、最新の版に移す手順。
nonisolated enum WishListMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [WishListSchemaV1.self, WishListSchemaV2.self]
    }

    static var stages: [MigrationStage] {
        [addWishesAndCategories]
    }

    /// 第1版で作った本にも、最初から用意するカテゴリを入れる。
    private static let addWishesAndCategories = MigrationStage.custom(
        fromVersion: WishListSchemaV1.self,
        toVersion: WishListSchemaV2.self,
        willMigrate: nil,
        didMigrate: { context in
            for book in try context.fetch(FetchDescriptor<WishBookRecord>()) {
                for category in try Category.presets(for: book.id) {
                    context.insert(CategoryRecord(category))
                }
            }
            try context.save()
        }
    )
}
