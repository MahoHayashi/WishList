import SwiftUI

/// Bingoの表。
///
/// `result`を渡すと、達成したマスとそろったラインも描く。`tapCell`を渡すと、FREE以外のマスを押せる。
/// `cellMenu`も渡すと、Wishのあるマスは、押したときにメニューを出す。
struct BingoGrid<CellMenu: View>: View {
    enum Style {
        /// 本のページに置く、Wishのタイトルが読める表。
        case page
        /// 一覧のカードに置く、文字のない小さな表。
        case mini
    }

    let card: BingoCard
    var result: BingoResult?
    /// 置いてあるWishのタイトル。
    let title: (_ wishID: UUID) -> String?
    var tapCell: ((_ position: Int) -> Void)?
    /// めくっている間の画像に描くとき。メニューは画像にできないので、見た目だけを描く。
    var isImage = false
    var style = Style.page
    var cellMenu: ((_ wishID: UUID, _ position: Int) -> CellMenu)?

    private var side: Int { card.size.rawValue }
    private var isLarge: Bool { card.size == .three }

    private var spacing: CGFloat {
        switch style {
        case .page: isLarge ? AppSpacing.bingoCell : AppSpacing.bingoCellDense
        case .mini: isLarge ? AppSpacing.bingoMiniCell : AppSpacing.bingoMiniCellDense
        }
    }

    private var checkSize: CGFloat {
        switch style {
        case .page: isLarge ? AppSize.bingoCheck : AppSize.bingoCheckDense
        case .mini: isLarge ? AppSize.bingoMiniCheck : AppSize.bingoMiniCheckDense
        }
    }

    private var cornerRadius: CGFloat {
        switch style {
        case .page: AppRadius.bingoCell
        case .mini: isLarge ? AppRadius.bingoMiniCell : AppRadius.bingoMiniCellDense
        }
    }

    var body: some View {
        Grid(horizontalSpacing: spacing, verticalSpacing: spacing) {
            ForEach(0..<side, id: \.self) { row in
                GridRow {
                    ForEach(0..<side, id: \.self) { column in
                        cell(at: row * side + column)
                    }
                }
            }
        }
        // 線をマスの下に敷き、間のすき間だけに見せる。上に引くと、Wishの文字が読みにくくなる。
        .background {
            if let result, !result.lines.isEmpty {
                BingoLinesShape(lines: result.lines, size: card.size)
                    .stroke(AppColor.accent, lineWidth: style == .page ? 8 : 5)
                    .accessibilityHidden(true)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        // マスは表の幅で決まり、文字に合わせて広げられない。全文はVoiceOverとWishの一覧で読める。
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    @ViewBuilder
    private func cell(at position: Int) -> some View {
        let content = BingoCell(
            content: content(at: position),
            color: color(at: position),
            font: font,
            checkSize: checkSize,
            cornerRadius: cornerRadius,
            showsText: style == .page,
            showsPlus: tapCell != nil,
            isInLine: isInLine(position)
        )
        if isImage || position == card.freePosition || tapCell == nil {
            content
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spokenLabel(at: position))
        } else if let cellMenu, let wishID = card.wishIDs[position] {
            Menu { cellMenu(wishID, position) } label: { content }
                .buttonStyle(.plain)
                .accessibilityLabel(spokenLabel(at: position))
        } else if let tapCell {
            Button { tapCell(position) } label: { content }
                .buttonStyle(.plain)
                .accessibilityLabel(spokenLabel(at: position))
                .accessibilityHint(card.wishIDs[position] == nil ? "Wishを選びます" : "Wishを変えるか、外します")
        }
    }

    private func content(at position: Int) -> BingoCell.Content {
        if position == card.freePosition { return .free }
        guard let wishID = card.wishIDs[position], let title = title(wishID) else { return .empty }
        return .wish(title: title, isCompleted: result?.completedPositions.contains(position) ?? false)
    }

    private func isInLine(_ position: Int) -> Bool {
        result?.lines.contains { $0.positions(in: card.size).contains(position) } ?? false
    }

    /// どの大きさでも、縦と横に隣り合うマスが同じ色にならない順番。
    private func color(at position: Int) -> Color {
        AppColor.bingoCells[(position / side * 3 + position % side) % AppColor.bingoCells.count]
    }

    private var font: Font {
        switch card.size {
        case .three: AppFont.bingoCellLarge.font
        case .four: AppFont.bingoCellMedium.font
        case .five: AppFont.bingoCellSmall.font
        }
    }

    private func spokenLabel(at position: Int) -> String {
        let place = "\(position / side + 1)行\(position % side + 1)列"
        let line = isInLine(position) ? ["ライン達成"] : []
        let detail = switch content(at: position) {
        case .free: ["FREE"]
        case .empty: ["空きマス"]
        case .wish(let title, let isCompleted): isCompleted ? [title, "達成済み"] : [title]
        }
        return ([place] + detail + line).joined(separator: "、")
    }
}

extension BingoGrid where CellMenu == EmptyView {
    init(
        card: BingoCard,
        result: BingoResult? = nil,
        title: @escaping (_ wishID: UUID) -> String?,
        tapCell: ((_ position: Int) -> Void)? = nil
    ) {
        self.init(card: card, result: result, title: title, tapCell: tapCell, isImage: false, cellMenu: nil)
    }

    /// 文字のない小さな表。
    init(mini card: BingoCard, result: BingoResult) {
        self.init(card: card, result: result, title: { _ in "" }, tapCell: nil, style: .mini, cellMenu: nil)
    }
}

/// Bingoの1マス。
private struct BingoCell: View {
    enum Content {
        case empty
        case free
        case wish(title: String, isCompleted: Bool)
    }

    let content: Content
    let color: Color
    let font: Font
    let checkSize: CGFloat
    let cornerRadius: CGFloat
    let showsText: Bool
    let showsPlus: Bool
    let isInLine: Bool

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: cornerRadius) }

