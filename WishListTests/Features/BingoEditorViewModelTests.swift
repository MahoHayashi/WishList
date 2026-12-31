import Foundation
import Testing
@testable import WishList

@MainActor
struct BingoEditorViewModelTests {
    private actor Saved {
        private(set) var cards: [BingoCard] = []
        func append(_ card: BingoCard) { cards.append(card) }
    }

    private func makeWishes(_ count: Int) throws -> [Wish] {
        try (0..<count).map {
            try Wish(id: UUID(), bookID: UUID(), title: "Wish\($0)", sortIndex: $0, createdAt: .now, updatedAt: .now)
        }
    }

    private func makeViewModel(
        wishes: [Wish], save: @escaping @Sendable (BingoCard) async throws -> Void = { _ in }
    ) -> BingoEditorViewModel {
        BingoEditorViewModel(
            bookID: UUID(), wishes: wishes, categories: [],
            bingoClient: BingoClient(
                observeAll: { AsyncThrowingStream { $0.finish() } },
                observe: { _ in AsyncThrowingStream { $0.finish() } },
                save: save,
                delete: { _ in }
            )
        )
    }

    @Test func 最初は3かける3でFREEなしの空の表() throws {
        let viewModel = makeViewModel(wishes: try makeWishes(3))
        #expect(viewModel.size == .three)
        #expect(!viewModel.hasFreeCenter)
        #expect(viewModel.card.placedCount == 0)
        #expect(!viewModel.canSave)
    }

    @Test func 四かける四ではFREEが使えず戻すと元の選択に戻る() throws {
        let viewModel = makeViewModel(wishes: [])
        viewModel.hasFreeCenter = true
        viewModel.size = .four
        #expect(!viewModel.canHaveFreeCenter)
        #expect(!viewModel.hasFreeCenter)
        viewModel.size = .five
        #expect(viewModel.canHaveFreeCenter)
        #expect(viewModel.hasFreeCenter)
    }

    @Test func 大きさを変えても置いたWishは入るだけ残る() throws {
        let wishes = try makeWishes(25)
        let viewModel = makeViewModel(wishes: wishes)
        viewModel.place(wishes[0].id, at: 2)
        viewModel.place(wishes[1].id, at: 8)
        viewModel.size = .four
        #expect(viewModel.card.placedWishIDs == [wishes[0].id, wishes[1].id])
        viewModel.size = .five
        viewModel.placeRandomly()
        #expect(viewModel.card.placedCount == 25)
        viewModel.size = .three
        #expect(viewModel.card.placedWishIDs.count == 9)
    }

    @Test func FREEをありにすると中央のWishは空いたマスに移りほかは動かない() throws {
        let wishes = try makeWishes(2)
        let viewModel = makeViewModel(wishes: wishes)
        viewModel.place(wishes[0].id, at: 4)
        viewModel.place(wishes[1].id, at: 0)
        viewModel.hasFreeCenter = true
        #expect(viewModel.card.wishIDs == [wishes[1].id, wishes[0].id, nil, nil, nil, nil, nil, nil, nil])
    }

    @Test func Wishを置いて外せる() throws {
        let wishes = try makeWishes(2)
        let viewModel = makeViewModel(wishes: wishes)
        viewModel.place(wishes[0].id, at: 0)
        // すでに置いたWishは、別のマスには置けない。
        viewModel.place(wishes[0].id, at: 1)
        #expect(viewModel.card.wishIDs[1] == nil)
        viewModel.place(wishes[1].id, at: 0)
        #expect(viewModel.card.placedWishIDs == [wishes[1].id])
        viewModel.place(nil, at: 0)
        #expect(!viewModel.canSave)
    }

    @Test func 一マス置けば保存できる() async throws {
        let wishes = try makeWishes(1)
        let saved = Saved()
        let viewModel = makeViewModel(wishes: wishes) { await saved.append($0) }
        #expect(await !viewModel.save())
        viewModel.place(wishes[0].id, at: 0)
        #expect(await viewModel.save())
        #expect(await saved.cards == [viewModel.card])
    }

    @Test func 保存に失敗すると理由を出し内容は残る() async throws {
        let wishes = try makeWishes(1)
        let viewModel = makeViewModel(wishes: wishes) { _ in throw DomainError.storage }
        viewModel.place(wishes[0].id, at: 0)
        #expect(await !viewModel.save())
        #expect(viewModel.saveErrorMessage == DomainError.storage.localizedDescription)
        #expect(viewModel.canSave)
    }
}
