import SwiftUI

/// 読み込みに失敗したときの表示。
struct ErrorRetryView: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        VStack(spacing: AppSpacing.cardPadding) {
            Text(message)
                .font(AppFont.input.font)
                .foregroundStyle(AppColor.text)
                .multilineTextAlignment(.center)
            Button("もう一度試す", action: retry)
                .buttonStyle(.primary)
        }
        .padding(AppSpacing.screenHorizontal)
    }
}

#Preview {
    ErrorRetryView(message: DomainError.storage.localizedDescription) {}
}
