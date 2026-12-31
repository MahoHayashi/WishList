import SwiftUI

/// 紙のページを1枚ずつ、左端の綴じ目を軸にめくる。めくっている紙はしなり、上下の辺が弧になる。
///
/// 画面に置くページは今の1枚だけにし、めくっている間は、その上に2枚のページの画像を重ねる。
/// 「視差効果を減らす」がオンのときは、めくる代わりにフェードする。
struct PageTurnView<Page: View>: View {
    let currentPage: Int
    let pageCount: Int
    let goToPage: (Int) -> Void
    /// `true`のときは、ページの中のボタンの上から始めたスワイプでもめくれる。
    /// 横にスクロールする部品があるページでは、スクロールできなくなるので使わない。
    var turnsOverButtons = false
    @ViewBuilder let page: (PageTurnContext) -> Page

    @State private var turn: PageTurn?
    @GestureState private var isDragging = false
    @Environment(\.self) private var environment

    var body: some View {
        GeometryReader { geometry in
            page(PageTurnContext(index: currentPage, isImage: false) { turnPage(to: $0, size: geometry.size) })
                .overlay {
                    if let turn {
                        TurningPages(turn: turn, reduceMotion: environment.accessibilityReduceMotion) {
                            // 続けてめくったときは、次の紙を片付けない。
                            if self.turn?.id == turn.id { self.turn = nil }
                        }
                        .id(turn.id)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    }
                }
                .highPriorityGesture(drag(size: geometry.size), isEnabled: turnsOverButtons)
                .gesture(drag(size: geometry.size), isEnabled: !turnsOverButtons)
                .accessibilityScrollAction { edge in
                    switch edge {
                    case .leading: turnPage(to: currentPage - 1, size: geometry.size)
                    case .trailing: turnPage(to: currentPage + 1, size: geometry.size)
                    default: break
                    }
                }
        }
        .onChange(of: isDragging) { _, isDragging in
            // 電話の着信などで途中で止まったときも、めくりかけのまま残さない。
            if !isDragging, turn?.isDragged == true { settle() }
        }
    }

    // MARK: - めくる

    private func turnPage(to destination: Int, size: CGSize) {
        if abs(destination - currentPage) == 1 {
            turn = makeTurn(to: destination, size: size)
        }
        goToPage(destination)
        settle()
    }

    /// 指を離したあとの残りの動き。今のページに合わせて、めくり終えるか、元に戻す。
    private func settle() {
        guard let turn else { return }
        self.turn?.phase = .settling(to: currentPage > turn.upperPage ? 1 : 0)
    }

    private func makeTurn(to destination: Int, size: CGSize) -> PageTurn? {
        guard (0..<pageCount).contains(destination),
              let upper = image(of: min(currentPage, destination), size: size),
              let lower = image(of: max(currentPage, destination), size: size)
        else { return nil }
        return PageTurn(
            upper: upper,
            lower: lower,
            upperPage: min(currentPage, destination),
            isForward: destination > currentPage
        )
    }

    private func image(of index: Int, size: CGSize) -> UIImage? {
        let renderer = ImageRenderer(
            content: page(PageTurnContext(index: index, isImage: true, turnPage: { _ in }))
                .frame(width: size.width, height: size.height)
                .environment(\.self, environment)
        )
        renderer.scale = environment.displayScale
        return renderer.uiImage
    }

    // MARK: - スワイプ

    private func drag(size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: PageBend.minimumDrag, coordinateSpace: .global)
            .updating($isDragging) { _, state, _ in state = true }
            .onChanged { value in
                if turn?.isDragged != true {
                    // 縦に動かしたときは、めくり始めない。
                    guard abs(value.translation.width) > abs(value.translation.height) else { return }
                    let destination = currentPage + (value.translation.width < 0 ? 1 : -1)
                    guard let turn = makeTurn(to: destination, size: size) else { return }
                    self.turn = turn
                }
                guard let turn else { return }
                self.turn?.phase = .dragged(PageBend.progress(
                    translation: value.translation.width, width: size.width, isForward: turn.isForward
                ))
            }
            .onEnded { value in
                guard let turn, turn.isDragged else { return }
                let isTurned = PageBend.shouldTurn(
                    predictedTranslation: value.predictedEndTranslation.width, width: size.width, isForward: turn.isForward
                )
                let destination = isTurned == turn.isForward ? turn.upperPage + 1 : turn.upperPage
                goToPage(destination)
                self.turn?.phase = .settling(to: destination > turn.upperPage ? 1 : 0)
            }
    }
}

