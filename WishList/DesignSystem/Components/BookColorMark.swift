import SwiftUI

/// 本の名前の前に付ける、本の色の小さな印。
struct BookColorMark: View {
    let theme: BookThemeColor

    var body: some View {
        UnevenRoundedRectangle(topLeadingRadius: 2, bottomLeadingRadius: 2, bottomTrailingRadius: 4, topTrailingRadius: 4)
            .fill(theme.cover)
            .overlay(alignment: .leading) {
                Rectangle().fill(theme.spine).frame(width: 4)
            }
            .clipShape(.rect(cornerRadius: 2))
            .frame(width: AppSize.bookMark.width, height: AppSize.bookMark.height)
            .accessibilityHidden(true)
    }
}

#Preview {
    HStack {
        ForEach(BookThemeColor.allCases, id: \.self) { BookColorMark(theme: $0) }
    }
    .padding()
}
