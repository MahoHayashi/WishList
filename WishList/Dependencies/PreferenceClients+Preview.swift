#if DEBUG
import os

// プレビューとテスト用。アプリを閉じると消える。

nonisolated extension SortPreferenceClient {
    static func inMemory(_ preference: SortPreference = SortPreference()) -> SortPreferenceClient {
        let stored = OSAllocatedUnfairLock(initialState: preference)
        return SortPreferenceClient(
            load: { stored.withLock { $0 } },
            save: { preference in stored.withLock { $0 = preference } }
        )
    }
}

nonisolated extension ProfileClient {
    static func inMemory(_ profile: UserProfile = UserProfile()) -> ProfileClient {
        let stored = OSAllocatedUnfairLock(initialState: profile)
        return ProfileClient(
            load: { stored.withLock { $0 } },
            save: { profile in stored.withLock { $0 = profile } }
        )
    }
}

nonisolated extension ReminderSettingsClient {
    static func inMemory(_ settings: ReminderSettings = ReminderSettings()) -> ReminderSettingsClient {
        let stored = OSAllocatedUnfairLock(initialState: settings)
        return ReminderSettingsClient(
            load: { stored.withLock { $0 } },
            save: { settings in stored.withLock { $0 = settings } }
        )
    }
}

nonisolated extension ReminderClient {
    /// 予約はせず、許可の状態だけを返す。確認の画面も出さない。
    static func preview(_ permission: ReminderPermission = .allowed) -> ReminderClient {
        ReminderClient(
            permission: { permission },
            requestPermission: { .allowed },
            schedule: { _ in },
            openedDates: { AsyncStream { _ in } }
        )
    }
}
#endif
