import Foundation
import SwiftData
import Testing
@testable import WishList

/// 思い出の保存と、本を完全に削除するときの関連データの削除。
struct LocalRepositoryMemoryTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    private var photoStore: PhotoStore { PhotoStore(folder: folder) }

    private func makeDependencies(at location: LocalStore.Location = .inMemory) async throws -> AppDependencies {
        AppDependencies(
            repository: await .make(container: try LocalStore.makeContainer(at: location)),
            photoStore: photoStore,
            calendarFilterClient: .preview
        )
    }

    private func current<Value: Sendable>(_ stream: AsyncThrowingStream<Value, any Error>) async throws -> Value {
        var iterator = stream.makeAsyncIterator()
        return try #require(try await iterator.next())
    }

    private func makeBook(deletedAt: Date? = nil) throws -> WishBook {
        try WishBook(
            id: UUID(), title: "本", type: .personal, themeColor: .sage, decoration: .plain, period: nil,
            createdAt: Date(timeIntervalSince1970: 0), updatedAt: Date(timeIntervalSince1970: 0), deletedAt: deletedAt
        )
    }

    private func makeWish(in book: WishBook) throws -> Wish {
        try Wish(
            id: UUID(), bookID: book.id, title: "紅葉を見に行く", sortIndex: 0,
            createdAt: Date(timeIntervalSince1970: 0), updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    /// 中身のあるファイルを置く。画像かどうかは、ここでは関係ない。
    private func makePhoto() throws -> WishPhoto {
        let photo = WishPhoto.sample()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for path in [photo.path, photo.thumbnailPath] { try Data([1]).write(to: folder.appending(path: path)) }
        return photo
    }

    private func fileCount() throws -> Int {
        try FileManager.default.contentsOfDirectory(atPath: folder.path).count
    }

    /// 本、Wish、写真2枚の思い出を保存する。
    private func saveBookWithMemory(_ book: WishBook, in dependencies: AppDependencies) async throws -> WishMemory {
        try await dependencies.bookClient.save(book)
        let wish = try makeWish(in: book)
        try await dependencies.wishClient.save(wish)
        var memory = WishMemory(for: wish)
        memory.comment = "きれいだった"
        try memory.add(try makePhoto())
        try memory.add(try makePhoto())
        memory.setRepresentative(photoID: memory.photos[1].id)
        try await dependencies.memoryClient.save(memory)
        return memory
    }

    @Test func 開き直しても思い出が残り第2版からも移せる() async throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let location = LocalStore.Location.file(folder.appending(path: "test.store"))
        let book = try makeBook()
        let wish = try makeWish(in: book)
        do {
            let schema = Schema(versionedSchema: WishListSchemaV2.self)
            let container = try ModelContainer(for: schema, configurations: ModelConfiguration(
                schema: schema, url: folder.appending(path: "test.store"), cloudKitDatabase: .none
            ))
            let context = ModelContext(container)
            context.insert(WishBookRecord(book))
            context.insert(WishRecord(wish))
            try context.save()
        }

        let dependencies = try await makeDependencies(at: location)
        #expect(try await current(dependencies.bookClient.observe()) == [book])
        #expect(try await current(dependencies.wishClient.observeAll()) == [wish])
        // 第1版から移すときだけカテゴリを足す。
        #expect(try await current(dependencies.categoryClient.observe(book.id)) == [])
        #expect(try await current(dependencies.memoryClient.observe(book.id)) == [])

        var memory = WishMemory(for: wish)
        memory.comment = "きれいだった"
        for _ in 0..<3 { try memory.add(.sample()) }
        memory.movePhoto(id: memory.photos[2].id, by: -2)
        try await dependencies.memoryClient.save(memory)

        let reopened = try await makeDependencies(at: location)
        #expect(try await current(reopened.memoryClient.observe(book.id)) == [memory])
    }

    @Test func 写真を外すとファイルも消え空にすると思い出がなくなる() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let dependencies = try await makeDependencies()
        let book = try makeBook()
        var memory = try await saveBookWithMemory(book, in: dependencies)
        #expect(try fileCount() == 4)

        memory.removePhoto(id: memory.photos[1].id)
        try await dependencies.memoryClient.save(memory)
        #expect(try fileCount() == 2)
        #expect(try await current(dependencies.memoryClient.observe(book.id)).first?.photos == memory.photos)

        memory.removePhoto(id: memory.photos[0].id)
        memory.comment = ""
        try await dependencies.memoryClient.save(memory)
        #expect(try fileCount() == 0)
        #expect(try await current(dependencies.memoryClient.observe(book.id)) == [])
    }

    @Test func Wishを削除すると思い出と写真も消える() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let dependencies = try await makeDependencies()
        let book = try makeBook()
        let memory = try await saveBookWithMemory(book, in: dependencies)
        try await dependencies.wishClient.delete(memory.wishID)
        #expect(try await current(dependencies.memoryClient.observe(book.id)) == [])
        #expect(try fileCount() == 0)

        // Wishがないと保存できない。
        await #expect(throws: DomainError.notFound) { try await dependencies.memoryClient.save(memory) }
    }

    @Test func ゴミ箱の本を削除すると関連するデータがすべて消えほかの本は残る() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let dependencies = try await makeDependencies()
        var book = try makeBook()
        let other = try makeBook()
        _ = try await saveBookWithMemory(book, in: dependencies)
        let otherMemory = try await saveBookWithMemory(other, in: dependencies)

        // ゴミ箱に入れる前は削除できない。
        let bookID = book.id
        await #expect(throws: DomainError.notFound) { try await dependencies.bookClient.delete(bookID) }
        book.deletedAt = Date(timeIntervalSince1970: 100)
        try await dependencies.bookClient.save(book)
        #expect(try fileCount() == 8)
        try await dependencies.bookClient.delete(book.id)

        #expect(try await current(dependencies.bookClient.observe()) == [other])
        #expect(try await current(dependencies.wishClient.observeAll()).map(\.bookID) == [other.id])
        #expect(try await current(dependencies.categoryClient.observe(book.id)) == [])
        #expect(try await current(dependencies.categoryClient.observe(other.id)).count == CategoryPreset.allCases.count)
        #expect(try await current(dependencies.memoryClient.observe(book.id)) == [])
        #expect(try await current(dependencies.memoryClient.observe(other.id)) == [otherMemory])
        #expect(try await current(dependencies.memoryClient.observeAll()) == [otherMemory])
        #expect(try fileCount() == 4)
    }

    @Test func ゴミ箱に入れて30日たった本だけを削除する() async throws {
        let dependencies = try await makeDependencies()
        let now = Date(timeIntervalSince1970: 100 * 86_400)
        let expired = try makeBook(deletedAt: Date(timeIntervalSince1970: 70 * 86_400))
        let recent = try makeBook(deletedAt: Date(timeIntervalSince1970: 70 * 86_400 + 1))
        let kept = try makeBook()
        for book in [expired, recent, kept] { try await dependencies.bookClient.save(book) }

        try await dependencies.bookClient.deleteExpired(now)
        #expect(Set(try await current(dependencies.bookClient.observe()).map(\.id)) == [recent.id, kept.id])
    }
}
