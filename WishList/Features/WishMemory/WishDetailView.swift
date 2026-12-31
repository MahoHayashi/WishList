import SwiftUI

/// 開いているWish。シートに渡すために使う。
struct OpenedWish: Identifiable {
    let id: UUID
}

/// 一覧やカレンダーでWishを押したときに開くシートの中身。
///
/// 達成済みなら思い出、未達成なら編集を出す。
struct WishDetailView: View {
    let wish: Wish
    let memory: WishMemory
    /// Wishのある本のカテゴリ。
    let categories: [Category]
    let theme: BookThemeColor
    let dependencies: AppDependencies
    let onDelete: () -> Void

    var body: some View {
        if wish.isCompleted {
            WishMemoryView(
                wish: wish,
                memory: memory,
                category: categories.first { $0.id == wish.categoryID },
                photoClient: dependencies.photoClient
            ) {
                editor
            }
        } else {
            editor
        }
    }

    private var editor: some View {
        WishEditView(
            viewModel: WishEditViewModel(
                wish: wish,
                memory: memory,
                wishClient: dependencies.wishClient,
                memoryClient: dependencies.memoryClient,
                photoClient: dependencies.photoClient
            ),
            categories: categories,
            theme: theme,
            photoClient: dependencies.photoClient,
            onDelete: onDelete
        )
    }
}
