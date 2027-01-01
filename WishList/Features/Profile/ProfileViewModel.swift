import CoreGraphics
import Foundation
import Observation

/// 自分のプロフィールを受け持つ。3つのタブのアバターとプロフィールの画面が、同じものを使う。
@MainActor
@Observable
final class ProfileViewModel {
    /// 本と達成したWishの数。
    struct Totals: Equatable {
        let bookCount: Int
        let completedWishCount: Int
    }

    /// 「設定」から開く、前日の通知の設定。
    let reminders: ReminderViewModel
    private(set) var profile: UserProfile
    private(set) var photoImage: CGImage?
    /// 本とWishの両方がそろうまでは`nil`。
    private(set) var totals: Totals?
    /// 数を読み込めなかったときのメッセージ。
    private(set) var totalsErrorMessage: String?
    private(set) var isAddingPhoto = false
    /// 写真を変えられなかったときのメッセージ。画面が閉じると`nil`に戻す。
    var photoErrorMessage: String?

    private var bookCount: Int?
    private var completedWishCount: Int?
    private static let photoPixelSize = 400

    private let profileClient: ProfileClient
    private let bookClient: BookClient
    private let wishClient: WishClient
    private let photoClient: PhotoClient

    init(
        profileClient: ProfileClient, bookClient: BookClient, wishClient: WishClient, photoClient: PhotoClient,
        reminders: ReminderViewModel
    ) {
        self.reminders = reminders
        self.profileClient = profileClient
        self.bookClient = bookClient
        self.wishClient = wishClient
        self.photoClient = photoClient
        profile = profileClient.load()
    }

    convenience init(dependencies: AppDependencies) {
        self.init(
            profileClient: dependencies.profileClient,
            bookClient: dependencies.bookClient,
            wishClient: dependencies.wishClient,
            photoClient: dependencies.photoClient,
            reminders: ReminderViewModel(dependencies: dependencies)
        )
    }

    // MARK: - 変更

    func setFrameColor(_ color: ProfileFrameColor) {
        profile.frameColor = color
        profileClient.save(profile)
    }

    /// 名前と写真を変える。
    func update(name: String, photo: WishPhoto?) {
        profile.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        profile.photo = photo
        profileClient.save(profile)
    }

    /// 選んだ写真を取り込んで、すぐに反映する。
    func changePhoto(_ source: () async throws -> Data?) async {
        guard !isAddingPhoto else { return }
        isAddingPhoto = true
        defer { isAddingPhoto = false }
        do {
            guard let data = try await source() else { throw DomainError.validation(.unreadablePhoto) }
            let photo = try await photoClient.add(data)
            update(name: profile.name, photo: photo)
        } catch {
            photoErrorMessage = error.localizedDescription
        }
    }

    /// 写真が変わるたびに呼ぶ。読めないときは、頭文字か人の絵を出す。
    func loadPhoto() async {
        guard let photo = profile.photo else {
            photoImage = nil
            return
        }
        let image = try? await photoClient.load(photo, Self.photoPixelSize)
        // 読んでいる間に別の写真に変わっていたら、使わない。
        if profile.photo == photo { photoImage = image }
    }

    // MARK: - 本とWishの数

    /// 数の変更を受け取り続ける。画面が閉じると終わる。
    func observeTotals() async {
        totalsErrorMessage = nil
        do {
            // どちらかが失敗したら、もう片方も止める。
            try await withThrowingTaskGroup(of: Void.self) { group in
                group.addTask { try await self.observeBooks() }
                group.addTask { try await self.observeWishes() }
                // waitForAllは、失敗しても残りが終わるまで待ち続けるので使わない。
                for try await _ in group {}
            }
        } catch is CancellationError {
            // 画面を閉じたときの正常な終了
        } catch {
            totalsErrorMessage = error.localizedDescription
        }
    }

    private func observeBooks() async throws {
        for try await books in bookClient.observe() {
            bookCount = books.count
            updateTotals()
        }
    }

    private func observeWishes() async throws {
        for try await wishes in wishClient.observeAll() {
            completedWishCount = wishes.count(where: \.isCompleted)
            updateTotals()
        }
    }

    private func updateTotals() {
        guard let bookCount, let completedWishCount else { return }
        totals = Totals(bookCount: bookCount, completedWishCount: completedWishCount)
    }
}
