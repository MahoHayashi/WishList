#if DEBUG
import SwiftUI

/// 色、文字、影の一覧。プレビューで見た目を確かめるためのもので、アプリの画面には出さない。
struct TokenCatalog: View {
    private let baseColors: [(name: String, color: Color)] = [
        ("background", AppColor.background), ("surface", AppColor.surface),
        ("surfaceTint", AppColor.surfaceTint), ("track", AppColor.track),
        ("accent", AppColor.accent), ("accentSoft", AppColor.accentSoft),
        ("sage", AppColor.sage), ("textStrong", AppColor.textStrong),
        ("text", AppColor.text), ("textSub", AppColor.textSub),
        ("accentText", AppColor.accentText), ("line", AppColor.line),
        ("lineStrong", AppColor.lineStrong),
    ]
    private let calendarTags: [(name: String, colors: TagColors)] = [
        ("予定日", .calendarPlanned), ("期限", .calendarDue), ("達成", .calendarCompleted),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.cardGap) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 90))]) {
                ForEach(baseColors, id: \.name) { item in
                    VStack {
                        RoundedRectangle(cornerRadius: AppRadius.calendarCell)
                            .fill(item.color)
                            .stroke(AppColor.lineStrong)
                            .frame(height: 32)
                        Text(item.name).font(AppFont.tag.font)
                    }
                }
            }
            HStack {
                ForEach(BookThemeColor.allCases, id: \.self) { theme in
                    HStack(spacing: 0) {
                        theme.spine.frame(width: 8)
                        theme.cover
                    }
                    .frame(height: 60)
                    .appShadow(.book)
                }
            }
            HStack {
                ForEach(CategoryPreset.allCases, id: \.self) { preset in
                    if let colors = preset.tagColors { tag(preset.name, colors) }
                }
            }
            HStack {
                ForEach(calendarTags, id: \.name) { tag($0.name, $0.colors) }
            }
            ForEach(AppFont.allCases, id: \.self) { style in
                Text("叶えたいこと WishList 2027 \(String(describing: style))").font(style.font)
            }
            HStack(spacing: AppSpacing.cardPadding) {
                ForEach(AppShadow.allCases, id: \.self) { shadow in
                    RoundedRectangle(cornerRadius: AppRadius.input)
                        .fill(AppColor.surface)
                        .frame(height: 44)
                        .appShadow(shadow)
                }
            }
            .padding(.vertical)
        }
        .foregroundStyle(AppColor.text)
        .padding(AppSpacing.screenHorizontal)
        .background(AppColor.background)
    }

    private func tag(_ name: String, _ colors: TagColors) -> some View {
        Text(name)
            .font(AppFont.tag.font)
            .foregroundStyle(colors.text)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(colors.background, in: .capsule)
    }
}

#Preview {
    ScrollView { TokenCatalog() }
}

#Preview("文字サイズ最大") {
    ScrollView { TokenCatalog() }
        .dynamicTypeSize(.accessibility5)
}
#endif
