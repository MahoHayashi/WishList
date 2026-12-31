import SwiftUI

/// 下部のタブで、本棚、Bingoの一覧、カレンダーを切り替える。切り替えても、それぞれの画面の状態は残る。
struct MainTabView: View {
    private enum Tab: Hashable {
        case home
        case bingo
        case calendar
    }

    let dependencies: AppDependencies

    @State private var selection = Tab.home
    /// どのタブのアバターにも、変更がすぐに反映されるように1つだけ作る。
    @State private var profileViewModel: ProfileViewModel

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
        _profileViewModel = State(initialValue: ProfileViewModel(dependencies: dependencies))
    }

    var body: some View {
        // iOS 26以降は、標準のタブバーがデザインと同じ浮いたカプセルになる。
        TabView(selection: $selection) {
            HomeView(dependencies: dependencies, profileViewModel: profileViewModel)
                .tabItem { Label("Home", systemImage: "book") }
                .tag(Tab.home)
            BingoListView(dependencies: dependencies, profileViewModel: profileViewModel)
                .tabItem { Label("Bingo", systemImage: "square.grid.3x3") }
                .tag(Tab.bingo)
            CalendarView(dependencies: dependencies, profileViewModel: profileViewModel)
                .tabItem { Label("Calendar", systemImage: "calendar") }
                .tag(Tab.calendar)
        }
        .tint(AppColor.accentText)
        .task(id: profileViewModel.profile.photo) { await profileViewModel.loadPhoto() }
    }
}

#if DEBUG
#Preview {
    let books = WishBook.samples
    MainTabView(dependencies: .preview(books: books, wishes: Wish.samples(for: books)))
}
#endif
