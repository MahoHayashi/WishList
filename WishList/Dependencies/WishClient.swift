import Foundation

/// Wishの読み書きの窓口。ViewModelは保存方法を知らずに、これだけを使う。
///
/// 一覧はどれも`sortIndex`の順。最初に今の一覧を流し、変更のたびに新しい一覧を流す。
nonisolated struct WishClient: Sendable {
    /// すべての本のWish。ゴミ箱の本のWishも含む。
    var observeAll: @Sendable () -> AsyncThrowingStream<[Wish], any Error>
    /// 指定した本のWish。
    var observe: @Sendable (_ bookID: UUID) -> AsyncThrowingStream<[Wish], any Error>
    /// 同じidのWishがあれば更新し、なければ追加する。
    /// 本がないときや、別の本のカテゴリが付いているときは`DomainError.notFound`を投げる。
    var save: @Sendable (Wish) async throws -> Void
    /// 完全に削除する。すでにないときは何もしない。
    var delete: @Sendable (_ wishID: UUID) async throws -> Void
}
