import Foundation

/// 本の読み書きの窓口。ViewModelは保存方法を知らずに、これだけを使う。
nonisolated struct BookClient: Sendable {
    /// 本の一覧を作成日順に流す。最初に今の一覧を流し、保存のたびに新しい一覧を流す。
    /// ゴミ箱の本（`deletedAt`があるもの）も含む。
    var observe: @Sendable () -> AsyncThrowingStream<[WishBook], any Error>
    /// 同じidの本があれば更新し、なければ追加する。
    var save: @Sendable (WishBook) async throws -> Void
}
