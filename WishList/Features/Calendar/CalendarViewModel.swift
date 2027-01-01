import Foundation
import Observation

/// すべての本の予定、期限、達成日を並べるカレンダーを受け持つ。
@MainActor
@Observable
final class CalendarViewModel {
    enum Phase: Equatable {
        case loading
        case loaded
        case failed(message: String)
    }

    /// 開いているWishと、その本のカテゴリ。
    struct Opened: Identifiable {
        let id: UUID
        let categories: [Category]
    }

    /// 開いている追加のシート。
    struct Adding: Identifiable {
        let id = UUID()
        /// 最初に選んでおく本。
        let bookID: UUID?
        let date: LocalDate
    }

    /// 本、Wish、思い出がすべてそろうまでは`loading`。
    private(set) var phase = Phase.loading
    /// 表示している月。
    private(set) var month: YearMonth
    private(set) var selectedDate: LocalDate
    private(set) var today: LocalDate
    /// 値を変えると、画面が購読をやり直す。
    private(set) var attempt = 0
    var opened: Opened?
    var adding: Adding?
    private(set) var filter: CalendarFilter
    /// すべての本。
    var availableBooks: [WishBook] { books ?? [] }
    /// Wishを開けなかったときのメッセージ。画面が閉じると`nil`に戻す。
    var openErrorMessage: String?

    private var books: [WishBook]?
    private var wishes: [Wish]?
    private var memories: [UUID: WishMemory]?
    /// マスごとに全部のWishを調べないよう、変更があったときにまとめて作る。
    private var eventsByDate: [LocalDate: [CalendarEvent]] = [:]
    /// 絞り込みで隠れている予定がある日。
    private var datesWithHiddenEvents: Set<LocalDate> = []
    private let bookClient: BookClient
    private let wishClient: WishClient
    private let categoryClient: CategoryClient
    private let memoryClient: MemoryClient
    private let filterClient: CalendarFilterClient
    private let timeZone: TimeZone

    init(
        bookClient: BookClient,
        wishClient: WishClient,
        categoryClient: CategoryClient,
        memoryClient: MemoryClient,
        filterClient: CalendarFilterClient,
        timeZone: TimeZone = .current,
        now: Date = .now
    ) {
        self.bookClient = bookClient
        self.wishClient = wishClient
        self.categoryClient = categoryClient
        self.memoryClient = memoryClient
        self.filterClient = filterClient
        filter = filterClient.load()
        self.timeZone = timeZone
        let today = LocalDate(now, in: timeZone)
        self.today = today
        selectedDate = today
        month = today.yearMonth
    }

    // MARK: - 表示する内容

    var selectedEvents: [CalendarEvent] { events(on: selectedDate) }

    func events(on date: LocalDate) -> [CalendarEvent] {
        eventsByDate[date] ?? []
    }

    /// その日に達成したWishの代表の写真。何件もあるときは、最初に見つかった1枚。
    func photo(on date: LocalDate) -> WishPhoto? {
        events(on: date).lazy.compactMap(self.photo(of:)).first
    }

    func photo(of event: CalendarEvent) -> WishPhoto? {
        event.kind == .completed ? memories?[event.wish.id]?.representativePhoto : nil
    }

    func book(of wish: Wish) -> WishBook? { books?.first { $0.id == wish.bookID } }

    /// 絞り込んでいる本。選んだ本が削除されたら、すべての本に戻る。
    var selectedBookID: UUID? {
        availableBooks.contains { $0.id == filter.bookID } ? filter.bookID : nil
    }

    var hidesSelectedEvents: Bool { datesWithHiddenEvents.contains(selectedDate) }

    /// 本の最後にWishを追加するときの並び順。
    func nextWishSortIndex(in bookID: UUID) -> Int {
        ((wishes ?? []).filter { $0.bookID == bookID }.map(\.sortIndex).max() ?? -1) + 1
    }

    func wish(id: UUID) -> Wish? { wishes?.first { $0.id == id } }

    func memory(of wish: Wish) -> WishMemory { memories?[wish.id] ?? WishMemory(for: wish) }

    // MARK: - 操作

