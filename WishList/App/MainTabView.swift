import SwiftUI

/// 下部のタブで、本棚とカレンダーを切り替える。切り替えても、それぞれの画面の状態は残る。
///
/// Bingoのタブは、画面ができたら足す。
struct MainTabView: View {
    private enum Tab: Hashable {
        case home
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