/// `PageTurnView`が、ページを作るときに渡す情報。
struct PageTurnContext {
    let index: Int
    /// めくっている間の画像にするとき`true`。画像にできない`ScrollView`などは、別の部品に置き換える。
    let isImage: Bool
    /// 隣のページへ、めくって移る。
    let turnPage: (Int) -> Void
}

extension Animation {
    /// ページを1枚めくる動き。
    static let pageTurn = Animation.easeInOut(duration: 0.7)
}

/// めくっている途中の2枚。
private struct PageTurn {
    let id = UUID()
    /// めくる紙
    let upper: UIImage
    /// 下から見えるページ
    let lower: UIImage
    let upperPage: Int
    let isForward: Bool
    var phase = Phase.waiting

    /// めくる量は、0が紙の開いた状態、1がめくり終わった状態。
    enum Phase: Equatable {
        case waiting
        /// 指でめくっている。
        case dragged(CGFloat)
        /// 指を離したあと、最後まで動いている。
        case settling(to: CGFloat)
    }

    var isDragged: Bool {
        if case .dragged = phase { true } else { false }
    }
}

private struct TurningPages: View {
    let turn: PageTurn
    let reduceMotion: Bool
    let onFinish: () -> Void

    @State private var progress: CGFloat

    init(turn: PageTurn, reduceMotion: Bool, onFinish: @escaping () -> Void) {
        self.turn = turn
        self.reduceMotion = reduceMotion
        self.onFinish = onFinish
        _progress = State(initialValue: turn.isForward ? 0 : 1)
    }

    var body: some View {
        ZStack {
            // めくっている紙の影になる分だけ、下のページを暗くする。
            Image(uiImage: turn.lower)
                .brightness(reduceMotion ? 0 : -0.12 * (1 - progress))
            if reduceMotion {
                Image(uiImage: turn.upper)
                    .opacity(1 - progress)
            } else {
                BentPage(image: turn.upper, progress: progress)
            }
        }
        .onChange(of: turn.phase, initial: true) { _, phase in
            switch phase {
            case .waiting:
                break
            case .dragged(let dragged):
                progress = dragged
            case .settling(let end):
                withAnimation(.pageTurn) { progress = end } completion: { onFinish() }
            }
        }
    }
}

/// しなった紙。画像を縦に細く切り、1本ずつ傾きを変えて立体に並べる。
private struct BentPage: View, @preconcurrency Animatable {
    let image: UIImage
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        Strips(image: image, progress: progress)
    }

    private struct Strips: UIViewRepresentable {
        let image: UIImage
        let progress: CGFloat

        func makeUIView(context: Context) -> BentPageUIView { BentPageUIView(image: image) }

        func updateUIView(_ view: BentPageUIView, context: Context) { view.bend(progress: progress) }

        func sizeThatFits(_ proposal: ProposedViewSize, uiView: BentPageUIView, context: Context) -> CGSize? {
            image.size
        }
    }
}

private final class BentPageUIView: UIView {
    /// 大きさのない層を綴じ目の中央に置き、そこを遠近感の中心にする。
    private let stage = CALayer()
    private var strips: [(page: CALayer, shade: CALayer)] = []
    private let pageSize: CGSize

