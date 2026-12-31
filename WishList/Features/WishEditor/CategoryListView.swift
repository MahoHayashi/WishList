import SwiftUI

/// 本のカテゴリの一覧。名前の変更と削除ができる。
struct CategoryListView: View {
    let viewModel: WishListViewModel
    let categoryClient: CategoryClient

    @State private var renamingCategory: Category?
    @State private var deletingCategory: Category?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.formInner) {
                ForEach(viewModel.categories) { category in
                    row(category)
                }
                Text("カテゴリを削除しても、Wishは消えずに「\(viewModel.otherCategoryName)」に移ります。")
                    .font(AppFont.caption.font)
                    .foregroundStyle(AppColor.textSub)
                    .padding(.top, AppSpacing.formInner)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(AppSpacing.screenHorizontal)
        }
        .topBar(background: AppColor.surface) {
            SheetHeader(
                title: "カテゴリを編集",
                titleFont: .formSheetTitle,
                submitTitle: "完了",
                canSubmit: true,
                close: { dismiss() },
                submit: { dismiss() }
            )
            .padding(.top, AppSpacing.screenHorizontal)
        }
        .background(AppColor.surface)
        .presentationDetents([.large])
        .sheet(item: $renamingCategory) { category in
            CategoryFormView(viewModel: CategoryFormViewModel(editing: category, categoryClient: categoryClient))
        }
        .categoryDeletion(of: $deletingCategory, viewModel: viewModel)
    }

    private func row(_ category: Category) -> some View {
        HStack(spacing: 0) {
            CategoryTag(category: category)
            Text("\(viewModel.wishCount(in: category))件")
                .font(AppFont.caption.font)
                .foregroundStyle(AppColor.textSub)
                .padding(.leading, AppSpacing.formInner)
                .accessibilityLabel("Wish \(viewModel.wishCount(in: category))件")
            Spacer(minLength: AppSpacing.formInner)
            iconButton("pencil", label: "\(category.name)の名前を変更") { renamingCategory = category }
            if !category.isOther {
                iconButton("trash", label: "\(category.name)を削除") { deletingCategory = category }
            }
        }
        .padding(.leading, AppSpacing.inputHorizontal)
        .frame(minHeight: AppSize.inputHeight)
        .background(AppColor.background, in: .rect(cornerRadius: AppRadius.input))
        .overlay { RoundedRectangle(cornerRadius: AppRadius.input).strokeBorder(AppColor.line) }
    }

    private func iconButton(_ systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                // ほかのアイコンだけのボタンと同じく、文字サイズの設定では大きくしない。
                .font(.system(size: 17))
                .foregroundStyle(AppColor.text)
                .frame(width: AppSize.minimumTapTarget, height: AppSize.minimumTapTarget)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

extension View {
    /// カテゴリを削除する前の確認と、失敗したときの知らせ。`category`を入れると確認を出す。
    func categoryDeletion(of category: Binding<Category?>, viewModel: WishListViewModel) -> some View {
        modifier(CategoryDeletion(category: category, viewModel: viewModel))
    }
}

private struct CategoryDeletion: ViewModifier {
    @Binding var category: Category?
    let viewModel: WishListViewModel

    @State private var errorMessage: String?

    func body(content: Content) -> some View {
        content
            .alert(
                "「\(category?.name ?? "")」を削除しますか？",
                isPresented: Binding(get: { category != nil }, set: { if !$0 { category = nil } }),
                presenting: category
            ) { category in
                Button("削除", role: .destructive) { delete(category) }
                Button("キャンセル", role: .cancel) {}
            } message: { category in
                let count = viewModel.wishCount(in: category)
                Text(count == 0
                    ? "このカテゴリのWishはありません。"
                    : "このカテゴリのWish\(count)件は「\(viewModel.otherCategoryName)」に移ります。Wishは消えません。")
            }
            // アラートを2つ同じ場所に付けないよう、エラーは背景に付ける。
            .background {
                Color.clear.alert(
                    "削除できませんでした",
                    isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
                ) {
                    Button("OK") {}
                } message: {
                    Text(errorMessage ?? "")
                }
            }
    }

    private func delete(_ category: Category) {
        Task {
            do {
                try await viewModel.delete(category)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

#if DEBUG
private struct CategoryListPreview: View {
    @State private var viewModel: WishListViewModel
    private let client: CategoryClient

    init() {
        let book = WishBook.samples.first
        let bookID = book?.id ?? UUID()
        let categories = (try? Category.presets(for: bookID)) ?? []
        let wishes = book.map { Wish.detailSamples(for: $0, categories: categories) } ?? []
        client = .preview(categories)
        _viewModel = State(initialValue: WishListViewModel(
            bookID: bookID, wishClient: .preview(wishes), categoryClient: client,
            memoryClient: .preview([]), photoClient: .preview, sortPreferenceClient: .inMemory()
        ))
    }

    var body: some View {
        CategoryListView(viewModel: viewModel, categoryClient: client)
            .task { await viewModel.observe() }
    }
}

#Preview { CategoryListPreview() }

#Preview("文字サイズ最大") { CategoryListPreview().dynamicTypeSize(.accessibility5) }
#endif
