import PhotosUI
import SwiftUI

/// 編集のシートの「写真」の欄。追加、削除、並べ替え、代表の選択ができる。
struct WishPhotosEditor: View {
    let viewModel: WishEditViewModel
    let photoClient: PhotoClient

    @State private var selection: [PhotosPickerItem] = []

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.formInner) {
            HStack(alignment: .firstTextBaseline) {
                FormItemTitle("写真")
                Spacer()
                Text("\(viewModel.memory.photos.count) / \(WishMemory.maximumPhotoCount)")
                    .font(AppFont.caption.font)
                    .foregroundStyle(AppColor.textSub)
                    .accessibilityLabel("\(WishMemory.maximumPhotoCount)枚中\(viewModel.memory.photos.count)枚")
            }
            ScrollView(.horizontal) {
                HStack(spacing: AppSpacing.formInner) {
                    ForEach(Array(viewModel.memory.photos.enumerated()), id: \.element.id) { index, photo in
                        photoMenu(photo, index: index)
                    }
                    if viewModel.memory.remainingPhotoCount > 0 { addButton }
                }
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .scrollClipDisabled()
            if !viewModel.memory.photos.isEmpty {
                Text("写真を押すと、代表の写真の変更、並べ替え、削除ができます。")
                    .font(AppFont.caption.font)
                    .foregroundStyle(AppColor.textSub)
            }
        }
        .onChange(of: selection) { _, items in
            guard !items.isEmpty else { return }
            // 同じ写真をもう一度選べるように、すぐ空に戻す。
            selection = []
            Task {
                await viewModel.addPhotos(items.map { item in { try await item.loadTransferable(type: Data.self) } })
            }
        }
    }

    private var addButton: some View {
        PhotosPicker(
            selection: $selection,
            maxSelectionCount: viewModel.memory.remainingPhotoCount,
            selectionBehavior: .ordered,
            matching: .images
        ) { [isAdding = viewModel.isAddingPhotos] in
            AddPhotoLabel(isAdding: isAdding)
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isAddingPhotos)
        .accessibilityLabel(viewModel.isAddingPhotos ? "写真を追加しています" : "写真を追加")
    }

    private func photoMenu(_ photo: WishPhoto, index: Int) -> some View {
        let isRepresentative = viewModel.memory.representativePhoto == photo
        return Menu {
            Button("代表の写真にする", systemImage: "star") { viewModel.setRepresentative(photo) }
                .disabled(isRepresentative)
            Button("前に動かす", systemImage: "arrow.left") { viewModel.movePhoto(photo, by: -1) }
                .disabled(index == 0)
            Button("後ろに動かす", systemImage: "arrow.right") { viewModel.movePhoto(photo, by: 1) }
                .disabled(index == viewModel.memory.photos.count - 1)
            Button("写真を外す", systemImage: "trash", role: .destructive) { viewModel.removePhoto(photo) }
        } label: {
            PhotoView(photo: photo, maxPixelSize: 320, photoClient: photoClient)
                .frame(width: AppSize.photoThumbnail, height: AppSize.photoThumbnail)
                .clipShape(.rect(cornerRadius: AppRadius.input))
                .overlay(alignment: .bottomLeading) {
                    if isRepresentative {
                        Label("代表", systemImage: "star.fill")
                            .font(AppFont.tag.font)
                            .foregroundStyle(AppColor.accentText)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(AppColor.accentSoft, in: .capsule)
                            .padding(4)
                            .dynamicTypeSize(...DynamicTypeSize.large)
                    }
                }
        }
        .accessibilityLabel("写真\(index + 1)")
        .accessibilityValue(isRepresentative ? "代表の写真" : "")
    }
}

/// 「写真を追加」のボタンの見た目。
private struct AddPhotoLabel: View {
    let isAdding: Bool

    /// `PhotosPicker`は、ラベルをメインの外でも作れる前提になっている。
    nonisolated init(isAdding: Bool) {
        self.isAdding = isAdding
    }

    var body: some View {
        VStack(spacing: 4) {
            if isAdding {
                ProgressView()
            } else {
                Image(systemName: "plus")
                Text("追加").font(AppFont.tag.font)
            }
        }
        .foregroundStyle(AppColor.accentText)
        .frame(width: AppSize.photoThumbnail, height: AppSize.photoThumbnail)
        .background(AppColor.background, in: .rect(cornerRadius: AppRadius.input))
        .overlay {
            RoundedRectangle(cornerRadius: AppRadius.input)
                .strokeBorder(AppColor.lineStrong, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        }
        .contentShape(.rect)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}
