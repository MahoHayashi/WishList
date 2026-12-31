import Foundation
import SwiftData
import Testing
@testable import WishList

struct LocalRepositoryWishTests {
    private struct Clients {
        let books: BookClient
        let wishes: WishClient
        let categories: CategoryClient
    }

    private func makeClients(at location: LocalStore.Location = .inMemory) async throws -> Clients {
        let repository = await LocalRepository.make(container: try LocalStore.makeContainer(at: location))
        let photoStore = PhotoStore(folder: .temporaryDirectory)
        return Clients(
            books: .local(repository, photoStore: photoStore),
            wishes: .local(repository, photoStore: photoStore),
            categories: .local(repository)
        )
    }

    /// 今保存されている内容。
    private func current<Value: Sendable>(_ stream: AsyncThrowingStream<Value, any Error>) async throws -> Value {
        var iterator = stream.makeAsyncIterator()
        return try #require(try await iterator.next())
    }

    private func makeBook() throws -> WishBook {
        try WishBook(
            id: UUID(),
            title: "2027年に叶えたいこと",
            type: .personal,
            themeColor: .sage,
            decoration: .plain,
            period: nil,
            createdAt: Date(timeIntervalSince1970: 0),
            updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    private func makeWish(in book: WishBook, _ title: String = "紅葉を見に行く", sortIndex: Int = 0) throws -> Wish {
        try Wish(
            id: UUID(),
            bookID: book.id,
            title: title,
            sortIndex: sortIndex,
            createdAt: Date(timeIntervalSince1970: 0),
            updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    private func withStoreFile(_ body: (URL) async throws -> Void) async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try await body(folder.appending(path: "test.store"))
    }

    @Test func データベースを開き直してもWishとカテゴリが残る() async throws {
        try await withStoreFile { url in
            let clients = try await makeClients(at: .file(url))
            let book = try makeBook()
            try await clients.books.save(book)
            let categories = try await current(clients.categories.observe(book.id))
            var wish = try makeWish(in: book)
            wish.categoryID = categories.first?.id
            wish.plannedDate = LocalDate(year: 2027, month: 11, day: 3)
            wish.dueDate = LocalDate(year: 2027, month: 11, day: 30)
            wish.completedDate = LocalDate(year: 2027, month: 11, day: 4)
            try await clients.wishes.save(wish)

            let reopened = try await makeClients(at: .file(url))
            #expect(try await current(reopened.wishes.observe(book.id)) == [wish])
            #expect(try await current(reopened.categories.observe(book.id)) == categories)
        }
    }

    @Test func 本を作ると8つのカテゴリが入り保存し直しても増えない() async throws {
        let clients = try await makeClients()
        let book = try makeBook()
        try await clients.books.save(book)
        try await clients.books.save(book)

        let categories = try await current(clients.categories.observe(book.id))
        #expect(categories.map(\.preset) == CategoryPreset.allCases)
        #expect(categories.map(\.name) == ["Travel", "Food", "Hobby", "Study", "Health", "Relationship", "Shopping", "Other"])
    }

    @Test func 第1版のデータを移すと本が残りカテゴリが入る() async throws {
        try await withStoreFile { url in
            let book = try makeBook()
            do {
                let schema = Schema(versionedSchema: WishListSchemaV1.self)
                let container = try LocalStore.open(
                    schema,
                    configuration: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
                )
                let context = ModelContext(container)
                context.insert(WishBookRecord(book))
                try context.save()
            }

            let clients = try await makeClients(at: .file(url))
            #expect(try await current(clients.books.observe()) == [book])
            #expect(try await current(clients.categories.observe(book.id)).map(\.preset) == CategoryPreset.allCases)
            #expect(try await current(clients.wishes.observeAll()) == [])

            // 開き直しても、もう一度は移さない。
            let reopened = try await makeClients(at: .file(url))
            #expect(try await current(reopened.categories.observe(book.id)).count == CategoryPreset.allCases.count)
        }
    }

    @Test func 本ごとに分けて並び順に流す() async throws {
        let clients = try await makeClients()
        let book = try makeBook()
        let otherBook = try makeBook()
        try await clients.books.save(book)
        try await clients.books.save(otherBook)
        let second = try makeWish(in: book, "2番目", sortIndex: 1)
        let first = try makeWish(in: book, "1番目", sortIndex: 0)
        let other = try makeWish(in: otherBook, "別の本", sortIndex: 2)
        for wish in [second, other, first] { try await clients.wishes.save(wish) }

        #expect(try await current(clients.wishes.observe(book.id)) == [first, second])
        #expect(try await current(clients.wishes.observeAll()) == [first, second, other])
    }

    @Test func 追加と更新と削除が見ている画面に届く() async throws {
        let clients = try await makeClients()
        let book = try makeBook()
        try await clients.books.save(book)
        var updates = clients.wishes.observe(book.id).makeAsyncIterator()
        #expect(try await updates.next() == [])

        var wish = try makeWish(in: book)
        try await clients.wishes.save(wish)
        #expect(try await updates.next() == [wish])

        try wish.rename(to: "桜を見に行く")
        wish.completedDate = LocalDate(year: 2027, month: 4, day: 1)
        try await clients.wishes.save(wish)
        #expect(try await updates.next() == [wish])

        wish.completedDate = nil
        try await clients.wishes.save(wish)
        #expect(try await updates.next() == [wish])

        try await clients.wishes.delete(wish.id)
        #expect(try await updates.next() == [])
        // すでにないWishを消してもエラーにならない。
        try await clients.wishes.delete(wish.id)
    }

    @Test func 本がないときや別の本のカテゴリでは保存できない() async throws {
        let clients = try await makeClients()
        let book = try makeBook()
        let otherBook = try makeBook()
        try await clients.books.save(otherBook)
        await #expect(throws: DomainError.notFound) {
            try await clients.wishes.save(try makeWish(in: book))
        }

        try await clients.books.save(book)
        var wish = try makeWish(in: book)
        wish.categoryID = try await current(clients.categories.observe(otherBook.id)).first?.id
        let wishWithOtherCategory = wish
        await #expect(throws: DomainError.notFound) {
            try await clients.wishes.save(wishWithOtherCategory)
        }
        #expect(try await current(clients.wishes.observeAll()) == [])
    }

    @Test func 追加したカテゴリが最後に並びWishに付けられる() async throws {
        let clients = try await makeClients()
        let book = try makeBook()
        var category = try WishList.Category(id: UUID(), bookID: book.id, name: "推し活", sortIndex: 8)
        let unsaved = category
        await #expect(throws: DomainError.notFound) {
            try await clients.categories.save(unsaved)
        }

        try await clients.books.save(book)
        try await clients.categories.save(category)
        try category.rename(to: "ライブ")
        try await clients.categories.save(category)
        let saved = try await current(clients.categories.observe(book.id))
        #expect(saved.count == CategoryPreset.allCases.count + 1)
        #expect(saved.last == category)

        var wish = try makeWish(in: book)
        wish.categoryID = category.id
        try await clients.wishes.save(wish)
        #expect(try await current(clients.wishes.observe(book.id)) == [wish])
    }

