import CoreGraphics
import Foundation
import Observation

/// プロフィールを編集するシートの入力を受け持つ。保存するまで、今のプロフィールには反映しない。
@MainActor
@Observable
final class ProfileEditViewModel {
    var name: String
    private(set) var photo: WishPhoto?
    private(set) var photoImage: CGImage?
    let frameColor: ProfileFrameColor
    private(set) var isAddingPhoto = false
    /// 写真を取り込めなかったときのメッセージ。画面が閉じると`nil`に戻す。
    var errorMessage: String?

    private static let photoPixelSize = 400
    private let photoClient: PhotoClient

    init(profile: UserProfile, photoImage: CGImage?, photoClient: PhotoClient) {
        name = profile.name
        photo = profile.photo
        frameColor = profile.frameColor
        self.photoImage = photoImage
        self.photoClient = photoClient
    }

    var draft: UserProfile {
        UserProfile(name: name.trimmingCharacters(in: .whitespacesAndNewlines), photo: photo, frameColor: frameColor)
    }

    /// 選んだ写真を取り込む。保存せずに閉じた写真のファイルは、次の起動時に片付ける。
    func changePhoto(_ source: () async throws -> Data?) async {
        guard !isAddingPhoto else { return }
        isAddingPhoto = true
        defer { isAddingPhoto = false }
        do {
            guard let data = try await source() else { throw DomainError.validation(.unreadablePhoto) }
            let photo = try await photoClient.add(data)
            photoImage = try await photoClient.load(photo, Self.photoPixelSize)
            self.photo = photo
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func removePhoto() {
        photo = nil
        photoImage = nil
    }
}
