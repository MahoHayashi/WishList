import Foundation
import SwiftData
import Testing
@testable import WishList

/// アーカイブの保存と、前の版からの移行。
struct LocalRepositoryArchiveTests {
    private func makeClient(at location: LocalStore.Location) async throws -> (client: BookClient, container: ModelContainer) {
        let container = try LocalStore.makeContainer(at: location)
        let client = BookClient.local(
            await .make(container: container),
            photoStore: PhotoStore(folder: .temporaryDirectory.appending(path: UUID().uuidString))
        )
        return (client, container)
    }

    private func current(_ client: BookClient) async throws -> [WishBook] {
        var iterator = client.observe().makeAsyncIterator()
        return try #require(try await iterator.next())
    }

    private func makeBook(_ title: String) throws -> WishBook {
        try WishBook(
            id: UUID(), title: title, type: .personal, themeColor: .sage, decoration: .plain, period: nil,
            createdAt: Date(timeIntervalSince1970: 0), updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    @Test func 第4版から移せてアーカイブが開き直しても残る() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "test.store")
        let book = try makeBook("本")
        let card = BingoCard(
            id: UUID(), bookID: book.id, size: .three, prefersFreeCenter: true, createdAt: Date(timeIntervalSince1970: 0)
        )
        do {
            let schema = Schema(versionedSchema: WishListSchemaV4.self)
            let container = try LocalStore.open(schema, configuration: ModelConfiguration(
                schema: schema, url: url, cloudKitDatabase: .none
            ))
            let context = ModelContext(container)
            context.insert(WishBookRecord(book))
            context.insert(BingoCardRecord(card))
            try context.save()
        }

        let archivedAt = Date(timeIntervalSince1970: 100)
        do {
            let (client, container) = try await makeClient(at: .file(url))
            #expect(try await current(client) == [book])
            #expect(try ModelContext(container).fetchCount(FetchDescriptor<BingoCardRecord>()) == 1)
            try await client.setArchived(true, book, at: archivedAt)
        }

        let (reopened, _) = try await makeClient(at: .file(url))
        let archived = try #require(try await current(reopened).first)
        #expect(archived.archivedAt == archivedAt)
        #expect(archived.updatedAt == book.updatedAt)
        #expect(!archived.isOnShelf)

        // 名前を変えてもアーカイブのままで、戻すと元の本になる。
        var renamed = archived
        try renamed.rename(to: "新しい名前")
        try await reopened.save(renamed)
        #expect(try await current(reopened) == [renamed])
        try await reopened.setArchived(false, archived, at: .now)
        #expect(try await current(reopened) == [book])
    }

    @Test func 本を完全に削除すると設定も消えほかの本の設定は残る() async throws {
        let (client, container) = try await makeClient(at: .inMemory)
        let books = [try makeBook("消す本"), try makeBook("残す本")]
        for book in books {
            try await client.save(book)
            try await client.setArchived(true, book, at: Date(timeIntervalSince1970: 100))
        }
        let archived = try #require(try await current(client).first { $0.id == books[0].id })
        try await client.moveToTrash(archived, at: Date(timeIntervalSince1970: 200))
        try await client.delete(books[0].id)

        let preferences = try ModelContext(container).fetch(FetchDescriptor<BookPreferenceRecord>())
        #expect(preferences.map(\.bookID) == [books[1].id])
    }
}
