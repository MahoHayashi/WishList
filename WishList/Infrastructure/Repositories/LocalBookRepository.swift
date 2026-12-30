import Foundation
import OSLog
import SwiftData

/// 個人の本を端末内に保存する。
///
/// 変更をすべての画面に知らせるため、アプリの中で1つだけ作って使い回す。
@ModelActor
actor LocalBookRepository {
    private static let logger = Logger(subsystem: "app.hayashi.mapoko.WishList", category: "LocalBookRepository")

    private var observers: [UUID: AsyncThrowingStream<[WishBook], any Error>.Continuation] = [:]

    /// メインの外で作る。メインで作ると、データベースの処理もメインで動くことがあるため。
    @concurrent
    static func make(container: ModelContainer) async -> LocalBookRepository {
        LocalBookRepository(modelContainer: container)
    }

    nonisolated func observe() -> AsyncThrowingStream<[WishBook], any Error> {
        // 受け取りが遅れたときは、最新の一覧だけあればよい。
        AsyncThrowingStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let id = UUID()
            continuation.onTermination = { _ in
                Task { await self.removeObserver(id) }
            }
            Task { await self.addObserver(id, continuation) }
        }
    }

    func save(_ book: WishBook) throws(DomainError) {
        do {
            let id = book.id
            var descriptor = FetchDescriptor<WishBookRecord>(predicate: #Predicate { $0.id == id })
            descriptor.fetchLimit = 1
            if let record = try modelContext.fetch(descriptor).first {
                record.update(from: book)
            } else {
                modelContext.insert(WishBookRecord(book))
            }
            try modelContext.save()
        } catch {
            // 失敗した変更を残すと、次の保存に混ざってしまう。
            modelContext.rollback()
            Self.logger.error("本の保存に失敗: \(error)")
            throw .storage
        }
        notifyObservers()
    }

    private func fetchBooks() throws(DomainError) -> [WishBook] {
        do {
            let descriptor = FetchDescriptor<WishBookRecord>(sortBy: [SortDescriptor(\.createdAt)])
            return try modelContext.fetch(descriptor).map { try $0.makeBook() }
        } catch {
            Self.logger.error("本の読み込みに失敗: \(error)")
            throw .storage
        }
    }

    private func addObserver(_ id: UUID, _ continuation: AsyncThrowingStream<[WishBook], any Error>.Continuation) {
        do {
            // 登録より先に購読が終わっていたら、登録しない。
            if case .terminated = continuation.yield(try fetchBooks()) { return }
            observers[id] = continuation
        } catch {
            continuation.finish(throwing: error)
        }
    }

    private func removeObserver(_ id: UUID) {
        observers[id] = nil
    }

    private func notifyObservers() {
        guard !observers.isEmpty else { return }
        do {
            let books = try fetchBooks()
            observers.values.forEach { $0.yield(books) }
        } catch {
            observers.values.forEach { $0.finish(throwing: error) }
        }
    }
}

nonisolated extension BookClient {
    static func local(_ repository: LocalBookRepository) -> BookClient {
        BookClient(
            observe: { repository.observe() },
            save: { try await repository.save($0) }
        )
    }
}
