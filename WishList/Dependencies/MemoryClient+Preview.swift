#if DEBUG
import CoreGraphics
import Foundation

// プレビュー用のデータ。アプリの画面には出さない。

nonisolated extension MemoryClient {
    /// 渡した思い出を1回だけ流す。保存はしない。
    static func preview(_ memories: [WishMemory]) -> MemoryClient {
        MemoryClient(
            observeAll: { AsyncThrowingStream { $0.yield(memories) } },
            observe: { bookID in
                AsyncThrowingStream { $0.yield(memories.filter { $0.bookID == bookID }) }
            },
            save: { _ in }
        )
    }
}

nonisolated extension PhotoClient {
    /// 写真の代わりに、idごとに色の違う絵を返す。
    static let preview = PhotoClient(
        add: { _ in .sample() },
        load: { photo, maxPixelSize in
            let size = min(maxPixelSize, 800)
            guard let context = CGContext(
                data: nil, width: size, height: size * 3 / 4, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            ) else { throw DomainError.storage }
            let hue = CGFloat(photo.id.uuid.0) / 255
            let unit = CGFloat(size)
            context.setFillColor(red: 0.95, green: 0.86, blue: 0.70 + 0.2 * hue, alpha: 1)
            context.fill(CGRect(x: 0, y: 0, width: unit, height: unit))
            context.setFillColor(red: 0.72, green: 0.45 + 0.3 * hue, blue: 0.40, alpha: 1)
            context.fillEllipse(in: CGRect(x: -unit * 0.2, y: -unit * 0.5, width: unit * 1.4, height: unit * 0.8))
            context.setFillColor(red: 1, green: 0.97, blue: 0.88, alpha: 1)
            context.fillEllipse(in: CGRect(x: unit * 0.68, y: unit * 0.48, width: unit * 0.16, height: unit * 0.16))
            guard let image = context.makeImage() else { throw DomainError.storage }
            return image
        }
    )
}

nonisolated extension WishPhoto {
    static func sample() -> WishPhoto {
        let id = UUID()
        return WishPhoto(id: id, path: "\(id).jpg", thumbnailPath: "\(id)-thumbnail.jpg")
    }
}

nonisolated extension WishMemory {
    /// 1つ目の達成済みのWishに、写真3枚とコメントを付ける。
    static func samples(for wishes: [Wish]) -> [WishMemory] {
        guard let wish = wishes.first(where: \.isCompleted) else { return [] }
        return [WishMemory(
            wishID: wish.id,
            bookID: wish.bookID,
            comment: "朝早く行ったら空いていて、ゆっくり見られた。\n帰りに食べたおだんごもおいしかった！",
            photos: [.sample(), .sample(), .sample()]
        )]
    }
}
#endif
