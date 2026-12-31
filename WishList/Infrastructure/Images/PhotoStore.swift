import CoreGraphics
import Foundation
import ImageIO
import OSLog
import UniformTypeIdentifiers

/// 思い出の写真を、端末内のファイルに保存する。
nonisolated struct PhotoStore: Sendable {
    static let photoPixelSize = 1600
    static let thumbnailPixelSize = 320
    private static let quality = 0.8
    private static let logger = Logger(subsystem: "app.hayashi.mapoko.WishList", category: "PhotoStore")

    /// 写真を置くフォルダ。データベースには、ここからの相対パスを保存する。
    let folder: URL

    /// アプリ標準の保存場所。
    static func standard() throws -> PhotoStore {
        let support = try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        )
        return PhotoStore(folder: support.appending(path: "Photos", directoryHint: .isDirectory))
    }

    /// 縮小した写真と、一覧用の小さい画像を保存する。撮影場所などの情報は書き込まない。
    @concurrent
    func add(_ data: Data) async throws -> WishPhoto {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = Self.makeImage(from: source, maxPixelSize: Self.photoPixelSize),
              let thumbnail = Self.makeImage(from: source, maxPixelSize: Self.thumbnailPixelSize)
        else { throw DomainError.validation(.unreadablePhoto) }

        let id = UUID()
        let photo = WishPhoto(id: id, path: "\(id).jpg", thumbnailPath: "\(id)-thumbnail.jpg")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try Self.jpeg(image).write(to: url(photo.path), options: .atomic)
            try Self.jpeg(thumbnail).write(to: url(photo.thumbnailPath), options: .atomic)
            return photo
        } catch {
            Self.logger.error("写真の保存に失敗: \(error)")
            await remove([photo])
            throw DomainError.storage
        }
    }

    @concurrent
    func load(_ photo: WishPhoto, maxPixelSize: Int) async throws -> CGImage {
        let path = maxPixelSize <= Self.thumbnailPixelSize ? photo.thumbnailPath : photo.path
        guard let source = CGImageSourceCreateWithURL(url(path) as CFURL, nil),
              let image = Self.makeImage(from: source, maxPixelSize: maxPixelSize)
        else { throw DomainError.storage }
        return image
    }

    /// ファイルを消す。消せなかったファイルは、次の起動時に`removeFiles(except:)`で片付ける。
    @concurrent
    func remove(_ photos: [WishPhoto]) async {
        for path in photos.flatMap({ [$0.path, $0.thumbnailPath] }) { removeFile(path) }
    }

    /// どの思い出からも使われていないファイルを消す。追加の途中の写真も消えるため、起動時にだけ使う。
    @concurrent
    func removeFiles(except photos: [WishPhoto]) async {
        let used = Set(photos.flatMap { [$0.path, $0.thumbnailPath] })
        // まだ写真を1枚も保存していないときは、フォルダがない。
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        for name in names where !used.contains(name) { removeFile(name) }
    }

    private func removeFile(_ path: String) {
        do {
            try FileManager.default.removeItem(at: url(path))
        } catch CocoaError.fileNoSuchFile {
            // すでにない
        } catch {
            Self.logger.error("写真の削除に失敗: \(error)")
        }
    }

    private func url(_ path: String) -> URL {
        folder.appending(path: path, directoryHint: .notDirectory)
    }

    /// 元の画像をすべて展開せずに、向きを直して縮小する。
    private static func makeImage(from source: CGImageSource, maxPixelSize: Int) -> CGImage? {
        CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ] as CFDictionary)
    }

    private static func jpeg(_ image: CGImage) throws -> Data {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else {
            throw DomainError.storage
        }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw DomainError.storage }
        return data as Data
    }
}

nonisolated extension PhotoClient {
    static func local(_ store: PhotoStore) -> PhotoClient {
        PhotoClient(
            add: { try await store.add($0) },
            load: { try await store.load($0, maxPixelSize: $1) }
        )
    }
}