    init(image: UIImage) {
        pageSize = image.size
        super.init(frame: CGRect(origin: .zero, size: image.size))
        isUserInteractionEnabled = false

        var perspective = CATransform3DIdentity
        perspective.m34 = -1 / (pageSize.width * PageBend.cameraDistance)
        stage.sublayerTransform = perspective
        stage.position = CGPoint(x: 0, y: pageSize.height / 2)
        layer.addSublayer(stage)

        let shadow = Self.silhouette(of: image)
        let stripWidth = pageSize.width / CGFloat(PageBend.stripCount)
        // 隣と少し重ね、切れ目に下のページが見えないようにする。
        let overlap = 1 / image.scale
        for index in 0..<PageBend.stripCount {
            let isLast = index == PageBend.stripCount - 1
            let bounds = CGRect(x: 0, y: 0, width: stripWidth + (isLast ? 0 : overlap), height: pageSize.height)
            let contentsRect = CGRect(
                x: CGFloat(index) / CGFloat(PageBend.stripCount),
                y: 0,
                width: bounds.width / pageSize.width,
                height: 1
            )
            let page = CALayer()
            let shade = CALayer()
            for (layer, contents) in [(page, image.cgImage), (shade, shadow.cgImage)] {
                layer.anchorPoint = CGPoint(x: 0, y: 0.5)
                layer.bounds = bounds
                layer.contents = contents
                layer.contentsRect = contentsRect
            }
            shade.position = CGPoint(x: 0, y: pageSize.height / 2)
            page.addSublayer(shade)
            stage.addSublayer(page)
            strips.append((page, shade))
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func bend(progress: CGFloat) {
        CATransaction.begin()
        // 動きはSwiftUIがコマごとに決めるので、層の自動の動きは止める。
        CATransaction.setDisableActions(true)
        stage.isHidden = progress >= 1
        for (strip, segment) in zip(strips, PageBend.segments(progress: progress)) {
            let origin = CATransform3DMakeTranslation(segment.x * pageSize.width, 0, segment.z * pageSize.width)
            strip.page.transform = CATransform3DRotate(origin, -segment.angle, 0, 1, 0)
            // 起き上がった面ほど暗くする。
            strip.shade.opacity = Float(max(sin(segment.angle), 0) * 0.22)
        }
        CATransaction.commit()
    }

    /// 角の丸みの外まで暗くならないように、紙と同じ形の影を作る。
    private static func silhouette(of image: UIImage) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        return UIGraphicsImageRenderer(size: image.size, format: format).image { context in
            image.draw(at: .zero)
            context.cgContext.setBlendMode(.sourceIn)
            UIColor(AppColor.shadow).setFill()
            context.cgContext.fill(CGRect(origin: .zero, size: image.size))
        }
    }
}

/// 紙のしなり方と、指の動きの対応を決める。長さは紙の幅を1とする。
nonisolated enum PageBend {
    static let stripCount = 36
    static let minimumDrag: CGFloat = 12
    /// 小さくするほど、手前に起き上がった紙が大きく見える。
    static let cameraDistance: CGFloat = 4

    struct Segment {
        /// 綴じ目側の端の位置。`z`は手前が正。
        let x: CGFloat
        let z: CGFloat
        /// 本の面からの傾き（ラジアン）
        let angle: CGFloat
    }

    /// 綴じ目の近くを先に起こし、端は途中で少し垂らしながら遅れて付いてこさせる。その差が紙のしなりになる。
    static func segments(progress: CGFloat) -> [Segment] {
        let progress = min(max(progress, 0), 1)
        let spineAngle = .pi / 2 * (1 - pow(1 - progress, 3))
        let edgeAngle = .pi / 2 * pow(progress, 3) - .pi / 5 * sin(.pi * progress)
        let length = 1 / CGFloat(stripCount)
        var x: CGFloat = 0
        var z: CGFloat = 0
        return (0..<stripCount).map { index in
            let fraction = (CGFloat(index) + 0.5) * length
            let segment = Segment(x: x, z: z, angle: spineAngle + (edgeAngle - spineAngle) * fraction)
            x += cos(segment.angle) * length
            z += sin(segment.angle) * length
            return segment
        }
    }

    /// 紙の端の横の位置。0が綴じ目、1が開いた状態。
    static func edge(progress: CGFloat) -> CGFloat {
        segments(progress: progress).reduce(0) { $0 + cos($1.angle) } / CGFloat(stripCount)
    }

    /// 紙の端が指に付いてくるように、動かした距離をめくる量に直す。
    static func progress(translation: CGFloat, width: CGFloat, isForward: Bool) -> CGFloat {
        guard width > 0 else { return isForward ? 0 : 1 }
        let distance = max((isForward ? -translation : translation) - minimumDrag, 0) / width
        let target = isForward ? 1 - distance : distance
        if target >= 1 { return 0 }
        if target <= 0 { return 1 }
        // 端の位置はめくるほど綴じ目に近づくので、半分ずつ絞り込む。
        var range: (low: CGFloat, high: CGFloat) = (0, 1)
        for _ in 0..<16 {
            let middle = (range.low + range.high) / 2
            if edge(progress: middle) > target { range.low = middle } else { range.high = middle }
        }
        return (range.low + range.high) / 2
    }

    /// 指を離したとき、めくる向きに半分を超えて動く勢いがあるか。なければ元に戻す。
    static func shouldTurn(predictedTranslation: CGFloat, width: CGFloat, isForward: Bool) -> Bool {
        (isForward ? -predictedTranslation : predictedTranslation) > width / 2
    }
}

#if DEBUG
#Preview {
    @Previewable @State var currentPage = 0
    BookPageView(theme: .sage) {
        PageTurnView(currentPage: currentPage, pageCount: 4, goToPage: { currentPage = $0 }) { context in
            Button("\(context.index + 1)ページ目") { context.turnPage(context.index + 1) }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .pagePaper()
        }
    }
    .padding()
    .background(AppColor.background)
}
#endif
