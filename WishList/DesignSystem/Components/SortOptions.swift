import SwiftUI

/// メニューに並べる、並び順の選択肢。
protocol SortOption: CaseIterable, Hashable {
    static var manual: Self { get }
    var displayName: String { get }
}

extension BookSortOrder: SortOption {
    var displayName: String {
        switch self {
        case .created: "作成日順"
        case .lastOpened: "最近開いた順"
        case .title: "タイトル順"
        case .manual: "手動並び替え"
        }
    }
}

extension WishSortOrder: SortOption {
    var displayName: String {
        switch self {
        case .created: "作成順"
        case .incompleteFirst: "未達成優先"
        case .category: "カテゴリ順"
        case .manual: "手動並び替え"
        }
    }
}

/// 並び順のメニューの中身。「手動並び替え」を選ぶと、続けて順番を決める画面を開く。
struct SortOptions<Option: SortOption>: View {
    let selection: Option
    let select: (Option) -> Void
    let editManualOrder: () -> Void

    var body: some View {
        Picker("並び替え", selection: Binding(get: { selection }, set: { option in
            select(option)
            if option == .manual { editManualOrder() }
        })) {
            ForEach(Array(Option.allCases), id: \.self) { Text($0.displayName) }
        }
        .pickerStyle(.inline)
        if selection == .manual {
            Button("順番を変える", systemImage: "arrow.up.arrow.down", action: editManualOrder)
        }
    }
}
