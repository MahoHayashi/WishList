import SwiftUI

/// カテゴリを追加するシート。今あるカテゴリの名前を変えるときにも使う。
struct CategoryFormView: View {
    /// 保存できたときに、カテゴリのidを渡す。
    let onSave: (UUID) -> Void

    @State private var viewModel: CategoryFormViewModel
    @Environment(\.dismiss) private var dismiss

    init(viewModel: @autoclosure @escaping () -> CategoryFormViewModel, onSave: @escaping (UUID) -> Void = { _ in }) {
        _viewModel = State(initialValue: viewModel())
        self.onSave = onSave
    }

    var body: some View {
        FormSheet(
            header: SheetHeader(
                title: viewModel.isEditing ? "カテゴリの名前を変更" : "カテゴリを追加",
                titleFont: .formSheetTitle,
                submitTitle: "保存",
                canSubmit: viewModel.canSave,
                close: { dismiss() },
                submit: save
            ),
            height: 200,
            isSaving: viewModel.isSaving,
            errorMessage: $viewModel.saveErrorMessage
        ) {
            LabeledTextField(title: "カテゴリの名前", placeholder: "例：推し活", isRequired: true, text: $viewModel.name)
        }
    }

    private func save() {
        Task {
            guard let id = await viewModel.save() else { return }
            onSave(id)
            dismiss()
        }
    }
}

#if DEBUG
#Preview {
    Color.clear.sheet(isPresented: .constant(true)) {
        CategoryFormView(
            viewModel: CategoryFormViewModel(bookID: UUID(), sortIndex: 8, categoryClient: .preview([]))
        ) { _ in }
    }
}
#endif
