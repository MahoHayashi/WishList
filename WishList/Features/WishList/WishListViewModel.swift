import CoreGraphics
import Foundation
import Observation

/// 本の「WishList」の章を受け持つ。カテゴリでの絞り込みと、ページの分け方を決める。
@MainActor
@Observable
final class WishListViewModel {
    enum Phase: Equatable {
        case loading
        case loaded
        case failed(message: String)
    }

    /// Wish、カテゴリ、思い出がすべてそろうまでは`loading`。
    private(set) var phase = Phase.loading
    private(set) var categories: [Category] = []
    /// 絞り込んでいるカテゴリ。`nil`は「すべて」。
    private(set) var selectedCategoryID: UUID?
    private(set) var sortOrder: WishSortOrder
    /// 値を変えると、画面が購読をやり直す。
    private(set) var attempt = 0
    /// 達成の切り替えに失敗したときのメッセージ。画面が閉じると`nil`に戻す。
    var completionErrorMessage: String?
    /// この画面で達成にした回数。増えたときに、軽く振動させる。
    private(set) var completionCount = 0
    /// 出しているお祝いの番号。本のWishを全部達成するたびに変わる。`nil`は出していない。
    private(set) var celebration: Int?

    private var wishes: [Wish]?
    /// 44ptの正方形に、細長い写真を切り抜いて出しても粗くならない大きさ。
    private static let rowPhotoPixelSize = 240
    private var hasCategories = false
    private var memories: [UUID: WishMemory]?
    /// 一覧の行に出す小さい写真。ページをめくる間の画像にも描けるよう、先に読み込んでおく。
    private var rowPhotos: [WishPhoto: CGImage] = [:]
    private var requestedPage = 0
    private var pageSize = 6
    /// 追加したばかりのWish。一覧に届いたら、そのページを開く。
    private var wishToReveal: UUID?
    private let bookID: UUID
    private let wishClient: WishClient
    private let categoryClient: CategoryClient
    private let memoryClient: MemoryClient
    private let photoClient: PhotoClient
    private let sortPreferenceClient: SortPreferenceClient
    private let timeZone: TimeZone
    private let now: () -> Date
    /// 達成を保存している途中のWish。
    private var savingWishIDs: Set<UUID> = []
    private var celebrationCount = 0

    init(
        bookID: UUID,
        wishClient: WishClient,
        categoryClient: CategoryClient,
        memoryClient: MemoryClient,
        photoClient: PhotoClient,
        sortPreferenceClient: SortPreferenceClient,
        timeZone: TimeZone = .current,
        now: @escaping () -> Date = { .now }
    ) {
        self.timeZone = timeZone
        self.now = now
        self.bookID = bookID
        self.wishClient = wishClient
        self.categoryClient = categoryClient
        self.memoryClient = memoryClient
        self.photoClient = photoClient
        self.sortPreferenceClient = sortPreferenceClient
        sortOrder = sortPreferenceClient.load().wishOrders[bookID] ?? .created
    }

    // MARK: - 表示する内容

    /// 絞り込みに関係なく、本全体の進捗。
    var progress: WishProgress { WishProgress(wishes: wishes ?? []) }

    /// 絞り込んで並べ替えたWishを、1ページ分ずつに分けたもの。Wishがないときも、空の1ページがある。
    var pages: [[Wish]] {
        let filtered = sortOrder.sorted(
            (wishes ?? []).filter { selectedCategoryID == nil || $0.categoryID == selectedCategoryID },
            categories: categories
        )
        guard !filtered.isEmpty else { return [[]] }
        return stride(from: 0, to: filtered.count, by: pageSize).map { start in
            Array(filtered[start..<min(start + pageSize, filtered.count)])
        }
    }

    /// 今のページ。0から数える。件数が減ってページがなくなったら、最後のページにする。
    var currentPage: Int { min(requestedPage, pages.count - 1) }

    /// 手動で決めた順の、本のすべてのWish。
    var manuallySortedWishes: [Wish] { WishSortOrder.manual.sorted(wishes ?? [], categories: []) }

    /// 次に追加するWishとカテゴリの並び順。最後に並べる。
    var nextWishSortIndex: Int { ((wishes ?? []).map(\.sortIndex).max() ?? -1) + 1 }
    var nextCategorySortIndex: Int { (categories.map(\.sortIndex).max() ?? -1) + 1 }

    func category(of wish: Wish) -> Category? {
        categories.first { $0.id == wish.categoryID }
    }

    func wish(id: UUID) -> Wish? {
        wishes?.first { $0.id == id }
    }

    /// まだ何も残していないWishには、空の思い出を返す。
    func memory(of wish: Wish) -> WishMemory {
        memories?[wish.id] ?? WishMemory(for: wish)
    }

    /// 達成済みのWishの行に出す代表の写真。
    func rowPhoto(of wish: Wish) -> CGImage? {
        guard wish.isCompleted, let photo = memories?[wish.id]?.representativePhoto else { return nil }
        return rowPhotos[photo]
    }

    // MARK: - 操作

    /// 絞り込みを変え、最初のページに戻す。
    func select(categoryID: UUID?) {
        selectedCategoryID = categoryID
        requestedPage = 0
    }

