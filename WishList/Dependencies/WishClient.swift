import Foundation

/// Wishの読み書きの窓口。ViewModelは保存方法を知らずに、これだけを使う。
///
/// 一覧はどれも`sortIndex`の順（手動で決めた順。変えるまでは作った順と同じ）。最初に今の一覧を流し、変更のたびに新しい一覧を流す。
nonisolated struct WishClient: Sendable {
    /// すべての本のWish。
    var observeAll: @Sendable () -> AsyncThrowingStream<[Wish], any Error>
    /// 指定した本のWish。
    var observe: @Sendable (_ bookID: UUID) -> AsyncThrowingStream<[Wish], any Error>
    /// 同じidのWishがあれば更新し、なければ追加する。
    /// 本がないときや、別の本のカテゴリが付いているときは`DomainError.notFound`を投げる。
    var save: @Sendable (Wish) async throws -> Void
    /// 手動の順番を、渡したidの順に決め直す。渡していないWishは最後に並べる。
    var reorder: @Sendable (_ bookID: UUID, _ wishIDs: [UUID]) async throws -> Void
    /// 完全に削除する。すでにないときは何もしない。
    var delete: @Sendable (_ wishID: UUID) async throws -> Void
}
