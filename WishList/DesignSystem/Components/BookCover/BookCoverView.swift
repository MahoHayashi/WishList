import SwiftUI

/// 本棚に並べる本の表紙。
///
/// デザインの146×188を基準に、与えられた幅に合わせて文字や飾りも同じ割合で拡大する。
struct BookCoverView: View {
    let title: String
    let theme: BookThemeColor
    let decoration: BookDecoration
    /// `nil`（期限なし）のときは、表紙に何も書かない。
    let period: BookPeriod?
    let progress: WishProgress

    private static let baseSize = CGSize(width: 146, height: 188)

    var body: some View {
        GeometryReader { geometry in
            cover(scale: geometry.size.width / Self.baseSize.width)
        }
        .aspectRatio(Self.baseSize, contentMode: .fit)
        .contentShape(.rect)
            // 文字がラベルからあふれないよう、標準より大きくしない。内容は読み上げでも分かる。
            .dynamicTypeSize(...DynamicTypeSize.large)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
            .accessibilityValue(spokenDetail)
    }

    private var spokenDetail: String {
        let achievement = "\(progress.totalCount)個中\(progress.completedCount)個達成"
        guard let period else { return achievement }
        return "\(period.displayText)、\(achievement)"
    }

    private func cover(scale: CGFloat) -> some View {
        BookCoverBase(theme: theme, spineWidth: 14 * scale)
            .overlay(alignment: .topLeading) {
                CoverDecorationView(decoration: decoration)
                    .scaleEffect(scale, anchor: .topLeading)
            }
            .overlay(alignment: .bottom) {
                label(scale: scale)
                    .padding(EdgeInsets(top: 0, leading: 22 * scale, bottom: 9 * scale, trailing: 8 * scale))
            }
    }

    private func label(scale: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(AppFont.coverTitle.font(scale: scale))
                .foregroundStyle(AppColor.textStrong)
                .lineLimit(2)
            if let period {
                Text(period.displayText)
                    .font(AppFont.coverPeriod.font(scale: scale))
                    .foregroundStyle(AppColor.textSub)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            DashedLine()
            Text("\(progress.completedCount) / \(progress.totalCount) Wishes")
                .font(AppFont.tag.font(scale: scale))
                .foregroundStyle(AppColor.text)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.vertical, 2 * scale)
            ProgressBar(fraction: progress.fraction, color: theme.cover)
        }
        .padding(EdgeInsets(top: 6 * scale, leading: 9 * scale, bottom: 9 * scale, trailing: 9 * scale))
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 100 * scale)
        .background(AppColor.surface, in: .rect(cornerRadius: AppRadius.bookLabel))
    }
}

/// 本を作る画面に出す表紙の見本（120×152）。期間と進捗は出さない。
struct BookCoverPreview: View {
    let title: String
    let theme: BookThemeColor
    let decoration: BookDecoration

    private static let decorationScale = 0.82

    var body: some View {
        BookCoverBase(theme: theme, spineWidth: 12)
            .overlay(alignment: .topLeading) {
                CoverDecorationView(decoration: decoration)
                    .scaleEffect(Self.decorationScale, anchor: .topLeading)
            }
            .overlay(alignment: .bottom) {
                Text(title.isEmpty ? "タイトル" : title)
                    .font(AppFont.coverPreviewTitle.font)
                    .foregroundStyle(AppColor.textStrong)
                    .lineLimit(3)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .topLeading)
                    .background(AppColor.surface, in: .rect(cornerRadius: AppRadius.bookLabel))
                    .padding(EdgeInsets(top: 0, leading: 19, bottom: 9, trailing: 7))
            }
            .frame(width: 120, height: 152)
            .dynamicTypeSize(...DynamicTypeSize.large)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("表紙プレビュー")
    }
}

/// 本を選ぶ一覧に並べる、小さな表紙。文字は線で表し、読み上げない。
struct BookCoverThumbnail: View {
    let theme: BookThemeColor
    let decoration: BookDecoration

    private static let scale = AppSize.bookThumbnail.width / 146

