import SwiftUI

/// 本の色を選ぶ丸の並び。
struct BookThemeColorPicker: View {
    @Binding var selection: BookThemeColor

    var body: some View {
        // 標準の幅では4列。狭い画面では列を減らす。
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: AppSize.minimumTapTarget), spacing: 6)],
            spacing: 10
        ) {
            ForEach(BookThemeColor.allCases, id: \.self) { theme in
                let isSelected = theme == selection
                Button {
                    selection = theme
                } label: {
                    Circle()
                        .fill(theme.cover)
                        .frame(width: 34, height: 34)
                        .overlay {
                            if isSelected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(AppColor.textStrong)
                            }
                        }
                        .selectionRing(isSelected, gap: 3)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(theme.displayName)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("本の色")
    }
}

/// 表紙の飾りを選ぶ丸の並び。
struct BookDecorationPicker: View {
    @Binding var selection: BookDecoration

    var body: some View {
        HStack(spacing: 0) {
            ForEach(BookDecoration.allCases, id: \.self) { decoration in
                let isSelected = decoration == selection
                Button {
                    selection = decoration
                } label: {
                    Circle()
                        .fill(Color(.Palette.Illustration.iconBackground))
                        .frame(width: 38, height: 38)
                        .overlay { DecorationIcon(decoration: decoration) }
                        .selectionRing(isSelected, gap: 2)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(decoration.displayName)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("表紙の飾り")
    }
}

private extension View {
    /// 選択中を示す輪。色だけでなく形でも伝える。
    func selectionRing(_ isSelected: Bool, gap: CGFloat) -> some View {
        overlay {
            if isSelected {
                Circle()
                    .strokeBorder(AppColor.text, lineWidth: 2)
                    .padding(-(gap + 2))
            }
        }
        .frame(minWidth: AppSize.minimumTapTarget, minHeight: AppSize.minimumTapTarget)
        .contentShape(.rect)
    }
}

/// 飾りを選ぶ丸の中の絵。
private struct DecorationIcon: View {
    let decoration: BookDecoration

    private let pink = Color(.Palette.Illustration.iconPink)
    private let yellow = Color(.Palette.Illustration.iconYellow)
    private let green = Color(.Palette.Illustration.iconGreen)
    private let gold = Color(.Palette.Illustration.flowerGold)

    var body: some View {
        switch decoration {
        case .plain:
            Image(systemName: "circle.slash")
                .font(.system(size: 16))
                // 斜線の向きをデザインに合わせる。
                .scaleEffect(x: -1)
                .foregroundStyle(AppColor.textSub)
        case .flower:
            FlowerIllustration(petal: pink, center: gold, size: 27)
        case .bouquet:
            ZStack(alignment: .topLeading) {
                Color.clear
                FlowerIllustration(petal: yellow, center: Color(.Palette.Illustration.iconBrown), size: 16)
                    .offset(x: 0, y: 1)
                FlowerIllustration(petal: pink, center: gold, size: 17)
                    .offset(x: 12, y: 0)
                FlowerIllustration(petal: green, center: Color(.Palette.Illustration.flowerCream), size: 18)
                    .offset(x: 6, y: 10)
            }
            .frame(width: 28, height: 26)
        case .photo:
            print { SeaIllustration() }
        case .photoAndFlower:
            ZStack(alignment: .topLeading) {
                Color.clear
                print { AutumnIllustration() }
                    .offset(x: 0, y: 1)
                FlowerIllustration(petal: pink, center: gold, size: 16)
                    .offset(x: 14, y: 10)
            }
            .frame(width: 28, height: 24)
        case .garland:
            Canvas { context, _ in
                let string = Path { path in
                    path.move(to: CGPoint(x: 1, y: 4))
                    path.addCurve(to: CGPoint(x: 27, y: 4), control1: CGPoint(x: 9, y: 8), control2: CGPoint(x: 19, y: 8))
                }
                context.stroke(string, with: .color(AppColor.textSub), lineWidth: 1.2)
                let flags: [(points: [CGPoint], color: Color)] = [
                    ([CGPoint(x: 3.5, y: 5), CGPoint(x: 8.5, y: 6.5), CGPoint(x: 5, y: 12.5)], pink),
                    ([CGPoint(x: 11, y: 7), CGPoint(x: 17, y: 7), CGPoint(x: 14, y: 13.5)], yellow),
                    ([CGPoint(x: 19.5, y: 6.5), CGPoint(x: 24.5, y: 5), CGPoint(x: 23, y: 12.5)], green),
                ]
                for flag in flags {
                    context.fill(Path { $0.addLines(flag.points) }, with: .color(flag.color))
                }
            }
            .frame(width: 28, height: 20)
        }
    }

    private func print(@ViewBuilder photo: () -> some View) -> some View {
        photo()
            .frame(width: 15, height: 12)
            .padding(EdgeInsets(top: 2, leading: 2, bottom: 4, trailing: 2))
            .background(Color(.Palette.Illustration.paper))
            .compositingGroup()
            .appShadow(.photoPrint)
            .rotationEffect(.degrees(-4))
    }
}

#Preview {
    @Previewable @State var theme = BookThemeColor.dustyPink
    @Previewable @State var decoration = BookDecoration.photoAndFlower
    VStack {
        BookThemeColorPicker(selection: $theme).frame(width: 200)
        BookDecorationPicker(selection: $decoration)
    }
    .padding()
    .background(AppColor.surface)
}
