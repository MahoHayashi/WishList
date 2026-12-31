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

    var body: some View {
        // iOS 26以降は、標準のタブバーがデザインと同じ浮いたカプセルになる。
        TabView(selection: $selection) {
            HomeView(dependencies: dependencies)
                .tabItem { Label("Home", systemImage: "book") }
                .tag(Tab.home)
            BingoListView(dependencies: dependencies)
                .tabItem { Label("Bingo", systemImage: "square.grid.3x3") }
                .tag(Tab.bingo)
            CalendarView(dependencies: dependencies)
                .tabItem { Label("Calendar", systemImage: "calendar") }
                .tag(Tab.calendar)
        }
        .tint(AppColor.accentText)
    }
}

#if DEBUG
#Preview {
    let books = WishBook.samples
    MainTabView(dependencies: .preview(books: books, wishes: Wish.samples(for: books)))
}
#endif
