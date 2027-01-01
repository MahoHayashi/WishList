import SwiftUI

/// すべての本の予定、期限、達成日を並べるカレンダー。
struct CalendarView: View {
    @State private var viewModel: CalendarViewModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var isShowingProfile = false
    private let dependencies: AppDependencies
    private let profileViewModel: ProfileViewModel
    /// 押された通知の日付。その日を開いたら`nil`に戻す。
    @Binding private var notifiedDate: LocalDate?

    init(
        dependencies: AppDependencies, profileViewModel: ProfileViewModel,
        notifiedDate: Binding<LocalDate?> = .constant(nil)
    ) {
        _notifiedDate = notifiedDate
        self.profileViewModel = profileViewModel
        self.dependencies = dependencies
        _viewModel = State(initialValue: CalendarViewModel(
            bookClient: dependencies.bookClient,
            wishClient: dependencies.wishClient,
            categoryClient: dependencies.categoryClient,
            memoryClient: dependencies.memoryClient,
            filterClient: dependencies.calendarFilterClient
        ))
    }

    var body: some View {
        NavigationStack {
            calendar
                .toolbar(.hidden, for: .navigationBar)
                .profileDestination(
                    isPresented: $isShowingProfile, viewModel: profileViewModel, photoClient: dependencies.photoClient
                )
        }
        .tint(AppColor.textStrong)
        // プロフィールを開いている間も変更を受け取れるよう、NavigationStackの外側に付ける。
        .task(id: viewModel.attempt) { await viewModel.observe() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { viewModel.refreshToday() }
        }
        .onChange(of: notifiedDate, initial: true) { _, date in
            guard let date else { return }
            isShowingProfile = false
            viewModel.showNotified(date)
            notifiedDate = nil
        }
    }

