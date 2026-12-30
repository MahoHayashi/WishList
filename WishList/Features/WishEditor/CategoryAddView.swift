import SwiftUI

/// カテゴリを追加するシート。
struct CategoryAddView: View {
    /// 保存できたときに、追加したカテゴリのidを渡す。
    let onAdd: (UUID) -> Void

    @State private var viewModel: CategoryAddViewModel
    @Environment(\.dismiss) private var dismiss

    init(viewModel: @autoclosure @escaping () -> CategoryAddViewModel, onAdd: @escaping (UUID) -> Void) {
        _viewModel = State(initialValue: viewModel())
        self.onAdd = onAdd
    }

    var body: some View {
        FormSheet(
            header: SheetHeader(
                title: "カテゴリを追加",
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
            onAdd(id)
            dismiss()
        }
    }
}

#if DEBUG
#Preview {
    Color.clear.sheet(isPresented: .constant(true)) {
        CategoryAddView(
            viewModel: CategoryAddViewModel(bookID: UUID(), sortIndex: 8, categoryClient: .preview([]))
        ) { _ in }
    }
}
#endif
