import SwiftUI

/// アプリの一番外側の画面。
struct AppView: View {
    let viewModel: AppViewModel

    var body: some View {
        ZStack {
            AppColor.background.ignoresSafeArea()
            switch viewModel.phase {
            case .loading:
                EmptyView()
            case .ready(let dependencies):
                HomeView(
                    bookClient: dependencies.bookClient,
                    wishClient: dependencies.wishClient,
                    categoryClient: dependencies.categoryClient
                )
            case .failed(let message):
                ErrorRetryView(message: message) {
                    Task { await viewModel.start() }
                }
            }
        }
        .task { await viewModel.start() }
    }
}

#Preview("起動に失敗") {
    AppView(viewModel: AppViewModel(load: { throw DomainError.storage }))
}
