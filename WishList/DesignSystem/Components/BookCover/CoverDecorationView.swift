import SwiftUI

/// 表紙の上側に置く飾り。大きさは本棚の本（幅146）に合わせてある。
struct CoverDecorationView: View {
    static let size = CGSize(width: 146, height: 90)

    let decoration: BookDecoration

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            switch decoration {
            case .plain:
                EmptyView()
            case .flower:
                FlowerIllustration(petal: Color(.Palette.Illustration.petalWhite), center: Color(.Palette.Illustration.flowerGold), size: 46)
                    .offset(x: 90, y: 14)
            case .bouquet:
                FlowerIllustration(petal: Color(.Palette.Illustration.petalCream), center: Color(.Palette.Illustration.flowerOrange), size: 34)
                    .offset(x: 24, y: 13)
                FlowerIllustration(petal: Color(.Palette.Illustration.petalWhite), center: Color(.Palette.Illustration.flowerGold), size: 44)
                    .offset(x: 63, y: 28)
                FlowerIllustration(petal: Color(.Palette.Illustration.petalPink), center: Color(.Palette.Illustration.flowerCream), size: 30)
                    .offset(x: 109, y: 8)
            case .photo:
                print(rotation: 3) { SeaIllustration().frame(width: 54, height: 46) }
                    .offset(x: 25, y: 14)
                tape(Color(.Palette.Illustration.tapePink), rotation: 6)
                    .offset(x: 36, y: 8)
            case .photoAndFlower:
                print(rotation: -4) { AutumnIllustration().frame(width: 56, height: 46) }
                    .offset(x: 25, y: 12)
                tape(Color(.Palette.Illustration.tapeYellow), rotation: -8)
                    .offset(x: 38, y: 6)
                FlowerIllustration(petal: Color(.Palette.Illustration.petalBlush), center: Color(.Palette.Illustration.flowerGold), size: 42)
                    .offset(x: 95, y: 20)
            case .garland:
                GarlandIllustration()
                    .offset(x: 20, y: 10)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .accessibilityHidden(true)
    }

    /// 白い縁のプリント写真。
    private func print(rotation: Double, @ViewBuilder photo: () -> some View) -> some View {
        photo()
            .padding(EdgeInsets(top: 4, leading: 4, bottom: 8, trailing: 4))
            .background(Color(.Palette.Illustration.paper))
            // まとめてから影を付ける。まとめないと、中の写真にも影が付く。
            .compositingGroup()
            .appShadow(.photoPrint)
            .rotationEffect(.degrees(rotation))
    }

    private func tape(_ color: Color, rotation: Double) -> some View {
        color.opacity(0.9)
            .frame(width: 32, height: 11)
            .rotationEffect(.degrees(rotation))
    }
}
