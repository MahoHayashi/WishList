import SwiftUI

/// 達成済みのWishの思い出を見る画面。写真、達成日、コメントを並べる。
struct WishMemoryView<Editor: View>: View {
    let wish: Wish
    let memory: WishMemory
    let category: Category?
    let photoClient: PhotoClient
    @ViewBuilder let editor: () -> Editor

    @State private var isEditing = false
    @State private var shownPhotoID: UUID?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.formItem) {
                if !memory.photos.isEmpty { photos }
                title
                if !memory.comment.isEmpty { comment }
                if memory.isEmpty { emptyMessage }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(AppSpacing.screenHorizontal)
        }
        .scrollBounceBehavior(.basedOnSize)
        .topBar(background: AppColor.surface) {
            SheetHeader(
                title: "思い出",
                titleFont: .formSheetTitle,
                submitTitle: "編集",
                canSubmit: true,
                close: { dismiss() },
                submit: { isEditing = true }
            )
            .padding(.top, AppSpacing.screenHorizontal)
        }
        .background(AppColor.surface)
        .presentationDetents([.large])
        .sheet(isPresented: $isEditing) { editor() }
    }

    // MARK: - 写真

    private var photos: some View {
        VStack(spacing: AppSpacing.formInner) {
            ScrollView(.horizontal) {
                HStack(spacing: AppSpacing.cardGap) {
                    ForEach(Array(memory.photos.enumerated()), id: \.element.id) { index, photo in
                        // 縦の写真も横の写真も、切り抜かずに全体を見せる。
                        PhotoView(photo: photo, maxPixelSize: 1600, contentMode: .fit, photoClient: photoClient)
                            .aspectRatio(1, contentMode: .fit)
                            .clipShape(.rect(cornerRadius: AppRadius.menu))
                            .containerRelativeFrame(.horizontal)
                            .accessibilityElement(children: .ignore)
                            .accessibilityAddTraits(.isImage)
                            .accessibilityLabel("写真、\(memory.photos.count)枚中\(index + 1)枚目")
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $shownPhotoID)
            .scrollIndicators(.hidden)
            if memory.photos.count > 1 { pageDots }
        }
        // 最初に代表の写真を出す。
        .onAppear { shownPhotoID = memory.representativePhoto?.id }
    }

    private var pageDots: some View {
        HStack(spacing: 6) {
            ForEach(memory.photos) { photo in
                Capsule()
                    .fill(photo.id == shownPhotoID ? AppColor.accent : AppColor.lineStrong)
                    // 色だけでなく、長さでも今の写真が分かるようにする。
                    .frame(width: photo.id == shownPhotoID ? 16 : 6, height: 6)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }

    // MARK: - 文字

    private var title: some View {
        VStack(alignment: .leading, spacing: AppSpacing.formInner) {
            Text(wish.title)
                .font(AppFont.chapterTitle.font)
                .foregroundStyle(AppColor.textStrong)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: AppSpacing.formInner) {
                if let category { CategoryTag(category: category) }
                if let date = wish.completedDate {
                    Text("達成 \(date.displayText)")
                        .font(AppFont.caption.font)
                        .foregroundStyle(AppColor.textSub)
                        .accessibilityLabel("達成 \(date.spokenText)")
                }
            }
        }
    }

    private var comment: some View {
        Text(memory.comment)
            .font(AppFont.input.font)
            .foregroundStyle(AppColor.text)
            .lineSpacing(6)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(AppSpacing.cardPadding)
            .background(AppColor.surfaceTint, in: .rect(cornerRadius: AppRadius.card))
    }

    private var emptyMessage: some View {
        VStack(spacing: AppSpacing.cardPadding) {
            FlowerIllustration(
                petal: Color(.Palette.Illustration.stampPink),
                center: Color(.Palette.Illustration.flowerGold),
                size: 56
            )
            .accessibilityHidden(true)
            Text("写真やコメントを残しておくと、\nあとから思い出を見返せます。")
                .font(AppFont.input.font)
                .foregroundStyle(AppColor.textSub)
                .multilineTextAlignment(.center)
            Button("思い出を残す") { isEditing = true }
                .buttonStyle(.primary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, AppSpacing.section * 2)
    }
}

#if DEBUG
private struct WishMemoryPreview: View {
    var isEmpty = false

    var body: some View {
        if let book = WishBook.samples.first, let categories = try? Category.presets(for: book.id),
           let wish = Wish.detailSamples(for: book, categories: categories).first {
            WishMemoryView(
                wish: wish,
                memory: isEmpty ? WishMemory(for: wish) : WishMemory.samples(for: [wish]).first ?? WishMemory(for: wish),
                category: categories.first,
                photoClient: .preview
            ) { Text("編集") }
        }
    }
}

#Preview("写真とコメントがあるとき") { WishMemoryPreview() }

#Preview("まだ何もないとき") { WishMemoryPreview(isEmpty: true) }

#Preview("文字サイズ最大") { WishMemoryPreview().dynamicTypeSize(.accessibility5) }
#endif
