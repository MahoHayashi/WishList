import Foundation
import Observation

/// アプリの起動の状態を受け持つ。
@MainActor
@Observable
final class AppViewModel {
    enum Phase {
        case loading
        case ready(AppDependencies)
        case failed(message: String)
    }

    private(set) var phase = Phase.loading
    private var isStarting = false
    private let load: @Sendable () async throws -> AppDependencies

    init(load: @escaping @Sendable () async throws -> AppDependencies) {
        self.load = load
    }

    /// 本番のデータベースを使う。
    static func live() -> AppViewModel {
        AppViewModel(load: { try await AppDependencies.live() })
    }

    /// データベースを開き、画面を出せる状態にする。失敗した後にもう一度呼ぶと、やり直す。
    func start() async {
        // 同じデータベースを二重に開くと、画面どうしで変更が伝わらなくなる。
        if isStarting { return }
        if case .ready = phase { return }
        isStarting = true
        defer { isStarting = false }

        phase = .loading
        do {
            phase = .ready(try await load())
        } catch {
            phase = .failed(message: error.localizedDescription)
        }
    }
}
