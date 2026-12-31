import SwiftUI

/// カレンダーで選んだ日に、本を選んでWishを追加するシート。
struct CalendarWishAddView: View {
    /// 保存できたときに、入力した内容を渡す。
    let onAdd: (WishAddViewModel) -> Void

    @State private var viewModel: CalendarWishAddViewModel
    @Environment(\.dismiss) private var dismiss

    init(
        viewModel: @autoclosure @escaping () -> CalendarWishAddViewModel,
        onAdd: @escaping (WishAddViewModel) -> Void
    ) {
        _viewModel = State(initialValue: viewModel())
        self.onAdd = onAdd
    }

    var body: some View {
        @Bindable var form = viewModel.form
        FormSheet(
            header: SheetHeader(
                title: "Wishを追加",
                titleFont: .formSheetTitle,
                submitTitle: "保存",
                canSubmit: form.canSave,
                close: { dismiss() },
                submit: save
            ),
            height: 700,
            isSaving: form.isSaving,
            errorMessage: $form.saveErrorMessage
        ) {
            BookPickerField(books: viewModel.books, selected: viewModel.selectedBook, select: viewModel.select(bookID:))
            LabeledTextField(
                title: "叶えたいこと",
                placeholder: "例：海の見える宿に泊まる",
                isRequired: true,
                text: $form.title
            )
            if let message = viewModel.categoryErrorMessage {
                Text(message)
                    .font(AppFont.caption.font)
                    .foregroundStyle(AppColor.accentText)
            } else if let book = viewModel.selectedBook {
                WishCategoryPicker(
                    categories: viewModel.categories,
                    selectedID: form.categoryID,
                    selectedColor: book.themeColor.cover,
                    toggle: form.toggleCategory
                )
            }
            WishDatePicker(kind: $form.dateKind, date: $form.date)
        }
        .task(id: form.bookID) { await viewModel.observeCategories() }
    }

    private func save() {
        Task {
            guard await viewModel.form.save() != nil else { return }
            onAdd(viewModel.form)
            dismiss()
        }
    }
}

/// 追加する本を選ぶ欄。押すと本の一覧がメニューで出る。
private struct BookPickerField: View {
    let books: [WishBook]
    let selected: WishBook?
    let select: (UUID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.fieldLabel) {
            HStack {
                FormItemTitle("追加する本")
                Spacer()
                RequiredBadge()
            }
            .accessibilityHidden(true)

            Menu {
                ForEach(books) { book in
                    Toggle(book.singleLineTitle, isOn: Binding(
                        get: { book.id == selected?.id },
                        set: { _ in select(book.id) }
                    ))
                }
            } label: {
                HStack(spacing: AppSpacing.formInner) {
                    if let selected {
                        Circle().fill(selected.themeColor.cover).frame(width: 14, height: 14)
                    }
                    Text(selected?.singleLineTitle ?? "本を選んでください")
                        .font(AppFont.input.font)
                        .foregroundStyle(selected == nil ? AppColor.textSub : AppColor.textStrong)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 13))
                        .foregroundStyle(AppColor.textSub)
                }
                .padding(.horizontal, AppSpacing.inputHorizontal)
                .frame(minHeight: AppSize.inputHeight)
                .background(AppColor.background, in: .rect(cornerRadius: AppRadius.input))
                .overlay { RoundedRectangle(cornerRadius: AppRadius.input).strokeBorder(AppColor.lineStrong) }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("追加する本、必須")
            .accessibilityValue(selected?.singleLineTitle ?? "未選択")
        }
    }
}

#if DEBUG
private struct CalendarWishAddPreview: View {
    var selectsBook = false

    var body: some View {
        let books = WishBook.samples
        let categories = books.first.flatMap { try? Category.presets(for: $0.id) } ?? []
        Color.clear.sheet(isPresented: .constant(true)) {
            CalendarWishAddView(
                viewModel: CalendarWishAddViewModel(
                    books: books,
                    bookID: selectsBook ? books.first?.id : nil,
                    date: LocalDate(.now, in: .current),
                    nextSortIndex: { _ in 0 },
                    wishClient: .preview([]),
                    categoryClient: .preview(categories)
                )
            ) { _ in }
        }
    }
}

#Preview("本が未選択") { CalendarWishAddPreview() }

#Preview("本を選んだとき") { CalendarWishAddPreview(selectsBook: true) }

#Preview("文字サイズ最大") { CalendarWishAddPreview(selectsBook: true).dynamicTypeSize(.accessibility5) }
#endif