    @Test func カテゴリを削除するとその本のOtherにWishが移る() async throws {
        let clients = try await makeClients()
        let book = try makeBook()
        let otherBook = try makeBook()
        try await clients.books.save(book)
        try await clients.books.save(otherBook)
        let categories = try await current(clients.categories.observe(book.id))
        let food = categories[1]
        let other = try #require(categories.first { $0.isOther })
        var moved = try makeWish(in: book, "移る", sortIndex: 0)
        moved.categoryID = food.id
        var kept = try makeWish(in: book, "そのまま", sortIndex: 1)
        kept.categoryID = categories[0].id
        for wish in [moved, kept] { try await clients.wishes.save(wish) }

        try await clients.categories.delete(food.id)
        moved.categoryID = other.id
        #expect(try await current(clients.wishes.observe(book.id)) == [moved, kept])
        #expect(try await current(clients.categories.observe(book.id)) == categories.filter { $0 != food })
        #expect(try await current(clients.categories.observe(otherBook.id)).count == CategoryPreset.allCases.count)
        // すでにないカテゴリを消してもエラーにならない。
        try await clients.categories.delete(food.id)

        await #expect(throws: DomainError.validation(.otherCategoryIsRequired)) {
            try await clients.categories.delete(other.id)
        }
        #expect(try await current(clients.categories.observe(book.id)).last == other)
    }

    @Test func 読めない日付はエラーとして伝わる() async throws {
        let container = try LocalStore.makeContainer(at: .inMemory)
        let context = ModelContext(container)
        let record = WishRecord(try makeWish(in: try makeBook()))
        record.plannedDate = "2027-02-30"
        context.insert(record)
        try context.save()

        let wishes = WishClient.local(await .make(container: container), photoStore: PhotoStore(folder: .temporaryDirectory))
        await #expect(throws: DomainError.storage) {
            try await current(wishes.observeAll())
        }
    }

    @Test func 手動の順番を決めるとその本だけ並び替わる() async throws {
        let clients = try await makeClients()
        let book = try makeBook()
        let other = try makeBook()
        for book in [book, other] { try await clients.books.save(book) }
        let wishes = try (0..<4).map { try makeWish(in: book, "Wish\($0)", sortIndex: $0) }
        let otherWish = try makeWish(in: other, sortIndex: 3)
        for wish in wishes + [otherWish] { try await clients.wishes.save(wish) }

        // 画面を開いた後に増えたWish（0番）は、最後に並ぶ。
        try await clients.wishes.reorder(book.id, [wishes[3].id, wishes[1].id, wishes[2].id])
        let reordered = try await current(clients.wishes.observe(book.id))
        #expect(reordered.map(\.id) == [wishes[3], wishes[1], wishes[2], wishes[0]].map(\.id))
        #expect(reordered.map(\.sortIndex) == [0, 1, 2, 3])
        #expect(try await current(clients.wishes.observe(other.id)) == [otherWish])
        #expect(try await current(clients.categories.observeAll()).count == CategoryPreset.allCases.count * 2)
    }
}
