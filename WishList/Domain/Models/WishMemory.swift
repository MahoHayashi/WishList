import Foundation

/// Wishに残す思い出。写真とコメントを持つ。何も残していないWishには作らなくてよい。
nonisolated struct WishMemory: Equatable, Sendable {
    /// 1つのWishに付けられる写真の枚数。
    static let maximumPhotoCount = 5

    let wishID: UUID
    let bookID: UUID
    var comment: String
    /// 並び順。
    private(set) var photos: [WishPhoto]
    /// 選んだ代表の写真。`nil`は選んでいない。
    private var chosenPhotoID: UUID?

    init(wishID: UUID, bookID: UUID, comment: String = "", photos: [WishPhoto] = [], representativePhotoID: UUID? = nil) {
        self.wishID = wishID
        self.bookID = bookID
        self.comment = comment
        self.photos = photos
        chosenPhotoID = representativePhotoID
    }

    init(for wish: Wish) {
        self.init(wishID: wish.id, bookID: wish.bookID)
    }

    /// 一覧に出す写真。選んでいないときや、選んだ写真を消したときは先頭の写真。
    var representativePhoto: WishPhoto? {
        photos.first { $0.id == chosenPhotoID } ?? photos.first
    }

    var isEmpty: Bool { photos.isEmpty && comment.isEmpty }

    var remainingPhotoCount: Int { max(Self.maximumPhotoCount - photos.count, 0) }

    mutating func add(_ photo: WishPhoto) throws(DomainError) {
        guard remainingPhotoCount > 0 else { throw .validation(.tooManyPhotos) }
        photos.append(photo)
    }

    mutating func removePhoto(id: UUID) {
        photos.removeAll { $0.id == id }
        if chosenPhotoID == id { chosenPhotoID = nil }
    }

    mutating func setRepresentative(photoID: UUID) {
        if photos.contains(where: { $0.id == photoID }) { chosenPhotoID = photoID }
    }

    /// 写真を前（負の数）か後ろに動かす。代表の写真は変わらない。
    mutating func movePhoto(id: UUID, by offset: Int) {
        guard let index = photos.firstIndex(where: { $0.id == id }), photos.indices.contains(index + offset) else { return }
        // 選んでいないと「先頭の写真」が代表なので、並べ替えで変わらないように決めておく。
        chosenPhotoID = representativePhoto?.id
        photos.insert(photos.remove(at: index), at: index + offset)
    }
}

/// 思い出やプロフィールの写真1枚。画像はファイルにあり、ここでは場所だけを持つ。
nonisolated struct WishPhoto: Identifiable, Hashable, Codable, Sendable {
    let id: UUID
    /// 写真のフォルダからの相対パス。
    let path: String
    let thumbnailPath: String
}
