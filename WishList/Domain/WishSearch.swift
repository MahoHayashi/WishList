import Foundation

/// すべての本から、Wishの名前とカテゴリで探す。
nonisolated enum WishSearch {
    /// 本1冊分の結果。
    struct Section: Identifiable, Equatable {
        let book: WishBook
        let wishes: [Wish]
        var id: UUID { book.id }
    }

    /// 本は渡した順、Wishは作った順に並べる。
    ///
    /// 空白で区切った言葉を、すべて含むものだけを返す。大文字と小文字、全角と半角、ひらがなとカタカナは区別しない。
    static func sections(matching query: String, books: [WishBook], wishes: [Wish], categories: [Category]) -> [Section] {
        let words = normalize(query).split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return [] }

        let categoryNames = Dictionary(categories.map { ($0.id, normalize($0.name)) }, uniquingKeysWith: { first, _ in first })
        let found = wishes.filter { wish in
            let title = normalize(wish.title)
            let category = wish.categoryID.flatMap { categoryNames[$0] } ?? ""
            return words.allSatisfy { title.contains($0) || category.contains($0) }
        }
        let wishesByBook = Dictionary(grouping: found, by: \.bookID)
        return books.compactMap { book in
            wishesByBook[book.id].map { Section(book: book, wishes: WishSortOrder.created.sorted($0, categories: [])) }
        }
    }

    private static func normalize(_ text: String) -> String {
        let folded = text.folding(options: [.caseInsensitive, .widthInsensitive], locale: nil)
        return folded.applyingTransform(.hiraganaToKatakana, reverse: false) ?? folded
    }
}
