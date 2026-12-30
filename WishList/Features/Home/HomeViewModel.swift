import Foundation
import Observation

/// Homeの本棚に並べる本を受け持つ。
@MainActor
@Observable
final class HomeViewModel {
    enum Phase: Equatable {
        case loading
        case loaded
        case failed(message: String)
    }

    private(set) var phase = Phase.loading
    /// 個人の本。作成日順。ゴミ箱の本は含まない。
    private(set) var personalBooks: [WishBook] = []
    /// 値を変えると、画面が購読をやり直す。
    private(set) var attempt = 0
    private let bookClient: BookClient

    init(bookClient: BookClient) {
        self.bookClient = bookClient
    }

    /// 本の変更を受け取り続ける。画面が閉じると終わる。
    func observe() async {
        do {
            for try await books in bookClient.observe() {
                personalBooks = books.filter { $0.type == .personal && $0.deletedAt == nil }
                phase = .loaded
            }
        } catch is CancellationError {
            // 画面を閉じたときの正常な終了
        } catch {
            phase = .failed(message: error.localizedDescription)
        }
    }

    func retry() {
        phase = .loading
        attempt += 1
    }
}