    var body: some View {
        BookCoverBase(theme: theme, spineWidth: 5, radiusScale: 0.4)
            .overlay(alignment: .topLeading) {
                CoverDecorationView(decoration: decoration)
                    .scaleEffect(Self.scale, anchor: .topLeading)
            }
            .overlay(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 4) {
                    Capsule().fill(AppColor.checkRing).frame(width: 22, height: 2)
                    Capsule().fill(AppColor.lineStrong).frame(width: 15, height: 2)
                }
                .padding(5)
                .frame(maxWidth: .infinity, minHeight: 23, alignment: .topLeading)
                .background(AppColor.surface, in: .rect(cornerRadius: AppRadius.bookLabel / 2))
                .padding(EdgeInsets(top: 0, leading: 9, bottom: 5, trailing: 4))
            }
            .frame(width: AppSize.bookThumbnail.width, height: AppSize.bookThumbnail.height)
            .accessibilityHidden(true)
    }
}

/// 表紙の色と背表紙。
private struct BookCoverBase: View {
    let theme: BookThemeColor
    let spineWidth: CGFloat
    /// 小さな表紙では、角丸も小さくする。
    var radiusScale: CGFloat = 1

    var body: some View {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: AppRadius.bookSpine * radiusScale,
            bottomLeadingRadius: AppRadius.bookSpine * radiusScale,
            bottomTrailingRadius: AppRadius.bookEdge * radiusScale,
            topTrailingRadius: AppRadius.bookEdge * radiusScale
        )
        shape
            // 右と下の縁を少し暗くして、厚みを出す。
            .fill(theme.cover.shadow(.inner(color: AppColor.shadow.opacity(0.1), radius: 0, x: -1, y: -2)))
            .overlay(alignment: .leading) {
                theme.spine
                    .frame(width: spineWidth)
                    .overlay(alignment: .trailing) {
                        AppColor.surface.opacity(0.35)
                            .frame(width: 1)
                            .offset(x: 1)
                    }
            }
            .clipShape(shape)
            // まとめてから影を付ける。まとめないと、背表紙にも影が付く。
            .compositingGroup()
            .appShadow(.book)
    }
}

/// 進捗バー。割合は近くの文字で伝えるため、読み上げない。
struct ProgressBar: View {
    let fraction: Double
    let color: Color
    var height: CGFloat = 5

    var body: some View {
        Capsule()
            .fill(AppColor.track)
            .overlay {
                GeometryReader { geometry in
                    Capsule()
                        .fill(color)
                        .frame(width: geometry.size.width * min(max(fraction, 0), 1))
                }
            }
            .clipShape(.capsule)
            .frame(height: height)
            .accessibilityHidden(true)
    }
}

private struct DashedLine: View {
    // 表紙より長く描くと、見た目を切り取っても、押せる範囲が表紙の外まで広がる。
    private nonisolated struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            Path { path in
                path.move(to: CGPoint(x: rect.minX, y: rect.midY))
                path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            }
        }
    }

    var body: some View {
        Line()
            .stroke(Color(.Palette.Illustration.dashedLine), style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
            .frame(height: 1)
    }
}

#if DEBUG
/// 6種類の飾りと色の一覧。プレビュー用。
struct BookCoverCatalog: View {
    private var samples: [(title: String, theme: BookThemeColor, decoration: BookDecoration, completed: Int, total: Int)] {
        [
            ("2027年に\n叶えたいこと", .dustyPink, .photoAndFlower, 25, 100),
            ("夏休みにしたい\n30のこと", .sage, .bouquet, 30, 30),
            ("ふたりで叶える\n50のこと", .blue, .photo, 18, 50),
            ("大学卒業までに\nやりたいこと", .camel, .garland, 12, 40),
            ("とても長いタイトルを付けたときに二行で収まるか", .lavender, .flower, 0, 0),
            ("旅", .beige, .plain, 1234, 5678),
        ]
    }
    private var period: BookPeriod? {
        guard let start = YearMonth(year: 2026, month: 4), let end = YearMonth(year: 2027, month: 3) else { return nil }
        return try? BookPeriod(start: start, end: end)
    }

    var body: some View {
        LazyVGrid(columns: [GridItem(), GridItem()], spacing: 24) {
            ForEach(samples, id: \.title) { sample in
                BookCoverView(
                    title: sample.title,
                    theme: sample.theme,
                    decoration: sample.decoration,
                    period: sample.theme == .blue ? nil : period,
                    progress: WishProgress(completedCount: sample.completed, totalCount: sample.total)
                )
            }
            BookCoverPreview(title: "2027年に叶えたいこと", theme: .dustyPink, decoration: .photoAndFlower)
            BookCoverPreview(title: "", theme: .camel, decoration: .garland)
        }
        .padding()
        .background(AppColor.background)
    }
}

#Preview {
    ScrollView { BookCoverCatalog() }
}
#endif
