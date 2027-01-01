import Foundation
import OSLog

/// 画面に渡すClientの一式。アプリの起動時に1回だけ組み立てる。
nonisolated struct AppDependencies: Sendable {
    let bookClient: BookClient
    let wishClient: WishClient
    let categoryClient: CategoryClient
    let memoryClient: MemoryClient
    let bingoClient: BingoClient
    let photoClient: PhotoClient
    let calendarFilterClient: CalendarFilterClient
    let sortPreferenceClient: SortPreferenceClient
    let profileClient: ProfileClient
    let reminderClient: ReminderClient
    let reminderSettingsClient: ReminderSettingsClient

    /// 本番用。データベースを開くのに時間がかかることがあるため、メインの外で行う。
    @concurrent
    static func live() async throws -> AppDependencies {
        do {
            let container = try LocalStore.makeContainer(at: storeLocation)
            let repository = await LocalRepository.make(container: container)
            let photoStore = try makePhotoStore()
            // 追加の途中で閉じられた写真などを片付ける。画面を出す前なので、使っている写真は消えない。
            let profileClient = profileClient
            let usedPhotos = try await repository.allPhotos() + [profileClient.load().photo].compactMap(\.self)
            await photoStore.removeFiles(except: usedPhotos)
            return AppDependencies(
                repository: repository,
                photoStore: photoStore,
                calendarFilterClient: calendarFilterClient,
                sortPreferenceClient: sortPreferenceClient,
                profileClient: profileClient,
                reminderClient: reminderClient,
                reminderSettingsClient: reminderSettingsClient
            )
        } catch {
            Logger(subsystem: "app.hayashi.mapoko.WishList", category: "AppDependencies")
                .error("データベースを開けない: \(error)")
            throw DomainError.storage
        }
    }

    private static func makePhotoStore() throws -> PhotoStore {
        #if DEBUG
        // メモリに保存するときに標準のフォルダを使うと、端末に残っている写真を「使われていない」として消してしまう。
        if case .inMemory = storeLocation {
            return PhotoStore(folder: FileManager.default.temporaryDirectory.appending(path: "Photos"))
        }
        #endif
        return try .standard()
    }

    private static var calendarFilterClient: CalendarFilterClient {
        #if DEBUG
        // 前のテストの絞り込みが残らないようにする。
        if case .inMemory = storeLocation { return .preview }
        #endif
        return .local()
    }

    private static var sortPreferenceClient: SortPreferenceClient {
        #if DEBUG
        if case .inMemory = storeLocation { return .inMemory() }
        #endif
        return .local()
    }

    private static var profileClient: ProfileClient {
        #if DEBUG
        if case .inMemory = storeLocation { return .inMemory() }
        #endif
        return .local()
    }

    private static var reminderClient: ReminderClient {
        #if DEBUG
        // UIテストの途中で、iPhoneの確認が出ないようにする。
        if case .inMemory = storeLocation { return .preview() }
        #endif
        return .local()
    }

    private static var reminderSettingsClient: ReminderSettingsClient {
        #if DEBUG
        if case .inMemory = storeLocation { return .inMemory() }
        #endif
        return .local()
    }

    private static var storeLocation: LocalStore.Location {
        #if DEBUG
        // UIテストが、端末に残っている本に左右されないようにする。
        if ProcessInfo.processInfo.arguments.contains("-inMemoryStore") { return .inMemory }
        #endif
        return .standard
    }
}

nonisolated extension AppDependencies {
    init(
        repository: LocalRepository,
        photoStore: PhotoStore,
        calendarFilterClient: CalendarFilterClient,
        sortPreferenceClient: SortPreferenceClient,
        profileClient: ProfileClient,
        reminderClient: ReminderClient,
        reminderSettingsClient: ReminderSettingsClient
    ) {
        self.init(
            bookClient: .local(repository, photoStore: photoStore),
            wishClient: .local(repository, photoStore: photoStore),
            categoryClient: .local(repository),
            memoryClient: .local(repository, photoStore: photoStore),
            bingoClient: .local(repository),
            photoClient: .local(photoStore),
            calendarFilterClient: calendarFilterClient,
            sortPreferenceClient: sortPreferenceClient,
            profileClient: profileClient,
            reminderClient: reminderClient,
            reminderSettingsClient: reminderSettingsClient
        )
    }
}
