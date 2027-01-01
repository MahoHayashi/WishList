import Foundation

/// カテゴリの読み書きの窓口。
nonisolated struct CategoryClient: Sendable {
    /// すべての本のカテゴリ。
    var observeAll: @Sendable () -> AsyncThrowingStream<[Category], any Error>
    /// 指定した本のカテゴリを並び順に流す。
    /// 本を作ると、最初から用意するカテゴリが自動で入る。
    var observe: @Sendable (_ bookID: UUID) -> AsyncThrowingStream<[Category], any Error>
    /// 同じidのカテゴリがあれば更新し、なければ追加する。
    /// 本がないときは`DomainError.notFound`を投げる。
    var save: @Sendable (Category) async throws -> Void
    /// 削除し、付いていたWishをOtherに移す。すでにないときは何もしない。
    /// Otherには`ValidationError.otherCategoryIsRequired`を投げる。
    var delete: @Sendable (_ categoryID: UUID) async throws -> Void
}
