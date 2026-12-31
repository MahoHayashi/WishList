import Foundation

/// 本の読み書きの窓口。ViewModelは保存方法を知らずに、これだけを使う。
nonisolated struct BookClient: Sendable {
    /// 本の一覧を作成日順に流す。最初に今の一覧を流し、保存のたびに新しい一覧を流す。
    var observe: @Sendable () -> AsyncThrowingStream<[WishBook], any Error>
    /// 同じidの本があれば更新し、なければ追加する。
    var save: @Sendable (WishBook) async throws -> Void
    /// 本を、Wish、カテゴリ、思い出、写真、Bingoごと完全に削除する。元には戻せない。
    /// すでにないときは何もしない。
    var delete: @Sendable (_ bookID: UUID) async throws -> Void
}
