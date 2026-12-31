import SwiftUI

/// 思い出の写真1枚。ファイルから読み込んで、枠いっぱいか、全体が入る大きさで表示する。
struct PhotoView: View {
    private enum Phase {
        case loading
        case loaded(CGImage)
        case failed
    }

    let photo: WishPhoto
    let maxPixelSize: Int
    var contentMode = ContentMode.fill
    let photoClient: PhotoClient

    @State private var phase = Phase.loading

    var body: some View {
        // 写真の縦横比で外側の大きさが変わらないよう、枠の上に重ねる。
        Color.clear
            .overlay {
                switch phase {
                case .loading:
                    EmptyView()
                case .loaded(let image):
                    Image(decorative: image, scale: 1)
                        .resizable()
                        .aspectRatio(contentMode: contentMode)
                case .failed:
                    VStack(spacing: 4) {
                        Image(systemName: "photo.badge.exclamationmark")
                        Text("読み込めません").font(AppFont.tag.font)
                    }
                    .foregroundStyle(AppColor.textSub)
                }
            }
            .background(AppColor.track)
            .clipped()
            .contentShape(.rect)
            .task(id: photo) {
                do {
                    phase = .loaded(try await photoClient.load(photo, maxPixelSize))
                } catch {
                    if !Task.isCancelled { phase = .failed }
                }
            }
    }
}

#if DEBUG
#Preview {
    HStack {
        PhotoView(photo: .sample(), maxPixelSize: 320, photoClient: .preview)
        PhotoView(
            photo: .sample(),
            maxPixelSize: 320,
            photoClient: PhotoClient(add: { _ in throw DomainError.storage }, load: { _, _ in throw DomainError.storage })
        )
    }
    .frame(height: 120)
    .padding()
}
#endif
