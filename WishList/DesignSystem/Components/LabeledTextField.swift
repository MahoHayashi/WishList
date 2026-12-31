import SwiftUI

/// 見出しの付いた入力欄。
struct LabeledTextField: View {
    let title: String
    let placeholder: String
    var isRequired = false
    /// 改行できる、縦に広い欄にする。
    var isMultiline = false
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.fieldLabel) {
            HStack {
                Text(title)
                    .font(AppFont.itemTitle.font)
                    .foregroundStyle(AppColor.text)
                Spacer()
                if isRequired { RequiredBadge() }
            }
            // 入力欄の読み上げに見出しと「必須」を含めるので、ここは読み上げない。
            .accessibilityHidden(true)

            TextField(
                title,
                text: $text,
                prompt: Text(placeholder).foregroundStyle(AppColor.textSub),
                axis: isMultiline ? .vertical : .horizontal
            )
            .font(AppFont.input.font)
            .foregroundStyle(AppColor.textStrong)
            .padding(.horizontal, AppSpacing.inputHorizontal)
            .padding(.vertical, isMultiline ? AppSpacing.cardGap : 0)
            .frame(
                minHeight: isMultiline ? AppSize.multilineInputHeight : AppSize.inputHeight,
                alignment: isMultiline ? .topLeading : .center
            )
            .background(AppColor.background, in: .rect(cornerRadius: AppRadius.input))
            .overlay {
                RoundedRectangle(cornerRadius: AppRadius.input).strokeBorder(AppColor.lineStrong)
            }
            .accessibilityLabel(isRequired ? "\(title)、必須" : title)
        }
    }
}

/// 必ず入力する項目の印。
struct RequiredBadge: View {
    var body: some View {
        Text("必須")
            .font(AppFont.tag.font)
            .foregroundStyle(AppColor.accentText)
            .padding(.horizontal, 9)
            .padding(.vertical, 2)
            .background(AppColor.accentSoft, in: .capsule)
    }
}

#Preview {
    @Previewable @State var empty = ""
    @Previewable @State var filled = "2027年に叶えたいこと"
    VStack(spacing: 22) {
        LabeledTextField(title: "本のタイトル", placeholder: "例：2027年に叶えたいこと", isRequired: true, text: $empty)
        LabeledTextField(title: "本のタイトル", placeholder: "", isRequired: true, text: $filled)
    }
    .padding()
    .background(AppColor.surface)
}
