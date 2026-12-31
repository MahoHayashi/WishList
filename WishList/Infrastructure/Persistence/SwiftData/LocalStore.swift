import Foundation
import SwiftData

/// 端末内のデータベースを開く。
nonisolated enum LocalStore {
    enum Location {
        /// アプリ標準の保存場所。
        case standard
        /// 指定したファイル。テストで使う。
        case file(URL)
        /// ファイルに残さない。テストとプレビューで使う。
        case inMemory
    }

    static func makeContainer(at location: Location) throws -> ModelContainer {
        let schema = Schema(versionedSchema: WishListSchemaV4.self)
        // 個人の本は端末の中だけに置くと決めているので、iCloud同期は明示的に切る。
        let configuration = switch location {
        case .standard:
            ModelConfiguration(schema: schema, cloudKitDatabase: .none)
        case .file(let url):
            ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        case .inMemory:
            ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        }
        return try open(schema, migrationPlan: WishListMigrationPlan.self, configuration: configuration)
    }

    private static let openingLock = NSLock()

    /// 1つずつ順番に開く。
    ///
    /// アプリで開くのは1つだけだが、並行して動くテストが同時に開くと、iOS 18のCoreDataの中で落ちることがある。
    static func open(
        _ schema: Schema,
        migrationPlan: (any SchemaMigrationPlan.Type)? = nil,
        configuration: ModelConfiguration
    ) throws -> ModelContainer {
        try openingLock.withLock {
            try ModelContainer(for: schema, migrationPlan: migrationPlan, configurations: configuration)
        }
    }
}
