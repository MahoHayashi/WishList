import Foundation
import SwiftData
import Testing
@testable import WishList

struct LocalRepositoryBookTests {
    private func makeBook(
        title: String = "2027年に叶えたいこと",
        period: BookPeriod? = nil,
        createdAt: TimeInterval = 0
    ) throws -> WishBook {
        try WishBook(
            id: UUID(),
            title: title,
            type: .personal,
            themeColor: .lavender,
            decoration: .photoAndFlower,
            period: period,
            createdAt: Date(timeIntervalSince1970: createdAt),
            updatedAt: Date(timeIntervalSince1970: createdAt)
        )
    }

    private func makeClient(at location: LocalStore.Location = .inMemory) async throws -> BookClient {
        .local(await .make(container: try LocalStore.makeContainer(at: location)), photoStore: PhotoStore(folder: .temporaryDirectory))
    }

    /// 今保存されている一覧。
    private func currentBooks(_ client: BookClient) async throws -> [WishBook] {
        var iterator = client.observe().makeAsyncIterator()
        return try #require(try await iterator.next())
    }

    @Test func データベースを開き直しても本が残る() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let location = LocalStore.Location.file(folder.appending(path: "test.store"))

        let period = try BookPeriod(
            start: try #require(YearMonth(year: 2026, month: 4)),
            end: try #require(YearMonth(year: 2028, month: 3))
        )
        let books = [try makeBook(period: period), try makeBook(title: "2冊目", createdAt: 10)]

        let client = try await makeClient(at: location)
        for book in books { try await client.save(book) }

        let reopened = try await makeClient(at: location)
        #expect(try await currentBooks(reopened) == books)
    }

    @Test func 同じ本を保存すると増えずに更新される() async throws {
        let client = try await makeClient()
        var book = try makeBook()
        try await client.save(book)

        try book.rename(to: "新しい名前")
        book.themeColor = .sage
        book.updatedAt = Date(timeIntervalSince1970: 100)
        try await client.save(book)

        #expect(try await currentBooks(client) == [book])
    }

    @Test func 作成日順に並ぶ() async throws {
        let client = try await makeClient()
        let newer = try makeBook(title: "新しい本", createdAt: 200)
        let older = try makeBook(title: "古い本", createdAt: 100)
        try await client.save(newer)
        try await client.save(older)

        #expect(try await currentBooks(client) == [older, newer])
    }

    @Test func 保存すると見ているすべての画面に届く() async throws {
        let client = try await makeClient()
        var first = client.observe().makeAsyncIterator()
        var second = client.observe().makeAsyncIterator()
        #expect(try await first.next() == [])
        #expect(try await second.next() == [])

        let book = try makeBook()
        try await client.save(book)

        #expect(try await first.next() == [book])
        #expect(try await second.next() == [book])
    }

    @Test(arguments: [
        ("unknown", nil, nil),
        ("sage", "2026-04", nil),
        ("sage", "2026-13", "2027-01"),
    ] as [(String, String?, String?)])
    func 読めない値はエラーとして伝わる(themeColor: String, startMonth: String?, endMonth: String?) async throws {
        let container = try LocalStore.makeContainer(at: .inMemory)
        let context = ModelContext(container)
        context.insert(WishBookRecord(
            id: UUID(),
            title: "壊れた本",
            type: BookType.personal.rawValue,
            themeColor: themeColor,
            decoration: BookDecoration.plain.rawValue,
            startMonth: startMonth,
            endMonth: endMonth,
            createdAt: .now,
            updatedAt: .now,
            deletedAt: nil
        ))
        try context.save()

        let client = BookClient.local(await .make(container: container), photoStore: PhotoStore(folder: .temporaryDirectory))
        await #expect(throws: DomainError.storage) {
            try await currentBooks(client)
        }
    }

    @Test func 以前ゴミ箱に入れた本は本棚に戻る() async throws {
        let container = try LocalStore.makeContainer(at: .inMemory)
        let book = try makeBook()
        let record = WishBookRecord(book)
        record.deletedAt = Date(timeIntervalSince1970: 20)
        let context = ModelContext(container)
        context.insert(record)
        try context.save()

        let client = BookClient.local(
            await .make(container: container), photoStore: PhotoStore(folder: .temporaryDirectory)
        )
        #expect(try await currentBooks(client) == [book])
    }
}