    var body: some View {
        // 中身の大きさでマスの形が変わらないよう、正方形の上に重ねる。
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay { inside }
            .clipShape(shape)
            .overlay {
                if isInLine { shape.strokeBorder(AppColor.accent, lineWidth: showsText ? 2.5 : 2) }
            }
            .contentShape(shape)
    }

    @ViewBuilder
    private var inside: some View {
        switch content {
        case .empty:
            shape
                .strokeBorder(AppColor.checkRing, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                .overlay {
                    if showsPlus {
                        Image(systemName: "plus")
                            .font(.system(size: 15))
                            .foregroundStyle(AppColor.textSub)
                    }
                }
        case .free:
            AppColor.surfaceTint
                .overlay {
                    VStack(spacing: 2) {
                        FlowerIllustration(
                            petal: Color(.Palette.Illustration.stampPink),
                            center: Color(.Palette.Illustration.flowerGold),
                            size: showsText ? 26 : checkSize * 1.3
                        )
                        if showsText {
                            Text("FREE").font(font).foregroundStyle(AppColor.textStrong).lineLimit(1).minimumScaleFactor(0.7)
                        }
                    }
                }
        case .wish(let title, let isCompleted):
            color.overlay {
                VStack(spacing: 3) {
                    if isCompleted {
                        Image(systemName: "checkmark")
                            .font(.system(size: checkSize / 2, weight: .bold))
                            .foregroundStyle(AppColor.textStrong)
                            .frame(width: checkSize, height: checkSize)
                            .background(AppColor.sage, in: .circle)
                    }
                    if showsText {
                        Text(title)
                            .font(font)
                            .foregroundStyle(AppColor.textStrong)
                            .multilineTextAlignment(.center)
                            .lineLimit(3)
                            .minimumScaleFactor(0.8)
                    }
                }
                .padding(showsText ? 4 : 0)
            }
        }
    }
}

/// そろったラインのマスをつなぐ線。
private nonisolated struct BingoLinesShape: Shape {
    let lines: Set<BingoLine>
    let size: BingoSize

    func path(in rect: CGRect) -> Path {
        // マスの間隔を同じ割合で分けても、中央の位置は変わらない。
        let step = CGSize(width: rect.width / CGFloat(size.rawValue), height: rect.height / CGFloat(size.rawValue))
        func center(of position: Int) -> CGPoint {
            CGPoint(
                x: rect.minX + step.width * (CGFloat(position % size.rawValue) + 0.5),
                y: rect.minY + step.height * (CGFloat(position / size.rawValue) + 0.5)
            )
        }
        return Path { path in
            for line in lines {
                let positions = line.positions(in: size)
                guard let first = positions.first, let last = positions.last else { continue }
                path.move(to: center(of: first))
                path.addLine(to: center(of: last))
            }
        }
    }
}

#if DEBUG
#Preview {
    ScrollView {
        ForEach(BingoSize.allCases, id: \.self) { size in
            let sample = BingoCard.sample(size: size)
            BingoGrid(
                card: sample.card,
                result: BingoEngine.evaluate(sample.card, wishes: sample.wishes),
                title: { id in sample.wishes.first { $0.id == id }?.title }
            )
            BingoGrid(card: sample.card, title: { id in sample.wishes.first { $0.id == id }?.title }, tapCell: { _ in })
        }
        .padding()
    }
    .background(AppColor.surface)
}
#endif
