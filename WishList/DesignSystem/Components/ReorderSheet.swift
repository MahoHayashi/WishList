import SwiftUI

/// 右のつまみをドラッグして、順番を決めるシート。「保存」を押すまで反映しない。
struct ReorderSheet<Item: Identifiable, Row: View>: View {
    let title: String
    /// 読み上げに使う名前。
    let name: (Item) -> String
    let save: ([Item]) async throws -> Void
    @ViewBuilder let row: (Item) -> Row

    @State private var items: [Item]
    @State private var isSaving = false
    @State private var errorMessage: String?
    @Environment(\.dismiss) private var dismiss

    init(
        title: String,
        items: [Item],
        name: @escaping (Item) -> String,
        save: @escaping ([Item]) async throws -> Void,
        @ViewBuilder row: @escaping (Item) -> Row
    ) {
        self.title = title
        self.name = name
        self.save = save
        self.row = row
        _items = State(initialValue: items)
    }

    var body: some View {
        List {
            ForEach(items) { item in
                row(item)
                    .frame(maxWidth: .infinity, minHeight: AppSize.minimumTapTarget, alignment: .leading)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(name(item))
                    // ドラッグしなくても順番を変えられるようにする。
                    .accessibilityAction(named: "上に動かす") { move(item, by: -1) }
                    .accessibilityAction(named: "下に動かす") { move(item, by: 1) }
                    .listRowBackground(AppColor.surface)
                    .listRowSeparatorTint(AppColor.line)
            }
            .onMove { items.move(fromOffsets: $0, toOffset: $1) }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.editMode, .constant(.active))
        .topBar(background: AppColor.surface) {
            SheetHeader(
                title: title,
                titleFont: .formSheetTitle,
                submitTitle: "保存",
                close: { dismiss() },
                submit: submit
            )
            .padding(.vertical, AppSpacing.screenHorizontal)
        }
        .background(AppColor.surface)
        .disabled(isSaving)
        .interactiveDismissDisabled(isSaving)
        .presentationDragIndicator(.hidden)
        .alert(
            "保存できませんでした",
            isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
        ) {
            Button("OK") {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func move(_ item: Item, by offset: Int) {
        guard let index = items.firstIndex(where: { $0.id == item.id }), items.indices.contains(index + offset) else { return }
        items.swapAt(index, index + offset)
        AccessibilityNotification.Announcement("\(items.count)個中\(index + offset + 1)番目").post()
    }

    private func submit() {
        isSaving = true
        Task {
            defer { isSaving = false }
            do {
                try await save(items)
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

#if DEBUG
#Preview {
    Color.clear.sheet(isPresented: .constant(true)) {
        ReorderSheet(title: "本の順番", items: WishBook.samples, name: \.singleLineTitle, save: { _ in }) { book in
            Text(book.singleLineTitle)
        }
    }
}
#endif
