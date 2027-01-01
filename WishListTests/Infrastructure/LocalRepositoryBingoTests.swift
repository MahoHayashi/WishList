import Foundation
import SwiftData
import Testing
@testable import WishList

/// Bingoの保存と、Wishや本を削除したときの扱い。
struct LocalRepositoryBingoTests {
    private func makeDependencies(at location: LocalStore.Location = .inMemory) async throws -> AppDependencies {
        AppDependencies(
            repository: await .make(container: try LocalStore.makeContainer(at: location)),
            photoStore: PhotoStore(folder: .temporaryDirectory.appending(path: UUID().uuidString)),
            calendarFilterClient: .preview,
            sortPreferenceClient: .inMemory(),
            profileClient: .inMemory(),
            reminderClient: .preview(),
            reminderSettingsClient: .inMemory()
        )
    }

    private func current<Value: Sendable>(_ stream: AsyncThrowingStream<Value, any Error>) async throws -> Value {
        var iterator = stream.makeAsyncIterator()
        return try #require(try await iterator.next())
    }

    private func makeBook() throws -> WishBook {
        try WishBook(
            id: UUID(), title: "本", type: .personal, themeColor: .sage, decoration: .plain, period: nil,
            createdAt: Date(timeIntervalSince1970: 0), updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    private func makeWishes(in book: WishBook) throws -> [Wish] {
        try (0..<2).map { index in
            try Wish(
                id: UUID(), bookID: book.id, title: "Wish\(index)", sortIndex: index,
                createdAt: Date(timeIntervalSince1970: 0), updatedAt: Date(timeIntervalSince1970: 0)
            )
        }
    }

    private func makeCard(
        _ size: BingoSize = .three, free: Bool = true, wishes: [Wish], in book: WishBook, createdAt: TimeInterval = 0
    ) throws -> BingoCard {
        var card = try BingoCard(
            id: UUID(), bookID: book.id, size: size, hasFreeCenter: free,
            createdAt: Date(timeIntervalSince1970: createdAt), updatedAt: Date(timeIntervalSince1970: createdAt)
        )
        for (index, wish) in wishes.enumerated() { try card.place(wish.id, at: index * 2) }
        return card
    }

    @Test func 第3版から移せて開き直してもBingoが残る() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "test.store")
        let book = try makeBook()
        let wishes = try makeWishes(in: book)
        var memory = WishMemory(for: wishes[0])
        memory.comment = "きれいだった"
        do {
            let schema = Schema(versionedSchema: WishListSchemaV3.self)
            let container = try LocalStore.open(schema, configuration: ModelConfiguration(
                schema: schema, url: url, cloudKitDatabase: .none
            ))
            let context = ModelContext(container)
            context.insert(WishBookRecord(book))
            for wish in wishes { context.insert(WishRecord(wish)) }
            context.insert(WishMemoryRecord(memory))
            try context.save()
        }

        let dependencies = try await makeDependencies(at: .file(url))
        #expect(try await current(dependencies.bookClient.observe()) == [book])
        #expect(try await current(dependencies.wishClient.observeAll()) == wishes)
        #expect(try await current(dependencies.memoryClient.observeAll()) == [memory])
        #expect(try await current(dependencies.bingoClient.observeAll()) == [])

        let second = try makeCard(.five, wishes: [], in: book, createdAt: 2)
        var first = try makeCard(wishes: wishes, in: book, createdAt: 1)
        try await dependencies.bingoClient.save(second)
        try await dependencies.bingoClient.save(first)
        first.remove(wishes[0].id)
        first.updatedAt = Date(timeIntervalSince1970: 3)
        try await dependencies.bingoClient.save(first)

        let reopened = try await makeDependencies(at: .file(url))
        #expect(try await current(reopened.bingoClient.observe(book.id)) == [first, second])
    }

    @Test func Wishを削除するとBingoのマスが空く() async throws {
        let dependencies = try await makeDependencies()
        let book = try makeBook()
        let wishes = try makeWishes(in: book)
        try await dependencies.bookClient.save(book)
        for wish in wishes { try await dependencies.wishClient.save(wish) }
        var cards = [
            try makeCard(wishes: wishes, in: book, createdAt: 1),
            try makeCard(.four, free: false, wishes: wishes, in: book, createdAt: 2),
        ]
        for card in cards { try await dependencies.bingoClient.save(card) }

        var updates = dependencies.bingoClient.observe(book.id).makeAsyncIterator()
        #expect(try await updates.next() == cards)
        try await dependencies.wishClient.delete(wishes[0].id)
        for index in cards.indices { cards[index].remove(wishes[0].id) }
        #expect(try await updates.next() == cards)
    }

    @Test func Bingoを削除してもWishは残る() async throws {
        let dependencies = try await makeDependencies()
        let book = try makeBook()
        let wishes = try makeWishes(in: book)
        try await dependencies.bookClient.save(book)
        for wish in wishes { try await dependencies.wishClient.save(wish) }
        let card = try makeCard(wishes: wishes, in: book)
        try await dependencies.bingoClient.save(card)

        try await dependencies.bingoClient.delete(card.id)
        try await dependencies.bingoClient.delete(card.id)
        #expect(try await current(dependencies.bingoClient.observeAll()) == [])
        #expect(try await current(dependencies.wishClient.observeAll()) == wishes)
    }

    @Test func 本を削除するとその本のBingoだけが消える() async throws {
        let dependencies = try await makeDependencies()
        let book = try makeBook()
        let other = try makeBook()
        for book in [book, other] { try await dependencies.bookClient.save(book) }
        let otherCard = try makeCard(wishes: [], in: other)
        for card in [try makeCard(wishes: [], in: book), otherCard] { try await dependencies.bingoClient.save(card) }

        try await dependencies.bookClient.delete(book.id)
        #expect(try await current(dependencies.bingoClient.observeAll()) == [otherCard])
    }

    @Test func 保存できないBingoはエラーになり前の内容が残る() async throws {
        let dependencies = try await makeDependencies()
        let book = try makeBook()
        let other = try makeBook()
        let bingoClient = dependencies.bingoClient
        let card = try makeCard(wishes: [], in: book)
        await #expect(throws: DomainError.notFound) { try await bingoClient.save(card) }

        for book in [book, other] { try await dependencies.bookClient.save(book) }
        try await bingoClient.save(card)

        // 別の本のWishは置けない。
        let otherWishes = try makeWishes(in: other)
        for wish in otherWishes { try await dependencies.wishClient.save(wish) }
        let mixed = try makeCard(wishes: otherWishes, in: book)
        await #expect(throws: DomainError.notFound) { try await bingoClient.save(mixed) }

        // 作った後に大きさは変えられない。
        let resized = try BingoCard(
            id: card.id, bookID: book.id, size: .five, hasFreeCenter: true,
            createdAt: card.createdAt, updatedAt: card.updatedAt
        )
        await #expect(throws: DomainError.validation(.invalidBingoLayout)) { try await bingoClient.save(resized) }
        #expect(try await current(bingoClient.observeAll()) == [card])
    }
}