    private var calendar: some View {
        @Bindable var viewModel = viewModel
        return ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, AppSpacing.cardGap)
            .padding(.horizontal, AppSpacing.screenHorizontal)
            .padding(.bottom, AppSpacing.section)
        }
        // スクロールした内容が、時刻や電池の表示と重ならないようにする。
        .topBar {
            HStack {
                Text("Calendar")
                    .font(AppFont.screenTitle.font)
                    .foregroundStyle(AppColor.textStrong)
                    .frame(maxWidth: .infinity, minHeight: AppSize.minimumTapTarget, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                kindMenu
                AvatarButton(viewModel: profileViewModel) { isShowingProfile = true }
            }
            .padding(.horizontal, AppSpacing.screenHorizontal)
        }
        .background(AppColor.background)
        .sheet(item: $viewModel.opened) { opened in
            // idから引くことで、編集した内容がすぐに反映される。
            if let wish = viewModel.wish(id: opened.id), let book = viewModel.book(of: wish) {
                WishDetailView(
                    wish: wish,
                    memory: viewModel.memory(of: wish),
                    categories: opened.categories,
                    theme: book.themeColor,
                    dependencies: dependencies
                ) {
                    viewModel.opened = nil
                }
            }
        }
        .sheet(item: $viewModel.adding) { adding in
            CalendarWishAddView(
                viewModel: CalendarWishAddViewModel(
                    books: viewModel.availableBooks,
                    bookID: adding.bookID,
                    date: adding.date,
                    nextSortIndex: viewModel.nextWishSortIndex(in:),
                    wishClient: dependencies.wishClient,
                    categoryClient: dependencies.categoryClient
                )
            ) { form in
                viewModel.reveal(bookID: form.bookID, kind: form.dateKind, date: form.date)
            }
        }
        .alert(
            "Wishを開けませんでした",
            isPresented: Binding(
                get: { viewModel.openErrorMessage != nil },
                set: { if !$0 { viewModel.openErrorMessage = nil } }
            )
        ) {
            Button("OK") {}
        } message: {
            Text(viewModel.openErrorMessage ?? "")
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.phase {
        case .loading:
            // 端末内の読み込みはすぐ終わるため、ちらつく表示は出さない。
            EmptyView()
        case .failed(let message):
            ErrorRetryView(message: message, retry: viewModel.retry)
                .frame(maxWidth: .infinity)
        case .loaded:
            // 1冊のときは、絞り込んでも変わらない。
            if viewModel.availableBooks.count > 1 { bookChips }
            monthCard
            dayCard
        }
    }

    // MARK: - 絞り込み

    /// 予定、期限、達成のどれを出すかを選ぶメニュー。続けて選べるよう、押しても閉じない。
    private var kindMenu: some View {
        let hiddenKinds = viewModel.filter.hiddenKinds
        return Menu {
            Section("表示する項目") {
                ForEach(CalendarEvent.Kind.allCases, id: \.self) { kind in
                    Toggle(isOn: Binding(
                        get: { !viewModel.filter.hiddenKinds.contains(kind) },
                        set: { viewModel.setVisible($0, kind: kind) }
                    )) {
                        Label(kind.filterName, systemImage: kind.systemImage)
                    }
                }
            }
        } label: {
            CircleIconLabel(systemImage: "line.3.horizontal.decrease")
                .overlay(alignment: .topTrailing) {
                    // 隠している項目があることを示す。
                    if !hiddenKinds.isEmpty {
                        Circle().fill(AppColor.accentText).frame(width: 10, height: 10).padding(2)
                    }
                }
        }
        .menuActionDismissBehavior(.disabled)
        .buttonStyle(.plain)
        .accessibilityLabel("表示する項目")
        .accessibilityValue(
            hiddenKinds.isEmpty
                ? "すべて表示"
                : CalendarEvent.Kind.allCases.filter(hiddenKinds.contains).map(\.filterName).joined(separator: "、") + "を非表示"
        )
    }

    private var bookChips: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    CategoryChip(title: "すべての本", isSelected: viewModel.selectedBookID == nil) {
                        viewModel.select(bookID: nil)
                    }
                    ForEach(viewModel.availableBooks) { book in
                        CategoryChip(title: book.singleLineTitle, isSelected: viewModel.selectedBookID == book.id) {
                            viewModel.select(bookID: book.id)
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)
            .contentMargins(.horizontal, AppSpacing.screenHorizontal, for: .scrollContent)
            // 画面の端までスクロールできるように、外側の余白を打ち消す。
            .padding(.horizontal, -AppSpacing.screenHorizontal)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("本で絞り込む")
            // 前に選んだ本が画面の外にあっても、選んでいることが分かるようにする。
            .onAppear {
                if let id = viewModel.selectedBookID { proxy.scrollTo(id, anchor: .center) }
            }
        }
    }

    // MARK: - 月

    private var monthCard: some View {
        VStack(spacing: AppSpacing.formInner) {
            HStack {
                monthButton("chevron.left", label: "前の月", offset: -1)
                Spacer()
                Text(verbatim: "\(viewModel.month.year)年\(viewModel.month.month)月")
                    .font(AppFont.sectionTitle.font)
                    .foregroundStyle(AppColor.textStrong)
                    // 文字を大きくしても、年月の途中で折り返さない。
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                monthButton("chevron.right", label: "次の月", offset: 1)
            }
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: AppSpacing.calendarCell), count: 7),
                spacing: AppSpacing.calendarCell
            ) {
                ForEach(Array(["日", "月", "火", "水", "木", "金", "土"].enumerated()), id: \.offset) { index, name in
                    Text(name)
                        .font(AppFont.tag.font)
                        .foregroundStyle(index == 0 ? AppColor.accentText : index == 6 ? TagColors.calendarPlanned.text : AppColor.textSub)
                        .dynamicTypeSize(...DynamicTypeSize.xLarge)
                        .accessibilityHidden(true)
                }
                ForEach(Array(viewModel.month.calendarCells.enumerated()), id: \.offset) { _, date in
                    if let date { cell(date) } else { Color.clear }
                }
            }
        }
        .padding(AppSpacing.formInner)
        .modifier(CalendarCard())
    }

    private func cell(_ date: LocalDate) -> some View {
        CalendarDayCell(
            date: date,
            events: viewModel.events(on: date),
            photo: viewModel.photo(on: date),
            isSelected: date == viewModel.selectedDate,
            isToday: date == viewModel.today,
            photoClient: dependencies.photoClient
        ) {
            viewModel.select(date)
        }
        // 月を移ったときに、前の月の写真が一瞬残らないようにする。
        .id(date)
    }

    private func monthButton(_ systemImage: String, label: String, offset: Int) -> some View {
        Button {
            viewModel.moveMonth(by: offset)
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 15))
                .foregroundStyle(AppColor.textStrong)
                .frame(width: AppSize.minimumTapTarget, height: AppSize.minimumTapTarget)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    // MARK: - 選んだ日

    private var dayCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            // 文字が大きくて横に並ばないときは、縦に並べる。
            ViewThatFits(in: .horizontal) {
                HStack(spacing: AppSpacing.formInner) {
                    dayTitle.fixedSize()
                    Spacer(minLength: 0)
                    addButton.fixedSize()
                }
                VStack(alignment: .leading, spacing: 0) {
                    dayTitle
                    addButton
                }
            }
            if viewModel.selectedEvents.isEmpty {
                Divider().overlay(AppColor.line)
                Text(viewModel.hidesSelectedEvents ? "絞り込みで隠れているWishがあります" : "この日のWishはありません")
                    .font(AppFont.caption.font)
                    .foregroundStyle(AppColor.textSub)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, AppSpacing.section)
            }
            ForEach(viewModel.selectedEvents) { event in
                Divider().overlay(AppColor.line)
                CalendarEventRow(
                    event: event,
                    bookTitle: viewModel.book(of: event.wish)?.singleLineTitle ?? "",
                    photo: viewModel.photo(of: event),
                    photoClient: dependencies.photoClient
                ) {
                    Task { await viewModel.open(event.wish) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, AppSpacing.cardPadding)
        .padding(.vertical, AppSpacing.formInner)
        .modifier(CalendarCard())
    }

    private var dayTitle: some View {
        Text("\(viewModel.selectedDate.month)月\(viewModel.selectedDate.day)日")
            .font(AppFont.sectionTitle.font)
            .foregroundStyle(AppColor.textStrong)
            .frame(minHeight: AppSize.minimumTapTarget)
            .accessibilityAddTraits(.isHeader)
    }

    /// 追加先の本がないときは出さない。
    @ViewBuilder
    private var addButton: some View {
        if !viewModel.availableBooks.isEmpty {
            Button(action: viewModel.startAdding) {
                Label("この日にWishを追加", systemImage: "plus")
                    .font(AppFont.chip.font)
                    .foregroundStyle(AppColor.accentText)
                    .frame(minHeight: AppSize.minimumTapTarget)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }
}

private struct CalendarCard: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(AppColor.surface, in: .rect(cornerRadius: AppRadius.card))
            .overlay { RoundedRectangle(cornerRadius: AppRadius.card).strokeBorder(AppColor.line) }
    }
}

