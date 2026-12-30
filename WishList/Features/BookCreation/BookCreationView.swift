import SwiftUI

/// 個人の本を作る画面。全画面で表示する。
struct BookCreationView: View {
    @State private var viewModel: BookCreationViewModel
    @Environment(\.dismiss) private var dismiss
    /// 保存できたときに、作った本のidを渡す。
    private let onCreate: (UUID) -> Void

    init(bookClient: BookClient, onCreate: @escaping (UUID) -> Void) {
        _viewModel = State(initialValue: BookCreationViewModel(bookClient: bookClient))
        self.onCreate = onCreate
    }

    var body: some View {
        ScrollView {
            form
                .padding(.horizontal, AppSpacing.screenHorizontal)
                .padding(.vertical, AppSpacing.cardGap)
        }
        .scrollDismissesKeyboard(.interactively)
        .topBar { header }
        .background(AppColor.background)
        .alert(
            "本を作れませんでした",
            isPresented: Binding(
                get: { viewModel.saveErrorMessage != nil },
                set: { if !$0 { viewModel.saveErrorMessage = nil } }
            )
        ) {
            Button("OK") {}
        } message: {
            Text(viewModel.saveErrorMessage ?? "")
        }
    }

    private var header: some View {
        HStack {
            CircleIconButton(systemImage: "xmark", label: "閉じる") { dismiss() }
            Text("本を作る")
                .font(AppFont.sheetTitle.font)
                .foregroundStyle(AppColor.textStrong)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
            Button("完了", action: save)
                .buttonStyle(.primaryNavigation)
                .disabled(!viewModel.canSave)
        }
        .disabled(viewModel.isSaving)
        .padding(.horizontal, AppSpacing.screenHorizontal)
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: AppSpacing.formItem) {
            LabeledTextField(
                title: "本のタイトル",
                placeholder: "例：2027年に叶えたいこと",
                isRequired: true,
                text: $viewModel.title
            )
            design
            decoration
            period
        }
        .padding(AppSpacing.cardPadding)
        .background(AppColor.surface, in: .rect(cornerRadius: AppRadius.card))
        .overlay { RoundedRectangle(cornerRadius: AppRadius.card).strokeBorder(AppColor.line) }
        .disabled(viewModel.isSaving)
    }

    private var design: some View {
        VStack(alignment: .leading, spacing: AppSpacing.formInner) {
            itemTitle("本のデザイン")
            HStack(spacing: 18) {
                BookCoverPreview(
                    title: viewModel.title,
                    theme: viewModel.themeColor,
                    decoration: viewModel.decoration
                )
                BookThemeColorPicker(selection: $viewModel.themeColor)
            }
        }
    }

    private var decoration: some View {
        VStack(alignment: .leading, spacing: AppSpacing.fieldLabel) {
            HStack(alignment: .firstTextBaseline) {
                itemTitle("表紙の飾り")
                Spacer()
                Text(viewModel.decoration.displayName)
                    .font(AppFont.caption.font)
                    .foregroundStyle(AppColor.textSub)
                    // 選んだ丸で読み上げるので、重ねて読まない。
                    .accessibilityHidden(true)
            }
            BookDecorationPicker(selection: $viewModel.decoration)
        }
    }

    private var period: some View {
        VStack(alignment: .leading, spacing: AppSpacing.formInner) {
            itemTitle("目標期間")
            SegmentedControl(
                label: "目標期間",
                options: [(true, "期間を決める"), (false, "期限なし")],
                selection: $viewModel.hasPeriod
            )
            if viewModel.hasPeriod {
                // 文字が大きくて横に入らないときは、縦に並べる。
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: AppSpacing.formInner) { periodFields }
                    VStack(spacing: AppSpacing.formInner) { periodFields }
                }
                if let message = viewModel.periodErrorMessage {
                    Label(message, systemImage: "exclamationmark.circle")
                        .font(AppFont.caption.font)
                        .foregroundStyle(AppColor.accentText)
                }
            }
        }
    }

    @ViewBuilder
    private var periodFields: some View {
        YearMonthField(title: "開始", value: $viewModel.periodStart)
        YearMonthField(title: "終了", value: $viewModel.periodEnd)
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
            onCreate(id)
            dismiss()
        }
    }
}

#if DEBUG
#Preview {
    BookCreationView(bookClient: .preview([])) { _ in }
}

#Preview("保存に失敗") {
    BookCreationView(bookClient: BookClient(
        observe: { AsyncThrowingStream { $0.finish() } },
        save: { _ in throw DomainError.storage }
    )) { _ in }
}

#Preview("文字サイズ最大") {
    BookCreationView(bookClient: .preview([])) { _ in }
        .dynamicTypeSize(.accessibility5)
}
#endif
