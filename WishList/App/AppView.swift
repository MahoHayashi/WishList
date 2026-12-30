import SwiftUI

/// アプリの一番外側の画面。
struct AppView: View {
    let viewModel: AppViewModel

    var body: some View {
        ZStack {
            AppColor.background.ignoresSafeArea()
            switch viewModel.phase {
            case .loading, .ready:
                // Phase 1でHomeを作るまでは、背景だけを表示する。
                EmptyView()
            case .failed(let message):
                StartupErrorView(message: message) {
                    Task { await viewModel.start() }
                }
            }
        }
        .task { await viewModel.start() }
    }
}

/// 起動に失敗したときの表示。
private struct StartupErrorView: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        VStack(spacing: AppSpacing.cardPadding) {
            Text(message)
                .font(AppFont.input.font)
                .foregroundStyle(AppColor.text)
                .multilineTextAlignment(.center)
            Button(action: retry) {
                Text("もう一度試す")
                    .font(AppFont.button.font)
                    .foregroundStyle(AppColor.textStrong)
                    .padding(.horizontal, AppSpacing.cardPadding)
                    .frame(minHeight: AppSize.minimumTapTarget)
                    .background(AppColor.accent, in: .capsule)
            }
            .buttonStyle(.plain)
        }
        .padding(AppSpacing.screenHorizontal)
    }
}

#Preview("起動に失敗") {
    AppView(viewModel: AppViewModel(load: { throw DomainError.storage }))
}
