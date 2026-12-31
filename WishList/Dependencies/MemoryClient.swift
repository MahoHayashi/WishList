import Foundation

/// 思い出の読み書きの窓口。
nonisolated struct MemoryClient: Sendable {
    /// すべての本の思い出。ゴミ箱の本の分も含む。
    var observeAll: @Sendable () -> AsyncThrowingStream<[WishMemory], any Error>
    /// 指定した本の思い出。最初に今の内容を流し、変更のたびに新しい内容を流す。
    /// 何も残していないWishの分は含まない。
    var observe: @Sendable (_ bookID: UUID) -> AsyncThrowingStream<[WishMemory], any Error>
    /// 思い出を丸ごと置き換える。外した写真はファイルも消す。
    /// Wishがないときは`DomainError.notFound`を投げる。
    var save: @Sendable (WishMemory) async throws -> Void
}
