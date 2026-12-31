import SwiftUI

/// 「BINGO!」の6枚の札と、そろったラインの数。札は左から順に出る。
///
/// 「視差効果を減らす」がオンのときは、動かさずに出す。
struct BingoCelebration: View {
    let lineCount: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isShown = false

    private static let letters = ["B", "I", "N", "G", "O", "!"]
    private static let angles: [Double] = [-6, 4, -3, 5, -4, 7]

    static func message(lineCount: Int) -> String { "\(lineCount)ライン達成！" }

    var body: some View {
        VStack(spacing: AppSpacing.formInner) {
            HStack(spacing: AppSpacing.bingoTile) {
                ForEach(Self.letters.indices, id: \.self) { index in
                    tile(index)
                }
            }
            // 札は絵として扱う。大きさを変えると、ページに並べて入らない。
            .dynamicTypeSize(.large)
            Text(Self.message(lineCount: lineCount))
                .font(AppFont.sheetTitle.font)
                .foregroundStyle(AppColor.textStrong)
                .padding(.horizontal, 18)
                .padding(.vertical, 3)
                .background(AppColor.accentSoft, in: .capsule)
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .scaleEffect(isShown ? 1 : 0.6)
                .opacity(isShown ? 1 : 0)
                .animation(animation(delay: 0.35), value: isShown)
        }
        .fixedSize()
        .onAppear { isShown = true }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("ビンゴ！\(Self.message(lineCount: lineCount))")
    }

    private func tile(_ index: Int) -> some View {
        Text(Self.letters[index])
            .font(AppFont.bingoTile.font)
            .foregroundStyle(AppColor.textStrong)
            .frame(width: AppSize.bingoTile.width, height: AppSize.bingoTile.height)
            .background(AppColor.bingoTiles[index], in: .rect(cornerRadius: AppRadius.bingoCell))
            .appShadow(.photoPrint)
            .rotationEffect(.degrees(Self.angles[index]))
            .scaleEffect(isShown ? 1 : 0.2)
            .opacity(isShown ? 1 : 0)
            .animation(animation(delay: Double(index) * 0.06), value: isShown)
    }

    private func animation(delay: Double) -> Animation? {
        reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.6).delay(delay)
    }
}

/// 本のまわりに散らす花と星。ページの外にも少しはみ出す。
struct BingoConfetti: View {
    private struct Piece {
        /// ページの左上を0、右下を1とした位置。
        let x: CGFloat
        let y: CGFloat
        let size: CGFloat
        let color: Color
        let isFlower: Bool
    }

    private static let pieces: [Piece] = {
        let tiles = AppColor.bingoTiles
        let gold = Color(.Palette.Illustration.flowerGold)
        let cream = Color(.Palette.Illustration.petalCream)
        return [
            Piece(x: 0.64, y: -0.02, size: 19, color: tiles[0], isFlower: true),
            Piece(x: 0.20, y: 0.01, size: 14, color: gold, isFlower: false),
            Piece(x: 0.01, y: 0.09, size: 22, color: cream, isFlower: true),
            Piece(x: 1.00, y: 0.05, size: 17, color: gold, isFlower: false),
            Piece(x: 0.00, y: 0.37, size: 15, color: tiles[3], isFlower: false),
            Piece(x: 1.02, y: 0.60, size: 27, color: tiles[0], isFlower: true),
            Piece(x: 0.55, y: 0.63, size: 13, color: AppColor.accent, isFlower: false),
            Piece(x: 0.94, y: 0.64, size: 15, color: tiles[4], isFlower: false),
            Piece(x: 0.07, y: 0.66, size: 19, color: gold, isFlower: false),
            Piece(x: 0.01, y: 0.79, size: 25, color: tiles[1], isFlower: true),
            Piece(x: 0.95, y: 0.81, size: 22, color: cream, isFlower: true),
            Piece(x: 0.12, y: 0.88, size: 20, color: tiles[0], isFlower: true),
            Piece(x: 0.32, y: 0.90, size: 14, color: AppColor.sage, isFlower: false),
            Piece(x: 0.73, y: 0.89, size: 19, color: tiles[4], isFlower: true),
            Piece(x: 1.01, y: 0.90, size: 18, color: AppColor.accent, isFlower: false),
        ]
    }()

    @State private var isShown = false

    var body: some View {
        GeometryReader { geometry in
            ForEach(Self.pieces.indices, id: \.self) { index in
                let piece = Self.pieces[index]
                shape(piece)
                    .rotationEffect(.degrees(isShown ? Double(index % 5) * 9 - 18 : -120))
                    .scaleEffect(isShown ? 1 : 0.2)
                    .opacity(isShown ? 1 : 0)
                    // 札のあたりから広がる。
                    .position(
                        x: geometry.size.width * (isShown ? piece.x : 0.5),
                        y: geometry.size.height * (isShown ? piece.y : 0.72)
                    )
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.7)) { isShown = true }
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func shape(_ piece: Piece) -> some View {
        if piece.isFlower {
            FlowerIllustration(petal: piece.color, center: Color(.Palette.Illustration.flowerGold), size: piece.size)
        } else {
            Image(systemName: "star.fill").font(.system(size: piece.size)).foregroundStyle(piece.color)
        }
    }
}

#if DEBUG
#Preview {
    @Previewable @State var count = 0
    VStack(spacing: 60) {
        BingoCelebration(lineCount: 3).id(count)
        Button("もう一度") { count += 1 }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background { BingoConfetti().id(count) }
    .padding(24)
    .background(AppColor.background)
}
#endif
