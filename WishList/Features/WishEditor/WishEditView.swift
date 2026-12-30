import SwiftUI

/// Wishを編集するシート。
struct WishEditView: View {
    let categories: [Category]
    let theme: BookThemeColor

    @State private var viewModel: WishEditViewModel
    @State private var isConfirmingDelete = false
    @Environment(\.dismiss) private var dismiss

    init(viewModel: @autoclosure @escaping () -> WishEditViewModel, categories: [Category], theme: BookThemeColor) {
        _viewModel = State(initialValue: viewModel())
        self.categories = categories
        self.theme = theme
    }

    var body: some View {
        FormSheet(
            header: SheetHeader(
                title: "Wishを編集",
                titleFont: .formSheetTitle,
                submitTitle: "保存",
                canSubmit: viewModel.canSave,
                close: { dismiss() },
                submit: { run(viewModel.save) }
            ),
            height: viewModel.completedDate == nil ? 610 : 710,
            isSaving: viewModel.isSaving,
            errorTitle: viewModel.errorTitle,
            errorMessage: $viewModel.errorMessage
        ) {
            LabeledTextField(
                title: "叶えたいこと",
                placeholder: "例：海の見える宿に泊まる",
                isRequired: true,
                text: $viewModel.title
            )
            WishCategoryPicker(
                categories: categories,
                selectedID: viewModel.categoryID,
                selectedColor: theme.cover,
                toggle: viewModel.toggleCategory
            )
            if let completedDate = viewModel.completedDate {
                VStack(alignment: .leading, spacing: AppSpacing.formInner) {
                    FormItemTitle("達成日")
                    LocalDateField(
                        label: "達成日",
                        value: Binding(get: { completedDate }, set: { viewModel.completedDate = $0 }),
                        latest: viewModel.today
                    )
                }
            }
            WishDatePicker(kind: $viewModel.dateKind, date: $viewModel.date)
            deleteButton
        }
    }

    private var deleteButton: some View {
        Button {
            isConfirmingDelete = true
        } label: {
            Label("Wishを削除", systemImage: "trash")
                .font(AppFont.button.font)
                .foregroundStyle(AppColor.accentText)
                .frame(maxWidth: .infinity, minHeight: AppSize.inputHeight)
                .overlay {
                    RoundedRectangle(cornerRadius: AppRadius.input).strokeBorder(AppColor.accentText)
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .alert("このWishを削除しますか？", isPresented: $isConfirmingDelete) {
            Button("削除", role: .destructive) { run(viewModel.delete) }
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text("削除すると元に戻せません。")
        }
    }

    /// うまくいったら閉じる。
    private func run(_ action: @escaping () async -> Bool) {
        Task {
            if await action() { dismiss() }
        }
    }
}

#if DEBUG
#Preview {
    let bookID = UUID()
    let categories = (try? Category.presets(for: bookID)) ?? []
    if let wish = try? Wish(
        id: UUID(),
        bookID: bookID,
        title: "手打ちパスタを作る",
        categoryID: categories.first?.id,
        plannedDate: LocalDate(.now, in: .current),
        sortIndex: 0,
        createdAt: .now,
        updatedAt: .now
    ) {
        Color.clear.sheet(isPresented: .constant(true)) {
            WishEditView(
                viewModel: WishEditViewModel(wish: wish, wishClient: .preview([])),
                categories: categories,
                theme: .dustyPink
            )
        }
    }
}
#endif
