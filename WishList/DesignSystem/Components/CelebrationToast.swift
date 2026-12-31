import SwiftUI

/// うれしい出来事を短く知らせる表示。出たときに、花と星がまわりに舞う。
///
/// 「視差効果を減らす」がオンのときは、花と星を舞わせない。
struct CelebrationToast: View {
    static let allWishesMessage = "すべてのWishを叶えました！"

    let message: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 10) {
            FlowerIllustration(
                petal: Color(.Palette.Illustration.stampPink),
                center: Color(.Palette.Illustration.flowerGold),
                size: 26
            )
            Text(message)
                .font(AppFont.button.font)
                .foregroundStyle(AppColor.textStrong)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .frame(minWidth: 240, minHeight: 52)
        .background(AppColor.accentSoft, in: .rect(cornerRadius: 26))
        .appShadow(.menu)
        .background {
            if !reduceMotion { FlowerBurst() }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(message)
    }
}

/// 中央から花と星が舞い上がり、消える。
private struct FlowerBurst: View {
    /// 0は中央、1は飛び終わり。
    @State private var progress: CGFloat = 0

    /// 飛んでいく先。
    private static let targets: [CGSize] = [
        CGSize(width: -128, height: -46), CGSize(width: -88, height: -92), CGSize(width: -38, height: -70),
        CGSize(width: 10, height: -108), CGSize(width: 52, height: -74), CGSize(width: 96, height: -96),
        CGSize(width: 132, height: -42),
    ]

    var body: some View {
        ZStack {
            ForEach(Self.targets.indices, id: \.self) { index in
                let target = Self.targets[index]
                piece(index)
                    .rotationEffect(.degrees(progress * (target.width < 0 ? -120 : 120)))
                    .scaleEffect(0.4 + 0.6 * progress)
                    .offset(x: target.width * progress, y: target.height * progress)
            }
        }
        // 飛び終わりに近づいてから消す。
        .modifier(FadeOut(progress: progress))
        .onAppear {
            withAnimation(.easeOut(duration: 1.4)) { progress = 1 }
        }
    }

    @ViewBuilder
    private func piece(_ index: Int) -> some View {
        if index.isMultiple(of: 2) {
            FlowerIllustration(
                petal: Color(index.isMultiple(of: 4) ? .Palette.Illustration.stampPink : .Palette.Illustration.petalCream),
                center: Color(.Palette.Illustration.flowerGold),
                size: 22
            )
        } else {
            Image(systemName: "star.fill")
                .font(.system(size: 13))
                .foregroundStyle(Color(.Palette.Illustration.flowerGold))
        }
    }

    private struct FadeOut: ViewModifier, @preconcurrency Animatable {
        var progress: CGFloat

        var animatableData: CGFloat {
            get { progress }
            set { progress = newValue }
        }

        func body(content: Content) -> some View {
            content.opacity(min((1 - progress) * 3, 1))
        }
    }
}

#if DEBUG
#Preview {
    @Previewable @State var count = 0
    VStack(spacing: 160) {
        CelebrationToast(message: "すべてのWishを叶えました！").id(count)
        Button("もう一度") { count += 1 }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(AppColor.background)
}
#endif
