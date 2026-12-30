import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import WishList

struct PhotoStoreTests {
    private func withStore(_ body: (PhotoStore) async throws -> Void) async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        try await body(PhotoStore(folder: folder))
    }

    /// 位置情報と、横向きに撮ったことを示す情報の付いた写真。
    private func makePhotoData(width: Int = 2400, height: Int = 1200) throws -> Data {
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ))
        context.setFillColor(red: 1, green: 0.5, blue: 0, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let data = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, try #require(context.makeImage()), [
            kCGImagePropertyOrientation: 6,
            kCGImagePropertyGPSDictionary: [
                kCGImagePropertyGPSLatitude: 35.0, kCGImagePropertyGPSLatitudeRef: "N",
                kCGImagePropertyGPSLongitude: 135.7, kCGImagePropertyGPSLongitudeRef: "E",
            ],
        ] as CFDictionary)
        #expect(CGImageDestinationFinalize(destination))
        return data as Data
    }

    private func properties(_ data: Data) throws -> [CFString: Any] {
        let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
        return try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
    }

    @Test func 縮小して向きを直し位置情報を残さない() async throws {
        try await withStore { store in
            let data = try makePhotoData()
            #expect(try properties(data)[kCGImagePropertyGPSDictionary] != nil)

            let photo = try await store.add(data)
            let saved = try properties(Data(contentsOf: store.folder.appending(path: photo.path)))
            #expect(saved[kCGImagePropertyPixelWidth] as? Int == 800)
            #expect(saved[kCGImagePropertyPixelHeight] as? Int == 1600)
            #expect(saved[kCGImagePropertyGPSDictionary] == nil)

            let thumbnail = try await store.load(photo, maxPixelSize: 320)
            #expect((thumbnail.width, thumbnail.height) == (160, 320))
            let row = try await store.load(photo, maxPixelSize: 100)
            #expect(max(row.width, row.height) == 100)
        }
    }

    @Test func 画像でないデータは保存しない() async throws {
        try await withStore { store in
            await #expect(throws: DomainError.validation(.unreadablePhoto)) {
                try await store.add(Data("写真ではない".utf8))
            }
            #expect(!FileManager.default.fileExists(atPath: store.folder.path))
        }
    }

    @Test func 使われていないファイルだけを片付ける() async throws {
        try await withStore { store in
            // フォルダがなくても失敗しない。
            await store.removeFiles(except: [])
            let used = try await store.add(try makePhotoData(width: 40, height: 40))
            let unused = try await store.add(try makePhotoData(width: 40, height: 40))
            await store.removeFiles(except: [used])

            _ = try await store.load(used, maxPixelSize: 1600)
            await #expect(throws: DomainError.storage) { try await store.load(unused, maxPixelSize: 1600) }
            #expect(try FileManager.default.contentsOfDirectory(atPath: store.folder.path).count == 2)

            await store.remove([used])
            #expect(try FileManager.default.contentsOfDirectory(atPath: store.folder.path) == [])
        }
    }
}
