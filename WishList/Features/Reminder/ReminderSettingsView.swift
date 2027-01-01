import SwiftUI
import UIKit

/// 前日の通知の設定。プロフィールの「設定」から開き、`NavigationStack`の中に表示する。
struct ReminderSettingsView: View {
    let viewModel: ReminderViewModel

    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
                permissionCard
                if let message = viewModel.errorMessage {
                    Text("通知を予約できませんでした。\(message)")
                        .font(AppFont.caption.font)
                        .foregroundStyle(AppColor.accentText)
                }
                settingsCard
                Text("同じ日のWishは、1つの通知にまとめます。達成したWishは知らせません。")
                    .font(AppFont.caption.font)
                    .foregroundStyle(AppColor.textSub)
                    .padding(.horizontal, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, AppSpacing.screenHorizontal)
            .padding(.vertical, AppSpacing.cardGap)
        }
        .background(AppColor.background)
        .navigationTitle("通知設定")
        .navigationBarTitleDisplayMode(.inline)
        .backButtonWithoutTitle()
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("通知設定")
                    .font(AppFont.sheetTitle.font)
                    .foregroundStyle(AppColor.textStrong)
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .toolbar(.hidden, for: .tabBar)
    }

    // MARK: - 許可

    @ViewBuilder
    private var permissionCard: some View {
        switch viewModel.permission {
        case .undetermined:
            permissionCard(message: "通知を受け取るには、iPhoneの許可が必要です。", buttonTitle: "通知を許可する") {
                Task { await viewModel.requestPermission() }
            }
        case .denied:
            permissionCard(message: "iPhoneの設定で、WishListの通知がオフになっています。", buttonTitle: "設定を開く") {
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
            }
        case .allowed, nil:
            EmptyView()
        }
    }

    private func permissionCard(message: String, buttonTitle: String, action: @escaping () -> Void) -> some View {
        VStack(spacing: AppSpacing.cardGap) {
            Text(message)
                .font(AppFont.itemTitle.font)
                .foregroundStyle(AppColor.textStrong)
                .multilineTextAlignment(.center)
            Button(buttonTitle, action: action)
                .buttonStyle(.primary)
        }
        .frame(maxWidth: .infinity)
        .padding(AppSpacing.cardPadding)
        .background(AppColor.surfaceTint, in: .rect(cornerRadius: AppRadius.card))
        .overlay { RoundedRectangle(cornerRadius: AppRadius.card).strokeBorder(AppColor.line) }
    }

    // MARK: - 設定

    private var settingsCard: some View {
        VStack(spacing: 0) {
            toggle("期限の前日に知らせる", isOn: viewModel.settings.notifiesDueDate) {
                await viewModel.setNotifiesDueDate($0)
            }
            AppColor.line.frame(height: 1)
            toggle("予定日の前日に知らせる", isOn: viewModel.settings.notifiesPlannedDate) {
                await viewModel.setNotifiesPlannedDate($0)
            }
            AppColor.line.frame(height: 1)
            timeRow
        }
        .background(AppColor.surface, in: .rect(cornerRadius: AppRadius.card))
        .overlay { RoundedRectangle(cornerRadius: AppRadius.card).strokeBorder(AppColor.line) }
    }

    private func toggle(_ title: String, isOn: Bool, set: @escaping (Bool) async -> Void) -> some View {
        Toggle(isOn: Binding(get: { isOn }, set: { value in Task { await set(value) } })) {
            rowTitle(title)
        }
        .tint(AppColor.sage)
        .modifier(SettingsRowPadding())
    }

    private var timeRow: some View {
        // 文字が大きくて横に入らないときは、縦に並べる。
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppSpacing.formInner)) : AnyLayout(HStackLayout())
        return layout {
            rowTitle("知らせる時刻")
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityHidden(true)
            DatePicker("知らせる時刻", selection: time, displayedComponents: .hourAndMinute)
                .labelsHidden()
        }
        .disabled(viewModel.settings.kinds.isEmpty)
        .opacity(viewModel.settings.kinds.isEmpty ? 0.5 : 1)
        .modifier(SettingsRowPadding())
    }

    private func rowTitle(_ text: String) -> some View {
        Text(text)
            .font(AppFont.itemTitle.font)
            .foregroundStyle(AppColor.textStrong)
    }

    /// 時刻だけを選ぶ部品に渡すため、今日の日付と組み合わせる。
    private var time: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(
                    bySettingHour: viewModel.settings.hour, minute: viewModel.settings.minute, second: 0, of: .now
                ) ?? .now
            },
            set: { date in
                let time = Calendar.current.dateComponents([.hour, .minute], from: date)
                guard let hour = time.hour, let minute = time.minute else { return }
                Task { await viewModel.setTime(hour: hour, minute: minute) }
            }
        )
    }
}

private struct SettingsRowPadding: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(minHeight: AppSize.minimumTapTarget)
            .padding(.horizontal, AppSpacing.cardPadding)
            .padding(.vertical, AppSpacing.formInner)
    }
}

#if DEBUG
private struct ReminderSettingsPreview: View {
    let permission: ReminderPermission

    var body: some View {
        let dependencies = AppDependencies.preview(reminderPermission: permission)
        let viewModel = ReminderViewModel(dependencies: dependencies)
        NavigationStack { ReminderSettingsView(viewModel: viewModel) }
            .task { await viewModel.observe() }
    }
}

#Preview("許可ずみ") { ReminderSettingsPreview(permission: .allowed) }

#Preview("まだ聞いていない") { ReminderSettingsPreview(permission: .undetermined) }

#Preview("断られたとき") { ReminderSettingsPreview(permission: .denied) }

#Preview("文字サイズ最大") { ReminderSettingsPreview(permission: .denied).dynamicTypeSize(.accessibility5) }
#endif
