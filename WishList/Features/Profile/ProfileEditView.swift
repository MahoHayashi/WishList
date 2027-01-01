import PhotosUI
import SwiftUI

/// 名前と写真を変えるシート。
struct ProfileEditView: View {
    let onSave: (UserProfile) -> Void

    @State private var viewModel: ProfileEditViewModel
    @State private var selection: PhotosPickerItem?
    @Environment(\.dismiss) private var dismiss

    init(viewModel: @autoclosure @escaping () -> ProfileEditViewModel, onSave: @escaping (UserProfile) -> Void) {
        _viewModel = State(initialValue: viewModel())
        self.onSave = onSave
    }

    var body: some View {
        FormSheet(
            header: SheetHeader(
                title: "プロフィールを編集",
                titleFont: .formSheetTitle,
                submitTitle: "保存",
                canSubmit: !viewModel.isAddingPhoto,
                close: { dismiss() },
                submit: {
                    onSave(viewModel.draft)
                    dismiss()
                }
            ),
            height: 330,
            isSaving: viewModel.isAddingPhoto,
            errorTitle: "写真を追加できませんでした",
            errorMessage: $viewModel.errorMessage
        ) {
            HStack(spacing: AppSpacing.cardPadding) {
                AvatarView(
                    initial: viewModel.draft.initial,
                    photo: viewModel.photoImage,
                    frameColor: viewModel.frameColor,
                    size: AppSize.profileAvatar,
                    frameWidth: 5
                )
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    PhotosPicker(selection: $selection, matching: .images) { [isAdding = viewModel.isAddingPhoto] in
                        PickerLabel(isAdding: isAdding)
                    }
                    .buttonStyle(.plain)
                    if viewModel.photo != nil {
                        Button(action: viewModel.removePhoto) {
                            Label("写真を外す", systemImage: "trash")
                                .font(AppFont.button.font)
                                .foregroundStyle(AppColor.textSub)
                                .frame(minHeight: AppSize.minimumTapTarget)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            LabeledTextField(title: "名前", placeholder: "例：Aoi", text: $viewModel.name)
        }
        .onChange(of: selection) { _, item in
            guard let item else { return }
            // 同じ写真をもう一度選べるように、すぐ空に戻す。
            selection = nil
            Task { await viewModel.changePhoto { try await item.loadTransferable(type: Data.self) } }
        }
    }
}

private struct PickerLabel: View {
    let isAdding: Bool

    /// `PhotosPicker`は、ラベルをメインの外でも作れる前提になっている。
    nonisolated init(isAdding: Bool) {
        self.isAdding = isAdding
    }

    var body: some View {
        Label(isAdding ? "追加しています" : "写真を選ぶ", systemImage: "camera")
            .font(AppFont.button.font)
            .foregroundStyle(AppColor.accentText)
            .frame(minHeight: AppSize.minimumTapTarget)
            .contentShape(.rect)
    }
}

#if DEBUG
#Preview {
    Color.clear.sheet(isPresented: .constant(true)) {
        ProfileEditView(
            viewModel: ProfileEditViewModel(
                profile: UserProfile(name: "Aoi", photo: .sample()), photoImage: nil, photoClient: .preview
            )
        ) { _ in }
    }
}
#endif
