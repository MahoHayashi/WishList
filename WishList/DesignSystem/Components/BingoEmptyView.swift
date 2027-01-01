import SwiftUI

/// Bingoがまだないときの案内。本の「Bingo」の章と、下部のタブ「Bingo」で使う。
struct BingoEmptyView<Action: View>: View {
    private let message: String
    private let action: Action

    /// - Parameter action: 案内の下に置くボタンかメニュー。
    init(
        message: String = "WishListの項目を組み合わせて\nあなただけのBingoを作成しましょう",
        @ViewBuilder action: () -> Action
    ) {
        self.message = message
        self.action = action()
    }

    var body: some View {
        VStack(spacing: AppSpacing.section) {
            BingoIllustration()
            VStack(spacing: AppSpacing.formInner) {
                Text("Bingoがまだ\n作成されていません")
                    .font(AppFont.sheetTitle.font)
                    .foregroundStyle(AppColor.textStrong)
                Text(message)
                    .font(AppFont.chip.font)
                    .foregroundStyle(AppColor.text)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            action
                .menuStyle(.button)
                .buttonStyle(.primary)
        }
        .frame(maxWidth: .infinity)
    }
}

/// テープで留めた、空のBingoの絵。
private struct BingoIllustration: View {
    private let fills: [(fill: Color, line: Color)] = {
        let pink = (AppColor.surfaceTint, AppColor.accent)
        let empty = (Color.clear, AppColor.lineStrong)
        let green = (AppColor.sage.opacity(0.14), AppColor.sage)
        let yellow = (AppColor.bingoCells[2].opacity(0.6), Color(.Palette.Illustration.flowerGold))
        return [pink, empty, green, empty, pink, empty, green, empty, yellow]
    }()

    var body: some View {
        Grid(horizontalSpacing: 7, verticalSpacing: 7) {
            ForEach(0..<3, id: \.self) { row in
                GridRow {
                    ForEach(0..<3, id: \.self) { column in
                        cell(row * 3 + column)
                    }
                }
            }
        }
        .padding(15)
        .background(AppColor.surface, in: .rect(cornerRadius: 10))
        // 1枚の紙として影を付ける。まとめないと、点線のマスにも影が付く。
        .compositingGroup()
        .appShadow(.openBook)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Color(.Palette.Illustration.tapePink).opacity(0.9))
                .frame(width: 72, height: 22)
                .rotationEffect(.degrees(2))
                .offset(y: -10)
        }
        .rotationEffect(.degrees(-2))
        .frame(maxWidth: AppSize.bingoIllustration)
        .accessibilityHidden(true)
    }

    private func cell(_ index: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: AppRadius.calendarCell)
        return shape
            .fill(fills[index].fill)
            .strokeBorder(fills[index].line, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if index == 4 {
                    FlowerIllustration(
                        petal: Color(.Palette.Illustration.stampPink),
                        center: Color(.Palette.Illustration.flowerGold),
                        size: 40
                    )
                }
            }
    }
}

#Preview {
    BingoEmptyView {
        Button("Bingoを作成する", systemImage: "plus") {}
    }
    .padding()
    .background(AppColor.background)
}
