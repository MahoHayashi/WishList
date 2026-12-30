import Foundation
import Testing
@testable import WishList

struct WishMemoryTests {
    private func makeMemory(photos: Int) -> WishMemory {
        WishMemory(wishID: UUID(), bookID: UUID(), photos: (0..<photos).map { _ in .sample() })
    }

    @Test func 写真は5枚まで() throws {
        var memory = makeMemory(photos: 4)
        #expect(memory.remainingPhotoCount == 1)
        try memory.add(.sample())
        #expect(memory.remainingPhotoCount == 0)
        var full = memory
        #expect(throws: DomainError.validation(.tooManyPhotos)) { try full.add(.sample()) }
        #expect(full == memory)
    }

    @Test func 代表の写真を消すと先頭の写真になる() {
        var memory = makeMemory(photos: 3)
        let photos = memory.photos
        #expect(memory.representativePhoto == photos[0])
        memory.setRepresentative(photoID: photos[2].id)
        #expect(memory.representativePhoto == photos[2])

        memory.removePhoto(id: photos[2].id)
        #expect(memory.representativePhoto == photos[0])
        // この思い出にない写真は、代表にできない。
        memory.setRepresentative(photoID: UUID())
        #expect(memory.representativePhoto == photos[0])
    }

    @Test func 並べ替えても代表の写真は変わらず端では動かない() {
        var memory = makeMemory(photos: 3)
        let photos = memory.photos
        memory.movePhoto(id: photos[0].id, by: 1)
        #expect(memory.photos == [photos[1], photos[0], photos[2]])
        #expect(memory.representativePhoto == photos[0])

        memory.movePhoto(id: photos[1].id, by: -1)
        memory.movePhoto(id: photos[2].id, by: 1)
        #expect(memory.photos == [photos[1], photos[0], photos[2]])
    }
}
