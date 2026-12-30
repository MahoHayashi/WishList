import Foundation
import OSLog
import SwiftData

/// 個人の本、Wish、カテゴリを端末内に保存する。
///
/// 変更をすべての画面に知らせるため、アプリの中で1つだけ作って使い回す。
@ModelActor
actor LocalRepository {
    /// 見張っているデータの種類。
    private enum Subject {
        case books
        case wishes
        case categories
    }

    private struct Observer {
        let subject: Subject
        /// 最新の内容を読んで流す。もう受け取る相手がいないときは`false`を返す。
        let send: @Sendable (isolated LocalRepository) -> Bool
    }

    private static let logger = Logger(subsystem: "app.hayashi.mapoko.WishList", category: "LocalRepository")

    private var observers: [UUID: Observer] = [:]

    /// メインの外で作る。メインで作ると、データベースの処理もメインで動くことがあるため。
    @concurrent
    static func make(container: ModelContainer) async -> LocalRepository {
        LocalRepository(modelContainer: container)
    }

    // MARK: - 本

    nonisolated func observeBooks() -> AsyncThrowingStream<[WishBook], any Error> {
        observe(.books) { repository in
            try repository.fetch(FetchDescriptor<WishBookRecord>(sortBy: [SortDescriptor(\.createdAt)]))
                .map { try $0.makeBook() }
        }
    }

    /// 新しい本には、最初から用意するカテゴリも一緒に入れる。
    func save(_ book: WishBook) throws(DomainError) {
        let id = book.id
        try write {
            if let record = try first(#Predicate<WishBookRecord> { $0.id == id }) {
                record.update(from: book)
            } else {
                modelContext.insert(WishBookRecord(book))
                for category in try Category.presets(for: id) {
                    modelContext.insert(CategoryRecord(category))
                }
            }
        }
        notify(.books)
        notify(.categories)
    }

    // MARK: - Wish

    /// `bookID`が`nil`のときは、すべての本のWishを流す。
    nonisolated func observeWishes(bookID: UUID?) -> AsyncThrowingStream<[Wish], any Error> {
        observe(.wishes) { repository in
            var descriptor = FetchDescriptor<WishRecord>(
                sortBy: [SortDescriptor(\.sortIndex), SortDescriptor(\.createdAt)]
            )
            if let bookID { descriptor.predicate = #Predicate { $0.bookID == bookID } }
            return try repository.fetch(descriptor).map { try $0.makeWish() }
        }
    }

    func save(_ wish: Wish) throws(DomainError) {
        let id = wish.id
        let bookID = wish.bookID
        try write {
            guard try first(#Predicate<WishBookRecord> { $0.id == bookID }) != nil else {
                throw DomainError.notFound
            }
            if let categoryID = wish.categoryID {
                let predicate = #Predicate<CategoryRecord> { $0.id == categoryID && $0.bookID == bookID }
                guard try first(predicate) != nil else { throw DomainError.notFound }
            }
            if let record = try first(#Predicate<WishRecord> { $0.id == id }) {
                record.update(from: wish)
            } else {
                modelContext.insert(WishRecord(wish))
            }
        }
        notify(.wishes)
    }

    func deleteWish(id: UUID) throws(DomainError) {
        try write {
            if let record = try first(#Predicate<WishRecord> { $0.id == id }) {
                modelContext.delete(record)
            }
        }
        notify(.wishes)
    }

    // MARK: - カテゴリ

    nonisolated func observeCategories(bookID: UUID) -> AsyncThrowingStream<[Category], any Error> {
        observe(.categories) { repository in
            let descriptor = FetchDescriptor<CategoryRecord>(
                predicate: #Predicate { $0.bookID == bookID },
                sortBy: [SortDescriptor(\.sortIndex)]
            )
            return try repository.fetch(descriptor).map { try $0.makeCategory() }
        }
    }

    func save(_ category: Category) throws(DomainError) {
        let id = category.id
        let bookID = category.bookID
        try write {
            guard try first(#Predicate<WishBookRecord> { $0.id == bookID }) != nil else {
                throw DomainError.notFound
            }
            if let record = try first(#Predicate<CategoryRecord> { $0.id == id }) {
                record.update(from: category)
            } else {
                modelContext.insert(CategoryRecord(category))
            }
        }
        notify(.categories)
    }

    // MARK: - 読み書きの共通部分

    private func fetch<Record: PersistentModel>(_ descriptor: FetchDescriptor<Record>) throws -> [Record] {
        try modelContext.fetch(descriptor)
    }

    private func first<Record: PersistentModel>(_ predicate: Predicate<Record>) throws -> Record? {
        var descriptor = FetchDescriptor(predicate: predicate)
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first
    }

    /// 変更をまとめて保存する。途中で失敗したら、すべて元に戻す。
    private func write(_ change: () throws -> Void) throws(DomainError) {
        do {
            try change()
            try modelContext.save()
        } catch {
            // 失敗した変更を残すと、次の保存に混ざってしまう。
            modelContext.rollback()
            Self.logger.error("保存に失敗: \(error)")
            throw error as? DomainError ?? .storage
        }
    }

    // MARK: - 変更の通知

    private nonisolated func observe<Value: Sendable>(
        _ subject: Subject,
        fetch: @escaping @Sendable (isolated LocalRepository) throws -> Value
    ) -> AsyncThrowingStream<Value, any Error> {
        // 受け取りが遅れたときは、最新の内容だけあればよい。
        AsyncThrowingStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let id = UUID()
            continuation.onTermination = { _ in
                Task { await self.removeObserver(id) }
            }
            let observer = Observer(subject: subject) { repository in
                do {
                    if case .terminated = continuation.yield(try fetch(repository)) { return false }
                    return true
                } catch {
                    Self.logger.error("読み込みに失敗: \(error)")
                    continuation.finish(throwing: DomainError.storage)
                    return false
                }
            }
            Task { await self.addObserver(id, observer) }
        }
    }

    private func addObserver(_ id: UUID, _ observer: Observer) {
        // 登録より先に購読が終わっていたら、登録しない。
        if observer.send(self) { observers[id] = observer }
    }

    private func removeObserver(_ id: UUID) {
        observers[id] = nil
    }

    private func notify(_ subject: Subject) {
        for (id, observer) in observers where observer.subject == subject {
            if !observer.send(self) { observers[id] = nil }
        }
    }
}

nonisolated extension BookClient {
    static func local(_ repository: LocalRepository) -> BookClient {
        BookClient(
            observe: { repository.observeBooks() },
            save: { try await repository.save($0) }
        )
    }
}

nonisolated extension WishClient {
    static func local(_ repository: LocalRepository) -> WishClient {
        WishClient(
            observeAll: { repository.observeWishes(bookID: nil) },
            observe: { repository.observeWishes(bookID: $0) },
            save: { try await repository.save($0) },
            delete: { try await repository.deleteWish(id: $0) }
        )
    }
}

nonisolated extension CategoryClient {
    static func local(_ repository: LocalRepository) -> CategoryClient {
        CategoryClient(
            observe: { repository.observeCategories(bookID: $0) },
            save: { try await repository.save($0) }
        )
    }
}
