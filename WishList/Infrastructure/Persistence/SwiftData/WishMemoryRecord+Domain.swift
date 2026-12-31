import Foundation

nonisolated extension WishMemoryRecord {
    convenience init(_ memory: WishMemory) {
        self.init(
            wishID: memory.wishID,
            bookID: memory.bookID,
            comment: memory.comment,
            representativePhotoID: memory.representativePhoto?.id
        )
    }

    /// 作成後に変わらない`wishID`と`bookID`以外を書き換える。
    func update(from memory: WishMemory) {
        comment = memory.comment
        representativePhotoID = memory.representativePhoto?.id
    }

    func makeMemory(photos: [WishPhoto]) -> WishMemory {
        WishMemory(
            wishID: wishID,
            bookID: bookID,
            comment: comment,
            photos: photos,
            representativePhotoID: representativePhotoID
        )
    }
}

nonisolated extension WishPhotoRecord {
    convenience init(_ photo: WishPhoto, in memory: WishMemory, sortIndex: Int) {
        self.init(
            id: photo.id,
            wishID: memory.wishID,
            bookID: memory.bookID,
            path: photo.path,
            thumbnailPath: photo.thumbnailPath,
            sortIndex: sortIndex
        )
    }

    func makePhoto() -> WishPhoto {
        WishPhoto(id: id, path: path, thumbnailPath: thumbnailPath)
    }
}
