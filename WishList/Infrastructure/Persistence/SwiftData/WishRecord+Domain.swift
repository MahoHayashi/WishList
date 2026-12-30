import Foundation

nonisolated extension WishRecord {
    convenience init(_ wish: Wish) {
        self.init(
            id: wish.id,
            bookID: wish.bookID,
            title: wish.title,
            categoryID: wish.categoryID,
            plannedDate: wish.plannedDate?.string,
            dueDate: wish.dueDate?.string,
            completedDate: wish.completedDate?.string,
            sortIndex: wish.sortIndex,
            createdAt: wish.createdAt,
            updatedAt: wish.updatedAt
        )
    }

    /// 作成後に変わらない`id`、`bookID`、`createdAt`以外を書き換える。
    func update(from wish: Wish) {
        title = wish.title
        categoryID = wish.categoryID
        plannedDate = wish.plannedDate?.string
        dueDate = wish.dueDate?.string
        completedDate = wish.completedDate?.string
        sortIndex = wish.sortIndex
        updatedAt = wish.updatedAt
    }

    /// 保存された値が読めないときは、別の値で補わずにエラーにする。
    func makeWish() throws(DomainError) -> Wish {
        try Wish(
            id: id,
            bookID: bookID,
            title: title,
            categoryID: categoryID,
            plannedDate: Self.makeDate(plannedDate),
            dueDate: Self.makeDate(dueDate),
            completedDate: Self.makeDate(completedDate),
            sortIndex: sortIndex,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }

    private static func makeDate(_ string: String?) throws(DomainError) -> LocalDate? {
        guard let string else { return nil }
        guard let date = LocalDate(string: string) else { throw .storage }
        return date
    }
}

nonisolated extension CategoryRecord {
    convenience init(_ category: Category) {
        self.init(
            id: category.id,
            bookID: category.bookID,
            name: category.name,
            emoji: category.emoji,
            preset: category.preset?.rawValue,
            sortIndex: category.sortIndex
        )
    }

    /// 作成後に変わらない`id`、`bookID`、`preset`以外を書き換える。
    func update(from category: Category) {
        name = category.name
        emoji = category.emoji
        sortIndex = category.sortIndex
    }

    /// 保存された値が読めないときは、別の値で補わずにエラーにする。
    func makeCategory() throws(DomainError) -> Category {
        let knownPreset = preset.flatMap(CategoryPreset.init(rawValue:))
        if preset != nil, knownPreset == nil { throw .storage }
        return try Category(
            id: id,
            bookID: bookID,
            name: name,
            emoji: emoji,
            preset: knownPreset,
            sortIndex: sortIndex
        )
    }
}
