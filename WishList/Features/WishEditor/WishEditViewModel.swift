import Foundation
import Observation

/// Wishと、その思い出を編集するシートの入力、保存、削除を受け持つ。
@MainActor
@Observable
final class WishEditViewModel {
    var title: String
    /// `nil`はカテゴリ未選択。
    private(set) var categoryID: UUID?
    var dateKind: WishDateKind
    var date: LocalDate
    /// 達成日。`nil`は未達成。達成の切り替えは一覧の丸で行い、ここでは日付だけを変える。
    var completedDate: LocalDate?
    var comment: String
    /// 写真は、保存するまで今の思い出に反映しない。
    private(set) var memory: WishMemory
    /// 選んだ写真を取り込んでいる途中。
    private(set) var isAddingPhotos = false
    /// 達成日に選べる最後の日。
    let today: LocalDate
    /// 保存や削除に失敗したときのメッセージ。画面が閉じると`nil`に戻す。
    var errorMessage: String?
    private(set) var errorTitle = ""
    private(set) var isSaving = false

    private let wish: Wish
    private let wishClient: WishClient
    private let memoryClient: MemoryClient
    private let photoClient: PhotoClient
    private let originalMemory: WishMemory
    private let now: () -> Date

    init(
        wish: Wish,
        memory: WishMemory,
        wishClient: WishClient,
        memoryClient: MemoryClient,
        photoClient: PhotoClient,
        timeZone: TimeZone = .current,
        now: @escaping () -> Date = { .now }
    ) {
        self.wish = wish
        self.memory = memory
        originalMemory = memory
        comment = memory.comment
        self.wishClient = wishClient
        self.memoryClient = memoryClient
        self.photoClient = photoClient
        self.now = now
        title = wish.title
        categoryID = wish.categoryID
        dateKind = wish.plannedDate != nil ? .planned : wish.dueDate != nil ? .due : .none
        today = LocalDate(now(), in: timeZone)
        date = wish.plannedDate ?? wish.dueDate ?? today
        completedDate = wish.completedDate
    }

    var canSave: Bool {
        !isSaving && !isAddingPhotos && !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// 選んでいるカテゴリをもう一度押すと、未選択に戻す。
    func toggleCategory(_ id: UUID) {
        categoryID = categoryID == id ? nil : id
    }

    /// コメントは叶えたときの気持ちを書く欄なので、達成する前は出さない。達成を取り消しても、書いてあれば残す。
    var showsComment: Bool { completedDate != nil || !originalMemory.comment.isEmpty }

    // MARK: - 写真

    /// 選んだ写真を順に取り込む。読めない写真があれば、理由を出してそこで止める。
    func addPhotos(_ sources: [() async throws -> Data?]) async {
        guard !isSaving, !isAddingPhotos else { return }
        isAddingPhotos = true
        defer { isAddingPhotos = false }
        do {
            for source in sources {
                guard memory.remainingPhotoCount > 0 else { throw DomainError.validation(.tooManyPhotos) }
                guard let data = try await source() else { throw DomainError.validation(.unreadablePhoto) }
                try memory.add(try await photoClient.add(data))
            }
        } catch {
            errorTitle = "写真を追加できませんでした"
            errorMessage = error.localizedDescription
        }
    }

    func removePhoto(_ photo: WishPhoto) { memory.removePhoto(id: photo.id) }

    func setRepresentative(_ photo: WishPhoto) { memory.setRepresentative(photoID: photo.id) }

    func movePhoto(_ photo: WishPhoto, by offset: Int) { memory.movePhoto(id: photo.id, by: offset) }

    // MARK: - 保存と削除

    /// 保存できたら`true`を返す。できなかったときは、理由を`errorMessage`に入れる。
    func save() async -> Bool {
        guard canSave else { return false }
        return await perform(errorTitle: "保存できませんでした") {
            var edited = wish
            try edited.rename(to: title)
            edited.categoryID = categoryID
            edited.plannedDate = dateKind == .planned ? date : nil
            edited.dueDate = dateKind == .due ? date : nil
            edited.completedDate = completedDate
            edited.updatedAt = now()
            try await wishClient.save(edited)
            memory.comment = comment.trimmingCharacters(in: .whitespacesAndNewlines)
            // 途中で失敗しても、もう一度保存すれば残りが保存される。
            if memory != originalMemory { try await memoryClient.save(memory) }
        }
    }

    /// 完全に削除できたら`true`を返す。できなかったときは、理由を`errorMessage`に入れる。
    func delete() async -> Bool {
        guard !isSaving else { return false }
        return await perform(errorTitle: "削除できませんでした") {
            try await wishClient.delete(wish.id)
        }
    }

    private func perform(errorTitle: String, _ action: () async throws -> Void) async -> Bool {
        isSaving = true
        defer { isSaving = false }
        do {
            try await action()
            return true
        } catch {
            self.errorTitle = errorTitle
            errorMessage = error.localizedDescription
            return false
        }
    }
}
