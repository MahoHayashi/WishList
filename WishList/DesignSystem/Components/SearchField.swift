import SwiftUI

/// 検索の入力欄。
struct SearchField: View {
    let prompt: String
    @Binding var text: String

    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 0) {
            TextField(prompt, text: $text, prompt: Text(prompt).foregroundStyle(AppColor.textSub))
                .font(AppFont.input.font)
                .foregroundStyle(AppColor.textStrong)
                .focused($isFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .frame(minHeight: AppSize.minimumTapTarget)
            if text.isEmpty {
                icon("magnifyingglass").accessibilityHidden(true)
            } else {
                Button {
                    text = ""
                    isFocused = false
                } label: {
                    icon("xmark.circle.fill")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("検索をやめる")
            }
        }
        .padding(.leading, AppSpacing.cardPadding)
        .background(AppColor.surface, in: .capsule)
        .overlay { Capsule().strokeBorder(AppColor.line) }
        .contentShape(.capsule)
        .onTapGesture { isFocused = true }
    }

    private func icon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 17))
            .foregroundStyle(AppColor.textSub)
            .frame(width: AppSize.minimumTapTarget, height: AppSize.minimumTapTarget)
            .contentShape(.rect)
    }
}

#Preview {
    @Previewable @State var empty = ""
    @Previewable @State var filled = "Travel"
    VStack {
        SearchField(prompt: "Wishやカテゴリを検索する", text: $empty)
        SearchField(prompt: "Wishやカテゴリを検索する", text: $filled)
    }
    .padding()
    .background(AppColor.background)
}
