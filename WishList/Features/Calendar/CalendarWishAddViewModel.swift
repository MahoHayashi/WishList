import Foundation
import Observation

/// カレンダーで選んだ日にWishを追加するシートを受け持つ。
///
/// Wishの入力と保存は`WishAddViewModel`に任せ、ここでは追加する本と、その本のカテゴリを扱う。
@MainActor
@Observable
final class CalendarWishAddViewModel {
    let form: WishAddViewModel
    /// 追加できる本。
    let books: [WishBook]
    /// 選んだ本のカテゴリ。読み終わるまでは空。
    private(set) var categories: [Category] = []
    private(set) var categoryErrorMessage: String?

    private let nextSortIndex: (_ bookID: UUID) -> Int
    private let categoryClient: CategoryClient

    /// - Parameters:
    ///   - bookID: 最初に選んでおく本。`nil`のときは、選ぶまで保存できない。
    ///   - date: 予定日の初期値。
    ///   - nextSortIndex: 本の最後に追加するための並び順。
    init(
        books: [WishBook],
        bookID: UUID?,
        date: LocalDate,
        nextSortIndex: @escaping (_ bookID: UUID) -> Int,
        wishClient: WishClient,
        categoryClient: CategoryClient
    ) {
        self.books = books
        self.nextSortIndex = nextSortIndex
        self.categoryClient = categoryClient
        form = WishAddViewModel(
            bookID: bookID,
            categoryID: nil,
            sortIndex: bookID.map(nextSortIndex) ?? 0,
            plannedDate: date,
            wishClient: wishClient
        )
    }

    var selectedBook: WishBook? { books.first { $0.id == form.bookID } }

    func select(bookID: UUID) {
        guard bookID != form.bookID else { return }
        // 前の本のカテゴリを、違う本のWishに付けないようにする。
        categories = []
        form.move(to: bookID, sortIndex: nextSortIndex(bookID))
    }

    /// 選んだ本のカテゴリを受け取り続ける。本を変えたら、呼び直す。
    func observeCategories() async {
        guard let bookID = form.bookID else { return }
        categoryErrorMessage = nil
        do {
            for try await categories in categoryClient.observe(bookID) {
                guard bookID == form.bookID else { return }
                self.categories = categories
            }
        } catch is CancellationError {
            // 本を変えたか、シートを閉じたときの正常な終了
        } catch {
            categoryErrorMessage = error.localizedDescription
        }
    }
}
