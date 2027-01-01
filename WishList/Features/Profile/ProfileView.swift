import PhotosUI
import SwiftUI

/// プロフィール。`NavigationStack`の中に表示する。
struct ProfileView: View {
    let viewModel: ProfileViewModel
    let photoClient: PhotoClient

    @State private var isEditing = false
    @State private var selection: PhotosPickerItem?
    @State private var attempt = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.section) {
                card
                settings
            }
            .padding(.horizontal, AppSpacing.screenHorizontal)
            .padding(.vertical, AppSpacing.cardGap)
        }
        .background(AppColor.background)
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(.inline)
        .backButtonWithoutTitle()
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Profile")
                    .font(AppFont.chapterTitle.font)
                    .foregroundStyle(AppColor.textStrong)
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .toolbar(.hidden, for: .tabBar)
        .task(id: attempt) { await viewModel.observeTotals() }
        .sheet(isPresented: $isEditing) {
            ProfileEditView(
                viewModel: ProfileEditViewModel(
                    profile: viewModel.profile, photoImage: viewModel.photoImage, photoClient: photoClient
                )
            ) {
                viewModel.update(name: $0.name, photo: $0.photo)
            }
        }
        .onChange(of: selection) { _, item in
            guard let item else { return }
            // 同じ写真をもう一度選べるように、すぐ空に戻す。
            selection = nil
            Task { await viewModel.changePhoto { try await item.loadTransferable(type: Data.self) } }
        }
        .alert(
            "写真を変えられませんでした",
            isPresented: Binding(
                get: { viewModel.photoErrorMessage != nil },
                set: { if !$0 { viewModel.photoErrorMessage = nil } }
            )
        ) {
            Button("OK") {}
        } message: {
            Text(viewModel.photoErrorMessage ?? "")
        }
    }

    private var card: some View {
        VStack(spacing: AppSpacing.cardGap) {
            avatar
            Text(viewModel.profile.name.isEmpty ? "名前は未設定です" : viewModel.profile.name)
                .font(AppFont.sheetTitle.font)
                .foregroundStyle(viewModel.profile.name.isEmpty ? AppColor.textSub : AppColor.textStrong)
                .multilineTextAlignment(.center)
            totals
            frameColors
            Button { isEditing = true } label: {
                Label("プロフィールを編集", systemImage: "pencil")
                    .font(AppFont.button.font)
                    .foregroundStyle(AppColor.textStrong)
                    .padding(.horizontal, AppSpacing.section)
                    .frame(minHeight: AppSize.minimumTapTarget)
                    .background(AppColor.surface, in: .capsule)
                    .overlay { Capsule().strokeBorder(AppColor.line) }
                    .appShadow(.navigationButton)
                    .contentShape(.capsule)
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, AppSpacing.cardPadding)
        .padding(.vertical, 20)
        .background(AppColor.surfaceTint, in: .rect(cornerRadius: AppRadius.card))
        .overlay { RoundedRectangle(cornerRadius: AppRadius.card).strokeBorder(AppColor.line) }
    }

    private var settings: some View {
        VStack(alignment: .leading, spacing: AppSpacing.formInner) {
            Text("設定")
                .font(AppFont.itemTitle.font)
                .foregroundStyle(AppColor.text)
                .padding(.leading, 4)
                .accessibilityAddTraits(.isHeader)
            NavigationLink {
                ReminderSettingsView(viewModel: viewModel.reminders)
            } label: {
                SettingsRow(
                    title: "通知設定", detail: "期限と予定日の前日のお知らせ",
                    systemImage: "bell", colors: .notification
                )
            }
            .buttonStyle(.plain)
            .background(AppColor.surface, in: .rect(cornerRadius: AppRadius.card))
            .overlay { RoundedRectangle(cornerRadius: AppRadius.card).strokeBorder(AppColor.line) }
        }
    }

    private var avatar: some View {
        AvatarView(
            initial: viewModel.profile.initial,
            photo: viewModel.photoImage,
            frameColor: viewModel.profile.frameColor,
            size: AppSize.profileAvatar,
            frameWidth: 5
        )
        .accessibilityHidden(true)
        .overlay(alignment: .bottomTrailing) {
            PhotosPicker(selection: $selection, matching: .images) { [isAdding = viewModel.isAddingPhoto] in
                CameraLabel(isAdding: isAdding)
            }
            .buttonStyle(.plain)
            .disabled(viewModel.isAddingPhoto)
            .accessibilityLabel(viewModel.isAddingPhoto ? "写真を変えています" : "プロフィールの写真を変える")
            // 押せる範囲は広いまま、見た目の丸を右下の縁に重ねる。
            .offset(x: 12, y: 9)
        }
    }

    @ViewBuilder
    private var totals: some View {
        if let message = viewModel.totalsErrorMessage {
            ErrorRetryView(message: message) { attempt += 1 }
        } else {
            // 読み込む前も同じ高さを空けて、下の部品が動かないようにする。
            let totals = viewModel.totals ?? .init(bookCount: 0, completedWishCount: 0)
            Text("\(totals.bookCount)冊のWishBook・\(totals.completedWishCount) Wishes達成")
                .font(AppFont.caption.font)
                .foregroundStyle(AppColor.text)
                .multilineTextAlignment(.center)
                .opacity(viewModel.totals == nil ? 0 : 1)
        }
    }

    private var frameColors: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: AppSpacing.formInner) {
                frameColorTitle
                swatches
            }
            VStack {
                frameColorTitle
                swatches
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("枠カラー")
    }

    private var frameColorTitle: some View {
        Text("枠カラー")
            .font(AppFont.chip.font)
            .foregroundStyle(AppColor.text)
            .accessibilityHidden(true)
    }

    private var swatches: some View {
        HStack(spacing: 4) {
            ForEach(ProfileFrameColor.allCases, id: \.self) { color in
                let isSelected = color == viewModel.profile.frameColor
                Button { viewModel.setFrameColor(color) } label: {
                    Circle()
                        .fill(color.color)
                        .frame(width: 30, height: 30)
                        .overlay {
                            if isSelected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(AppColor.textStrong)
                            }
                        }
                        .selectionRing(isSelected, gap: 3)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(color.displayName)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}

/// 「設定」の1行。
private struct SettingsRow: View {
    let title: String
    let detail: String
    let systemImage: String
    let colors: TagColors

    var body: some View {
        HStack(spacing: AppSpacing.cardGap) {
            Image(systemName: systemImage)
                .font(.system(size: 17))
                .foregroundStyle(colors.text)
                .frame(width: AppSize.settingsIcon, height: AppSize.settingsIcon)
                .background(colors.background, in: .circle)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(AppFont.button.font)
                    .foregroundStyle(AppColor.textStrong)
                Text(detail)
                    .font(AppFont.caption.font)
                    .foregroundStyle(AppColor.textSub)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(AppColor.text)
        }
        .padding(.horizontal, AppSpacing.inputHorizontal)
        .padding(.vertical, AppSpacing.cardGap)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// アバターの右下のカメラ。
private struct CameraLabel: View {
    let isAdding: Bool

    /// `PhotosPicker`は、ラベルをメインの外でも作れる前提になっている。
    nonisolated init(isAdding: Bool) {
        self.isAdding = isAdding
    }

    var body: some View {
        ZStack {
            if isAdding {
                ProgressView().tint(AppColor.surface).controlSize(.small)
            } else {
                Image(systemName: "camera").font(.system(size: 12, weight: .medium))
            }
        }
        .foregroundStyle(AppColor.surface)
        .frame(width: 26, height: 26)
        .background(AppColor.accentText, in: .circle)
        .overlay { Circle().stroke(AppColor.surfaceTint, lineWidth: 2) }
        .frame(width: AppSize.minimumTapTarget, height: AppSize.minimumTapTarget)
        .contentShape(.circle)
    }
}

extension View {
    /// 右上のアバターから開くプロフィール。`NavigationStack`の中に付ける。
    func profileDestination(isPresented: Binding<Bool>, viewModel: ProfileViewModel, photoClient: PhotoClient) -> some View {
        navigationDestination(isPresented: isPresented) {
            ProfileView(viewModel: viewModel, photoClient: photoClient)
        }
    }
}

#if DEBUG
private struct ProfilePreview: View {
    let profile: UserProfile

    var body: some View {
        let books = WishBook.samples
        let dependencies = AppDependencies.preview(books: books, wishes: Wish.samples(for: books), profile: profile)
        NavigationStack {
            ProfileView(viewModel: ProfileViewModel(dependencies: dependencies), photoClient: dependencies.photoClient)
        }
    }
}

#Preview("名前があるとき") { ProfilePreview(profile: UserProfile(name: "Aoi")) }

#Preview("未設定") { ProfilePreview(profile: UserProfile()) }

#Preview("文字サイズ最大") { ProfilePreview(profile: UserProfile(name: "Aoi")).dynamicTypeSize(.accessibility5) }
#endif