/// 選んだ日のWish1件。
private struct CalendarEventRow: View {
    let event: CalendarEvent
    let bookTitle: String
    let photo: WishPhoto?
    let photoClient: PhotoClient
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: AppSpacing.cardGap) {
                icon
                    .frame(width: 42, height: 42)
                    .clipShape(.rect(cornerRadius: AppRadius.calendarCell))
                // 文字が大きくて横に入らないときは、種類のタグを下に置く。
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: AppSpacing.formInner) {
                        texts(lineLimit: 1).fixedSize()
                        Spacer(minLength: 0)
                        tag
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        texts(lineLimit: 3)
                        tag
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.vertical, 10)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(event.wish.title)
        .accessibilityValue("\(event.kind.name)、\(bookTitle)")
        .accessibilityHint(event.wish.isCompleted ? "思い出を開きます" : "編集します")
        .accessibilityAddTraits(.isButton)
    }

    @ViewBuilder
    private var icon: some View {
        if let photo {
            PhotoView(photo: photo, maxPixelSize: 240, photoClient: photoClient)
        } else {
            Image(systemName: event.kind.systemImage)
                .font(.system(size: 17))
                .foregroundStyle(event.kind.colors.text)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(event.kind.colors.background)
        }
    }

    private func texts(lineLimit: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(event.wish.title)
                .font(AppFont.itemTitle.font)
                .foregroundStyle(AppColor.textStrong)
                .lineLimit(lineLimit)
            Text(bookTitle)
                .font(AppFont.caption.font)
                .foregroundStyle(AppColor.textSub)
                .lineLimit(1)
        }
    }

    private var tag: some View {
        Text(event.kind.name)
            .font(AppFont.tag.font)
            .foregroundStyle(event.kind.colors.text)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 10)
            .padding(.vertical, 3)
            .background(event.kind.colors.background, in: .capsule)
    }
}

#if DEBUG
nonisolated extension Wish {
    /// 今月の日付が付いたWish。予定日と期限が同じ日、写真のある達成、写真のない達成を含む。
    static func calendarSamples(for book: WishBook, today: LocalDate) -> [Wish] {
        func date(_ day: Int) -> LocalDate? { LocalDate(year: today.year, month: today.month, day: day) }
        let samples: [(String, LocalDate?, LocalDate?, LocalDate?)] = [
            ("京都の紅葉を見に行く", nil, nil, date(6)),
            ("海を見に行く", nil, nil, date(14)),
            ("年末の振り返りノートを書く", today, nil, nil),
            ("卒業旅行の宿を予約する", nil, today, nil),
            ("大掃除をする", nil, date(22), nil),
        ]
        return samples.enumerated().compactMap { index, sample in
            try? Wish(
                id: UUID(), bookID: book.id, title: sample.0,
                plannedDate: sample.1, dueDate: sample.2, completedDate: sample.3,
                sortIndex: index, createdAt: .now, updatedAt: .now
            )
        }
    }
}

private struct CalendarPreview: View {
    var body: some View {
        if let book = WishBook.samples.first {
            let wishes = Wish.calendarSamples(for: book, today: LocalDate(.now, in: .current))
            let dependencies = AppDependencies.preview(
                books: [book], wishes: wishes, memories: WishMemory.samples(for: wishes)
            )
            CalendarView(dependencies: dependencies, profileViewModel: ProfileViewModel(dependencies: dependencies))
        }
    }
}

#Preview("Wishがあるとき") { CalendarPreview() }

#Preview("本がないとき") {
    let dependencies = AppDependencies.preview()
    CalendarView(dependencies: dependencies, profileViewModel: ProfileViewModel(dependencies: dependencies))
}

#Preview("文字サイズ最大") { CalendarPreview().dynamicTypeSize(.accessibility5) }
#endif
