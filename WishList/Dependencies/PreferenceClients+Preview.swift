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
#endif
