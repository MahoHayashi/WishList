import Foundation

/// 本の読み書きの窓口。ViewModelは保存方法を知らずに、これだけを使う。
nonisolated struct BookClient: Sendable {
    /// 本の一覧を作成日順に流す。最初に今の一覧を流し、保存のたびに新しい一覧を流す。
    /// ゴミ箱の本（`deletedAt`があるもの）と、アーカイブした本（`archivedAt`があるもの）も含む。
    var observe: @Sendable () -> AsyncThrowingStream<[WishBook], any Error>
    /// 同じidの本があれば更新し、なければ追加する。
    var save: @Sendable (WishBook) async throws -> Void
    /// ゴミ箱の本を、Wish、カテゴリ、思い出、写真ごと完全に削除する。
    /// ゴミ箱にない本には`DomainError.notFound`を投げる。
    var delete: @Sendable (_ bookID: UUID) async throws -> Void
    /// ゴミ箱に入れてから30日たった本を、すべて完全に削除する。
    var deleteExpired: @Sendable (_ now: Date) async throws -> Void
}

nonisolated extension BookClient {
    /// 本をゴミ箱に入れる。
    func moveToTrash(_ book: WishBook, at date: Date) async throws {
        var book = book
        book.deletedAt = date
        book.updatedAt = date
        try await save(book)
    }

    /// 本をアーカイブするか、本棚に戻す。本の中身は変わらないので、更新日時はそのままにする。
    func setArchived(_ isArchived: Bool, _ book: WishBook, at date: Date) async throws {
        var book = book
        book.archivedAt = isArchived ? date : nil
        try await save(book)
    }
}
