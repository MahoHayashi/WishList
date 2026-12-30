import SwiftUI

/// Wishを追加するシート。
struct WishAddView: View {
    let categories: [Category]
    let theme: BookThemeColor
    /// 保存できたときに、追加したWishのidを渡す。
    let onAdd: (UUID) -> Void

    @State private var viewModel: WishAddViewModel
    @Environment(\.dismiss) private var dismiss

    init(
        viewModel: @autoclosure @escaping () -> WishAddViewModel,
        categories: [Category],
        theme: BookThemeColor,
        onAdd: @escaping (UUID) -> Void
    ) {
        _viewModel = State(initialValue: viewModel())
        self.categories = categories
        self.theme = theme
        self.onAdd = onAdd
    }

    var body: some View {
        FormSheet(
            header: SheetHeader(
                title: "Wishを追加",
                titleFont: .formSheetTitle,
                submitTitle: "保存",
                canSubmit: viewModel.canSave,
                close: { dismiss() },
                submit: save
            ),
            height: 540,
            isSaving: viewModel.isSaving,
            errorMessage: $viewModel.saveErrorMessage
        ) {
            LabeledTextField(
                title: "叶えたいこと",
                placeholder: "例：海の見える宿に泊まる",
                isRequired: true,
                text: $viewModel.title
            )
            VStack(alignment: .leading, spacing: 0) {
                itemTitle("ジャンル")
                FlowLayout {
                    ForEach(categories) { category in
                        CategoryChip(
                            title: category.displayName,
                            isSelected: category.id == viewModel.categoryID,
                            selectedColor: theme.cover
                        ) {
                            viewModel.toggleCategory(category.id)
                        }
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel("ジャンル")
            }
            VStack(alignment: .leading, spacing: AppSpacing.formInner) {
                itemTitle("日付の指定")
                SegmentedControl(
                    label: "日付の指定",
                    options: [(.none, "指定なし"), (.planned, "予定日"), (.due, "期限")],
                    selection: $viewModel.dateKind
                )
                if viewModel.dateKind != .none {
                    LocalDateField(label: viewModel.dateKind == .planned ? "予定日" : "期限", value: $viewModel.date)
                }
            }
        }
    }

    private func itemTitle(_ text: String) -> some View {
        Text(text)
            .font(AppFont.itemTitle.font)
            .foregroundStyle(AppColor.text)
            .accessibilityAddTraits(.isHeader)
    }

    private func save() {
        Task {
            guard let id = await viewModel.save() else { return }
            onAdd(id)
            dismiss()
        }
    }
}

#if DEBUG
#Preview {
    let bookID = UUID()
    let categories = (try? Category.presets(for: bookID)) ?? []
    Color.clear.sheet(isPresented: .constant(true)) {
        WishAddView(
            viewModel: WishAddViewModel(
                bookID: bookID,
                categoryID: categories.first?.id,
                sortIndex: 0,
                wishClient: .preview([])
            ),
            categories: categories,
            theme: .dustyPink
        ) { _ in }
    }
}
#endif
