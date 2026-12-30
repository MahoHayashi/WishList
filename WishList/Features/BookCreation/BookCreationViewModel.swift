import Foundation
import Observation

/// 個人の本を作る画面と、作った本を編集する画面の入力と保存を受け持つ。
@MainActor
@Observable
final class BookCreationViewModel {
    var title = ""
    var themeColor = BookThemeColor.dustyPink
    var decoration = BookDecoration.plain
    /// `false`は「期限なし」。
    var hasPeriod = true
    var periodStart: YearMonth
    var periodEnd: YearMonth
    /// 保存に失敗したときのメッセージ。画面が閉じると`nil`に戻す。
    var saveErrorMessage: String?
    private(set) var isSaving = false

    /// 編集する本。`nil`は新しく作る。
    private let editingBook: WishBook?
    private let bookClient: BookClient
    private let now: () -> Date
    private let makeID: () -> UUID

    init(
        editing book: WishBook? = nil,
        bookClient: BookClient,
        timeZone: TimeZone = .current,
        now: @escaping () -> Date = { .now },
        makeID: @escaping () -> UUID = { UUID() }
    ) {
        editingBook = book
        self.bookClient = bookClient
        self.now = now
        self.makeID = makeID
        // 今月から12か月間。
        let thisMonth = YearMonth(now(), in: timeZone)
        periodStart = thisMonth
        periodEnd = thisMonth.adding(months: 11)

        if let book {
            title = book.title
            themeColor = book.themeColor
            decoration = book.decoration
            hasPeriod = book.period != nil
            if let period = book.period {
                periodStart = period.start
                periodEnd = period.end
            }
        }
    }

    var isEditing: Bool { editingBook != nil }

    /// 期間の間違い。問題がないときと「期限なし」のときは`nil`。
    var periodErrorMessage: String? {
        guard hasPeriod, periodEnd < periodStart else { return nil }
        return ValidationError.periodEndsBeforeStart.message
    }

    var canSave: Bool {
        !isSaving
            && !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && periodErrorMessage == nil
    }

    /// 本を保存し、そのidを返す。保存できなかったときは`nil`を返し、理由を`saveErrorMessage`に入れる。
    func save() async -> UUID? {
        // 続けて押されても、同じ本を2冊作らない。
        guard canSave else { return nil }
        isSaving = true
        defer { isSaving = false }

        do {
            let book = try makeBook()
            try await bookClient.save(book)
            return book.id
        } catch {
            saveErrorMessage = error.localizedDescription
            return nil
        }
    }

    private func makeBook() throws -> WishBook {
        let savedAt = now()
        let period = hasPeriod ? try BookPeriod(start: periodStart, end: periodEnd) : nil
        guard var book = editingBook else {
            return try WishBook(
                id: makeID(),
                title: title,
                type: .personal,
                themeColor: themeColor,
                decoration: decoration,
                period: period,
                createdAt: savedAt,
                updatedAt: savedAt
            )
        }
        try book.rename(to: title)
        book.themeColor = themeColor
        book.decoration = decoration
        book.period = period
        book.updatedAt = savedAt
        return book
    }
}
