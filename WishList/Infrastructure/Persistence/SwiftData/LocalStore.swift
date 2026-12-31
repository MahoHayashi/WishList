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
        let schema = Schema(versionedSchema: WishListSchemaV3.self)
        // 個人の本は端末の中だけに置くと決めているので、iCloud同期は明示的に切る。
        let configuration = switch location {
        case .standard:
            ModelConfiguration(schema: schema, cloudKitDatabase: .none)
        case .file(let url):
            ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        case .inMemory:
            ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        }
        return try ModelContainer(
            for: schema,
            migrationPlan: WishListMigrationPlan.self,
            configurations: configuration
        )
    }
}
