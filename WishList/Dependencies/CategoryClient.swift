import Foundation

/// カテゴリの読み書きの窓口。
nonisolated struct CategoryClient: Sendable {
    /// 指定した本のカテゴリを並び順に流す。
    /// 本を作ると、最初から用意するカテゴリが自動で入る。
    var observe: @Sendable (_ bookID: UUID) -> AsyncThrowingStream<[Category], any Error>
}
