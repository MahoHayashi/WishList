#if DEBUG
import Foundation

nonisolated extension AppDependencies {
    /// 渡したデータを表示するだけの一式。保存はしない。
    static func preview(
        books: [WishBook] = [],
        wishes: [Wish] = [],
        categories: [Category] = [],
        memories: [WishMemory] = [],
        bingoCards: [BingoCard] = []
    ) -> AppDependencies {
        AppDependencies(
            bookClient: .preview(books),
            wishClient: .preview(wishes),
            categoryClient: .preview(categories),
            memoryClient: .preview(memories),
            bingoClient: .preview(bingoCards),
            photoClient: .preview,
            calendarFilterClient: .preview
        )
    }
}
#endif
