import Foundation
import OSLog

/// 画面に渡すClientの一式。アプリの起動時に1回だけ組み立てる。
nonisolated struct AppDependencies: Sendable {
    let bookClient: BookClient

    /// 本番用。データベースを開くのに時間がかかることがあるため、メインの外で行う。
    @concurrent
    static func live() async throws -> AppDependencies {
        do {
            let container = try LocalStore.makeContainer(at: storeLocation)
            return AppDependencies(bookClient: .local(await .make(container: container)))
        } catch {
            Logger(subsystem: "app.hayashi.mapoko.WishList", category: "AppDependencies")
                .error("データベースを開けない: \(error)")
            throw DomainError.storage
        }
    }

    private static var storeLocation: LocalStore.Location {
        #if DEBUG
        // UIテストが、端末に残っている本に左右されないようにする。
        if ProcessInfo.processInfo.arguments.contains("-inMemoryStore") { return .inMemory }
        #endif
        return .standard
    }
}
