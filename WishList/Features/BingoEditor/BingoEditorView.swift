import SwiftUI

/// 新しいBingoを作る画面。全画面で表示する。
struct BingoEditorView: View {
    @State private var viewModel: BingoEditorViewModel
    @State private var openedCell: OpenedCell?
    @Environment(\.dismiss) private var dismiss
    private let theme: BookThemeColor
    /// 保存できたときに、Bingoのidを渡す。
    private let onSave: (UUID) -> Void

    /// Wishを選んでいるマス。
    private struct OpenedCell: Identifiable {
        let position: Int
        var id: Int { position }
    }

    init(
        viewModel: @autoclosure @escaping () -> BingoEditorViewModel,
        theme: BookThemeColor,
        onSave: @escaping (UUID) -> Void = { _ in }
    ) {
        self.onSave = onSave
        _viewModel = State(initialValue: viewModel())
        self.theme = theme
    }

    var body: some View {
        ScrollView {
            VStack(spacing: AppSpacing.cardGap) {
                layoutCard
                placementCard
            }
            .padding(.horizontal, AppSpacing.screenHorizontal)
            .padding(.vertical, AppSpacing.cardGap)
            .disabled(viewModel.isSaving)
        }
        .topBar {
            SheetHeader(
                title: "Bingoを作成",
                submitTitle: "完了",
                canSubmit: viewModel.canSave,
                close: { dismiss() },
                submit: save
            )
            .disabled(viewModel.isSaving)
        }
        .background(AppColor.background)
        .sheet(item: $openedCell) { cell in
            BingoWishPicker(
                wishes: viewModel.wishes,
                categories: viewModel.categories,
                card: viewModel.card,
                position: cell.position,
                theme: theme
            ) {
                viewModel.place($0, at: cell.position)
            }
        }
        .alert(
            "Bingoを作れませんでした",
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

    private func save() {
        Task {
            guard await viewModel.save() else { return }
            onSave(viewModel.card.id)
            dismiss()
        }
    }

    // MARK: - サイズとFREE

    private var layoutCard: some View {
        VStack(alignment: .leading, spacing: AppSpacing.cardPadding) {
            VStack(alignment: .leading, spacing: AppSpacing.formInner) {
                FormItemTitle("サイズ")
                SegmentedControl(
                    label: "サイズ",
                    options: BingoSize.allCases.map { ($0, "\($0.rawValue)×\($0.rawValue)") },
                    selection: $viewModel.size
                )
            }
            VStack(alignment: .leading, spacing: AppSpacing.formInner) {
                FormItemTitle("Freeマス")
                SegmentedControl(
                    label: "Freeマス",
                    options: [(false, "なし"), (true, "あり")],
                    selection: $viewModel.hasFreeCenter
                )
                .disabled(!viewModel.canHaveFreeCenter)
                .opacity(viewModel.canHaveFreeCenter ? 1 : 0.5)
                if !viewModel.canHaveFreeCenter {
                    note("4×4には中央のマスがないため、Freeマスは使えません。")
                }
            }
        }
        .modifier(EditorCard())
    }

    // MARK: - マス

    private var placementCard: some View {
        VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
            // 文字が大きくて横に入らないときは、縦に並べる。
            ViewThatFits(in: .horizontal) {
                HStack {
                    placementTitle
                    Spacer(minLength: AppSpacing.formInner)
                    shuffleButton
                }
                VStack(alignment: .leading, spacing: AppSpacing.formInner) {
                    placementTitle
                    shuffleButton
                }
            }
            BingoGrid(card: viewModel.card, title: viewModel.title(of:), tapCell: { openedCell = OpenedCell(position: $0) })
            if viewModel.wishes.isEmpty {
                note("この本には、まだWishがありません。先にWishListの章で追加してください。")
            } else if viewModel.card.placedCount == 0 {
                note("マスを押して、Wishを選んでください。1マス置けば作れます。")
            }
        }
        .modifier(EditorCard())
    }

    private var placementTitle: some View {
        VStack(alignment: .leading, spacing: 2) {
            FormItemTitle("マスにWishを配置")
            Text("\(viewModel.card.placedCount) / \(viewModel.card.wishCellCount) 配置ずみ")
                .font(AppFont.caption.font)
                .foregroundStyle(AppColor.textSub)
                .accessibilityLabel("\(viewModel.card.wishCellCount)マス中\(viewModel.card.placedCount)マス配置ずみ")
        }
        .fixedSize()
    }

    private var shuffleButton: some View {
        Button {
            viewModel.placeRandomly()
        } label: {
            Label("ランダム配置", systemImage: "shuffle")
                .font(AppFont.chip.font)
                .foregroundStyle(AppColor.textStrong)
                .fixedSize()
                .padding(.horizontal, AppSpacing.cardPadding)
                .frame(minHeight: AppSize.minimumTapTarget)
                .background(AppColor.bingoShuffle, in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .disabled(viewModel.wishes.isEmpty)
        .opacity(viewModel.wishes.isEmpty ? 0.5 : 1)
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(AppFont.caption.font)
            .foregroundStyle(AppColor.textSub)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct EditorCard: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(AppSpacing.cardPadding)
            .background(AppColor.surface, in: .rect(cornerRadius: AppRadius.card))
            .overlay { RoundedRectangle(cornerRadius: AppRadius.card).strokeBorder(AppColor.line) }
    }
}

#if DEBUG
private struct BingoEditorPreview: View {
    var isEmpty = false

    var body: some View {
        if let book = WishBook.samples.first, let categories = try? Category.presets(for: book.id) {
            BingoEditorView(
                viewModel: BingoEditorViewModel(
                    bookID: book.id,
                    wishes: isEmpty ? [] : Wish.detailSamples(for: book, categories: categories),
                    categories: categories,
                    bingoClient: .preview([])
                ),
                theme: book.themeColor
            )
        }
    }
}

#Preview("Wishがあるとき") { BingoEditorPreview() }

#Preview("Wishがないとき") { BingoEditorPreview(isEmpty: true) }

#Preview("文字サイズ最大") { BingoEditorPreview().dynamicTypeSize(.accessibility5) }
#endif
