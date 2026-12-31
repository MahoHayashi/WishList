import Foundation

/// Bingoの読み書きの窓口。
nonisolated struct BingoClient: Sendable {
    /// すべての本のBingoを作った順に流す。
    var observeAll: @Sendable () -> AsyncThrowingStream<[BingoCard], any Error>
    /// 指定した本のBingoを作った順に流す。
    var observe: @Sendable (_ bookID: UUID) -> AsyncThrowingStream<[BingoCard], any Error>
    /// 同じidのBingoがあれば更新し、なければ追加する。
    /// 本がないときと、その本にないWishが置いてあるときは`DomainError.notFound`を投げる。
    var save: @Sendable (BingoCard) async throws -> Void
    /// 削除する。置いてあったWishは残る。すでにないときは何もしない。
    var delete: @Sendable (_ cardID: UUID) async throws -> Void
}