    /// 並び順を変え、最初のページに戻す。
    func setSortOrder(_ order: WishSortOrder) {
        sortOrder = order
        requestedPage = 0
        sortPreferenceClient.update { $0.wishOrders[bookID] = order }
    }

    func reorder(_ wishes: [Wish]) async throws {
        try await wishClient.reorder(bookID, wishes.map(\.id))
    }

    /// 範囲の外を指定しても、最初か最後のページで止まる。
    func goToPage(_ page: Int) {
        requestedPage = min(max(page, 0), pages.count - 1)
    }

    /// 1ページに入る件数を、画面の高さに合わせて変える。見ていたWishがあるページにとどまる。
    func setPageSize(_ newSize: Int) {
        let newSize = max(newSize, 1)
        guard newSize != pageSize else { return }
        let firstVisibleIndex = currentPage * pageSize
        pageSize = newSize
        goToPage(firstVisibleIndex / newSize)
    }

    /// 追加したWishのあるページを開く。絞り込みで隠れるときは「すべて」に戻す。
    func reveal(wishID: UUID) {
        wishToReveal = wishID
        revealIfPossible()
    }

    private func revealIfPossible() {
        guard let wishToReveal, let wish = wishes?.first(where: { $0.id == wishToReveal }) else { return }
        if selectedCategoryID != nil, wish.categoryID != selectedCategoryID { select(categoryID: nil) }
        if let page = pages.firstIndex(where: { $0.contains(wish) }) { goToPage(page) }
        self.wishToReveal = nil
    }

    /// 未達成なら今日の日付で達成にし、達成済みなら未達成に戻す。
    func toggleCompletion(wishID: UUID) async {
        // 保存が終わる前に続けて押されても、古い状態で上書きしない。
        guard !savingWishIDs.contains(wishID), var wish = wishes?.first(where: { $0.id == wishID }) else { return }
        savingWishIDs.insert(wishID)
        defer { savingWishIDs.remove(wishID) }

        wish.toggleCompletion(now: now(), timeZone: timeZone)
        do {
            try await wishClient.save(wish)
            guard wish.isCompleted else {
                celebration = nil
                return
            }
            completionCount += 1
            // 絞り込みに関係なく、本全体で数える。保存した内容はまだ一覧に届いていないことがある。
            if (wishes ?? []).allSatisfy({ $0.isCompleted || $0.id == wishID }) {
                celebrationCount += 1
                celebration = celebrationCount
            }
        } catch {
            completionErrorMessage = error.localizedDescription
        }
    }

    /// お祝いを片付ける。その間にもう一度全部達成していたら、新しいほうは残す。
    func finishCelebration(_ celebration: Int) {
        if self.celebration == celebration { self.celebration = nil }
    }

    // MARK: - カテゴリの削除

    func wishCount(in category: Category) -> Int {
        (wishes ?? []).count { $0.categoryID == category.id }
    }

    /// 削除したカテゴリのWishの移動先。名前は変えられていることがある。
    var otherCategoryName: String {
        categories.first(where: \.isOther)?.displayName ?? CategoryPreset.other.name
    }

    func delete(_ category: Category) async throws {
        try await categoryClient.delete(category.id)
    }

    // MARK: - 購読

    /// Wish、カテゴリ、思い出の変更を受け取り続ける。画面が閉じると終わる。
    func observe() async {
        do {
            // どちらかが失敗したら、もう片方も止める。
            try await withThrowingTaskGroup(of: Void.self) { group in
                group.addTask { try await self.observeWishes() }
                group.addTask { try await self.observeCategories() }
                group.addTask { try await self.observeMemories() }
                // waitForAllは、失敗しても残りが終わるまで待ち続けるので使わない。
                for try await _ in group {}
            }
        } catch is CancellationError {
            // 画面を閉じたときの正常な終了
        } catch {
            phase = .failed(message: error.localizedDescription)
        }
    }

    func retry() {
        phase = .loading
        wishes = nil
        hasCategories = false
        memories = nil
        attempt += 1
    }

    private func observeWishes() async throws {
        for try await wishes in wishClient.observe(bookID) {
            self.wishes = wishes
            revealIfPossible()
            showIfReady()
        }
    }

    private func observeCategories() async throws {
        for try await categories in categoryClient.observe(bookID) {
            self.categories = categories
            hasCategories = true
            // 絞り込んでいたカテゴリがなくなったら、「すべて」に戻す。
            if let selectedCategoryID, !categories.contains(where: { $0.id == selectedCategoryID }) {
                select(categoryID: nil)
            }
            showIfReady()
        }
    }

    private func observeMemories() async throws {
        for try await memories in memoryClient.observe(bookID) {
            self.memories = Dictionary(uniqueKeysWithValues: memories.map { ($0.wishID, $0) })
            showIfReady()
            await loadRowPhotos()
        }
    }

    private func loadRowPhotos() async {
        let photos = Set((memories ?? [:]).values.compactMap(\.representativePhoto))
        rowPhotos = rowPhotos.filter { photos.contains($0.key) }
        for photo in photos where rowPhotos[photo] == nil {
            // 読めない写真があっても、一覧は花のスタンプで使えるようにする。思い出の画面では理由を出す。
            rowPhotos[photo] = try? await photoClient.load(photo, Self.rowPhotoPixelSize)
        }
    }

    private func showIfReady() {
        if wishes != nil, hasCategories, memories != nil { phase = .loaded }
    }
}
