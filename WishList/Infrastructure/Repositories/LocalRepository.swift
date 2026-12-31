import Foundation
import OSLog
import SwiftData

/// 個人の本、Wish、カテゴリ、思い出、Bingoを端末内に保存する。
///
/// 変更をすべての画面に知らせるため、アプリの中で1つだけ作って使い回す。
@ModelActor
actor LocalRepository {
    /// 見張っているデータの種類。
    private enum Subject {
        case books
        case wishes
        case categories
        case memories
        case bingoCards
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
            let preferences = Dictionary(
                uniqueKeysWithValues: try repository.fetch(FetchDescriptor<BookPreferenceRecord>()).map { ($0.bookID, $0) }
            )
            return try repository.fetch(FetchDescriptor<WishBookRecord>(sortBy: [SortDescriptor(\.createdAt)])).map {
                var book = try $0.makeBook()
                book.archivedAt = preferences[book.id]?.archivedAt
                return book
            }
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
            if let preference = try first(#Predicate<BookPreferenceRecord> { $0.bookID == id }) {
                preference.archivedAt = book.archivedAt
            } else if let archivedAt = book.archivedAt {
                modelContext.insert(BookPreferenceRecord(bookID: id, archivedAt: archivedAt))
            }
        }
        notify(.books)
        notify(.categories)
    }

    /// ゴミ箱の本を、結び付いたデータごと削除する。使わなくなった写真を返す。
    func deleteBook(id: UUID) throws(DomainError) -> [WishPhoto] {
        var photos: [WishPhoto] = []
        try write {
            guard let book = try first(#Predicate<WishBookRecord> { $0.id == id && $0.deletedAt != nil }) else {
                throw DomainError.notFound
            }
            photos = try deleteBook(book)
        }
        notifyAll()
        return photos
    }

    /// ゴミ箱に入れてから30日たった本を削除する。使わなくなった写真を返す。
    func deleteExpiredBooks(now: Date) throws(DomainError) -> [WishPhoto] {
        var photos: [WishPhoto] = []
        try write {
            let trashed = try fetch(FetchDescriptor<WishBookRecord>(predicate: #Predicate { $0.deletedAt != nil }))
            for book in trashed where try book.makeBook().isTrashExpired(at: now) {
                photos += try deleteBook(book)
            }
        }
        notifyAll()
        return photos
    }

    private func deleteBook(_ book: WishBookRecord) throws -> [WishPhoto] {
        let id = book.id
        let photos = try fetch(FetchDescriptor<WishPhotoRecord>(predicate: #Predicate { $0.bookID == id }))
        let removed = photos.map { $0.makePhoto() }
        photos.forEach(modelContext.delete)
        try fetch(FetchDescriptor<WishMemoryRecord>(predicate: #Predicate { $0.bookID == id })).forEach(modelContext.delete)
        try fetch(FetchDescriptor<WishRecord>(predicate: #Predicate { $0.bookID == id })).forEach(modelContext.delete)
        try fetch(FetchDescriptor<CategoryRecord>(predicate: #Predicate { $0.bookID == id })).forEach(modelContext.delete)
        try fetch(FetchDescriptor<BingoCardRecord>(predicate: #Predicate { $0.bookID == id })).forEach(modelContext.delete)
        try fetch(FetchDescriptor<BookPreferenceRecord>(predicate: #Predicate { $0.bookID == id })).forEach(modelContext.delete)
        modelContext.delete(book)
        return removed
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

    /// 思い出も一緒に削除し、Bingoのマスは空ける。使わなくなった写真を返す。
    func deleteWish(id: UUID) throws(DomainError) -> [WishPhoto] {
        var removed: [WishPhoto] = []
        try write {
            if let record = try first(#Predicate<WishRecord> { $0.id == id }) {
                try removeFromBingoCards(record)
                modelContext.delete(record)
            }
            if let memory = try first(#Predicate<WishMemoryRecord> { $0.wishID == id }) {
                modelContext.delete(memory)
            }
            let photos = try photoRecords(wishID: id)
            removed = photos.map { $0.makePhoto() }
            photos.forEach(modelContext.delete)
        }
        notify(.wishes)
        notify(.memories)
        notify(.bingoCards)
        return removed
    }

    private func removeFromBingoCards(_ wish: WishRecord) throws {
        let bookID = wish.bookID
        for record in try fetch(FetchDescriptor<BingoCardRecord>(predicate: #Predicate { $0.bookID == bookID })) {
            var card = try record.makeCard()
            guard card.placedWishIDs.contains(wish.id) else { continue }
            card.remove(wish.id)
            record.update(from: card)
        }
    }

    // MARK: - 思い出

    /// `bookID`が`nil`のときは、すべての本の思い出を流す。
    nonisolated func observeMemories(bookID: UUID?) -> AsyncThrowingStream<[WishMemory], any Error> {
        observe(.memories) { repository in
            var photos = FetchDescriptor<WishPhotoRecord>(sortBy: [SortDescriptor(\.sortIndex)])
            var memories = FetchDescriptor<WishMemoryRecord>()
            if let bookID {
                photos.predicate = #Predicate { $0.bookID == bookID }
                memories.predicate = #Predicate { $0.bookID == bookID }
            }
            let photosByWish = Dictionary(grouping: try repository.fetch(photos), by: \.wishID)
            return try repository.fetch(memories)
                .map { $0.makeMemory(photos: (photosByWish[$0.wishID] ?? []).map { $0.makePhoto() }) }
        }
    }

    /// 思い出を丸ごと置き換える。使わなくなった写真を返す。
    func save(_ memory: WishMemory) throws(DomainError) -> [WishPhoto] {
        let wishID = memory.wishID
        let bookID = memory.bookID
        var removed: [WishPhoto] = []
        try write {
            guard try first(#Predicate<WishRecord> { $0.id == wishID && $0.bookID == bookID }) != nil else {
                throw DomainError.notFound
            }
            guard memory.photos.count <= WishMemory.maximumPhotoCount else {
                throw DomainError.validation(.tooManyPhotos)
            }

            let record = try first(#Predicate<WishMemoryRecord> { $0.wishID == wishID })
            if memory.isEmpty {
                if let record { modelContext.delete(record) }
            } else if let record {
                record.update(from: memory)
            } else {
                modelContext.insert(WishMemoryRecord(memory))
            }

            var saved = Dictionary(uniqueKeysWithValues: try photoRecords(wishID: wishID).map { ($0.id, $0) })
            for (index, photo) in memory.photos.enumerated() {
                if let record = saved.removeValue(forKey: photo.id) {
                    record.sortIndex = index
                } else {
                    modelContext.insert(WishPhotoRecord(photo, in: memory, sortIndex: index))
                }
            }
            removed = saved.values.map { $0.makePhoto() }
            saved.values.forEach(modelContext.delete)
        }
        notify(.memories)
        return removed
    }

    /// すべての本の写真。使われていないファイルを探すときに使う。
    func allPhotos() throws -> [WishPhoto] {
        try fetch(FetchDescriptor<WishPhotoRecord>()).map { $0.makePhoto() }
    }

    private func photoRecords(wishID: UUID) throws -> [WishPhotoRecord] {
        try fetch(FetchDescriptor(predicate: #Predicate { $0.wishID == wishID }))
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

    func deleteCategory(id: UUID) throws(DomainError) {
        try write {
            guard let category = try first(#Predicate<CategoryRecord> { $0.id == id }) else { return }
            let otherPreset = CategoryPreset.other.rawValue
            guard category.preset != otherPreset else { throw DomainError.validation(.otherCategoryIsRequired) }

            let bookID = category.bookID
            guard let other = try first(#Predicate<CategoryRecord> { $0.bookID == bookID && $0.preset == otherPreset }) else {
                throw DomainError.notFound
            }
            for wish in try fetch(FetchDescriptor<WishRecord>(predicate: #Predicate { $0.categoryID == id })) {
                wish.categoryID = other.id
            }
            modelContext.delete(category)
        }
        // 先にWishを知らせる。逆にすると、消えたカテゴリの付いたWishが一瞬出てしまう。
        notify(.wishes)
        notify(.categories)
    }

    // MARK: - Bingo

    /// `bookID`が`nil`のときは、すべての本のBingoを流す。
    nonisolated func observeBingoCards(bookID: UUID?) -> AsyncThrowingStream<[BingoCard], any Error> {
        observe(.bingoCards) { repository in
            var descriptor = FetchDescriptor<BingoCardRecord>(sortBy: [SortDescriptor(\.createdAt)])
            if let bookID { descriptor.predicate = #Predicate { $0.bookID == bookID } }
            return try repository.fetch(descriptor).map { try $0.makeCard() }
        }
    }

    func save(_ card: BingoCard) throws(DomainError) {
        let id = card.id
        let bookID = card.bookID
        try write {
            guard try first(#Predicate<WishBookRecord> { $0.id == bookID }) != nil else {
                throw DomainError.notFound
            }
            let wishes = try fetch(FetchDescriptor<WishRecord>(predicate: #Predicate { $0.bookID == bookID }))
            guard card.placedWishIDs.isSubset(of: wishes.map(\.id)) else { throw DomainError.notFound }

            if let record = try first(#Predicate<BingoCardRecord> { $0.id == id }) {
                // 大きさは後から変えられない。マスの数だけ変わると、読み込めなくなる。
                guard record.size == card.size.rawValue, record.hasFreeCenter == card.hasFreeCenter else {
                    throw DomainError.validation(.invalidBingoLayout)
                }
                record.update(from: card)
            } else {
                modelContext.insert(BingoCardRecord(card))
            }
        }
        notify(.bingoCards)
    }

    func deleteBingoCard(id: UUID) throws(DomainError) {
        try write {
            if let record = try first(#Predicate<BingoCardRecord> { $0.id == id }) { modelContext.delete(record) }
        }
        notify(.bingoCards)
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

    private func notifyAll() {
        for subject in [Subject.books, .wishes, .categories, .memories, .bingoCards] { notify(subject) }
    }

    private func notify(_ subject: Subject) {
        for (id, observer) in observers where observer.subject == subject {
            if !observer.send(self) { observers[id] = nil }
        }
    }
}

nonisolated extension BookClient {
    static func local(_ repository: LocalRepository, photoStore: PhotoStore) -> BookClient {
        BookClient(
            observe: { repository.observeBooks() },
            save: { try await repository.save($0) },
            // 先にデータベースから外す。逆にすると、失敗したときに写真だけがなくなる。
            delete: { await photoStore.remove(try await repository.deleteBook(id: $0)) },
            deleteExpired: { await photoStore.remove(try await repository.deleteExpiredBooks(now: $0)) }
        )
    }
}

nonisolated extension WishClient {
    static func local(_ repository: LocalRepository, photoStore: PhotoStore) -> WishClient {
        WishClient(
            observeAll: { repository.observeWishes(bookID: nil) },
            observe: { repository.observeWishes(bookID: $0) },
            save: { try await repository.save($0) },
            delete: { await photoStore.remove(try await repository.deleteWish(id: $0)) }
        )
    }
}

nonisolated extension MemoryClient {
    static func local(_ repository: LocalRepository, photoStore: PhotoStore) -> MemoryClient {
        MemoryClient(
            observeAll: { repository.observeMemories(bookID: nil) },
            observe: { repository.observeMemories(bookID: $0) },
            save: { await photoStore.remove(try await repository.save($0)) }
        )
    }
}

nonisolated extension CategoryClient {
    static func local(_ repository: LocalRepository) -> CategoryClient {
        CategoryClient(
            observe: { repository.observeCategories(bookID: $0) },
            save: { try await repository.save($0) },
            delete: { try await repository.deleteCategory(id: $0) }
        )
    }
}

nonisolated extension BingoClient {
    static func local(_ repository: LocalRepository) -> BingoClient {
        BingoClient(
            observeAll: { repository.observeBingoCards(bookID: nil) },
            observe: { repository.observeBingoCards(bookID: $0) },
            save: { try await repository.save($0) },
            delete: { try await repository.deleteBingoCard(id: $0) }
        )
    }
}