    /// アプリに戻ったときに、日付が変わっていれば今日を進める。今日を選んでいたら、選ぶ日も進める。
    func refreshToday(now: Date = .now) {
        let newToday = LocalDate(now, in: timeZone)
        guard newToday != today else { return }
        if selectedDate == today {
            selectedDate = newToday
            month = newToday.yearMonth
        }
        today = newToday
    }

    func select(_ date: LocalDate) {
        selectedDate = date
    }

    /// 前（負の数）か後ろの月に移る。その月に今日があれば今日、なければ1日を選ぶ。
    func moveMonth(by offset: Int) {
        month = month.adding(months: offset)
        if month == today.yearMonth {
            selectedDate = today
        } else if let first = LocalDate(year: month.year, month: month.month, day: 1) {
            selectedDate = first
        }
    }

    /// 1冊に絞り込む。`nil`はすべての本。
    func select(bookID: UUID?) {
        filter.bookID = bookID
        applyFilter()
    }

    func setVisible(_ isVisible: Bool, kind: CalendarEvent.Kind) {
        if isVisible { filter.hiddenKinds.remove(kind) } else { filter.hiddenKinds.insert(kind) }
        applyFilter()
    }

    /// 選んでいる日にWishを追加するシートを開く。違う本に入れないよう、本が決まらないときは未選択にする。
    func startAdding() {
        let onlyBook = availableBooks.count == 1 ? availableBooks.first?.id : nil
        adding = Adding(bookID: selectedBookID ?? onlyBook, date: selectedDate)
    }

    /// 追加したWishが見えるように、その日へ移り、隠している絞り込みを外す。
    func reveal(bookID: UUID?, kind: WishDateKind, date: LocalDate) {
        let eventKind: CalendarEvent.Kind
        switch kind {
        case .none: return
        case .planned: eventKind = .planned
        case .due: eventKind = .due
        }
        selectedDate = date
        month = date.yearMonth
        if selectedBookID != bookID { filter.bookID = nil }
        filter.hiddenKinds.remove(eventKind)
        applyFilter()
    }

    /// 押された通知の日を開く。知らせたWishが隠れないよう、絞り込みを外す。
    func showNotified(_ date: LocalDate) {
        opened = nil
        adding = nil
        selectedDate = date
        month = date.yearMonth
        filter.bookID = nil
        filter.hiddenKinds.subtract([.planned, .due])
        applyFilter()
    }

    private func applyFilter() {
        filterClient.save(filter)
        update()
    }

    /// 編集に使うカテゴリを読んでから、Wishを開く。
    func open(_ wish: Wish) async {
        do {
            for try await categories in categoryClient.observe(wish.bookID) {
                opened = Opened(id: wish.id, categories: categories)
                return
            }
        } catch {
            openErrorMessage = error.localizedDescription
        }
    }

    // MARK: - 購読

    /// 本、Wish、思い出の変更を受け取り続ける。画面が閉じると終わる。
    func observe() async {
        do {
            // どれかが失敗したら、残りも止める。
            try await withThrowingTaskGroup(of: Void.self) { group in
                group.addTask { try await self.observeBooks() }
                group.addTask { try await self.observeWishes() }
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
        books = nil
        wishes = nil
        memories = nil
        attempt += 1
    }

    private func observeBooks() async throws {
        for try await books in bookClient.observe() {
            self.books = books
            update()
        }
    }

    private func observeWishes() async throws {
        for try await wishes in wishClient.observeAll() {
            self.wishes = wishes
            update()
        }
    }

    private func observeMemories() async throws {
        for try await memories in memoryClient.observeAll() {
            self.memories = Dictionary(uniqueKeysWithValues: memories.map { ($0.wishID, $0) })
            update()
        }
    }

    private func update() {
        guard let books, let wishes, memories != nil else { return }
        let bookIDs = Set(books.map(\.id))
        let selectedBookID = selectedBookID
        let all = CalendarEventBuilder.eventsByDate(wishes: wishes.filter { bookIDs.contains($0.bookID) })
        eventsByDate = all
            .mapValues { events in
                events.filter { event in
                    (selectedBookID == nil || event.wish.bookID == selectedBookID)
                        && !filter.hiddenKinds.contains(event.kind)
                }
            }
            .filter { !$0.value.isEmpty }
        datesWithHiddenEvents = Set(all.filter { $0.value.count != eventsByDate[$0.key, default: []].count }.keys)
        phase = .loaded
    }
}
