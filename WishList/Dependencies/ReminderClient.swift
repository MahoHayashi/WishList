import Foundation

/// 前日の通知の窓口。
nonisolated struct ReminderClient: Sendable {
    var permission: @Sendable () async -> ReminderPermission
    /// iPhoneの確認を出す。一度答えた後は、確認を出さずに今の状態を返す。
    var requestPermission: @Sendable () async throws -> ReminderPermission
    /// 予約を、渡した内容に入れ替える。
    var schedule: @Sendable ([Reminder]) async throws -> Void
    /// 押された通知の日付を流す。起動のきっかけになった通知も流す。
    var openedDates: @Sendable () -> AsyncStream<LocalDate>
}

/// 通知の設定の読み書きの窓口。
nonisolated struct ReminderSettingsClient: Sendable {
    /// 保存したものがなければ、初期値を返す。
    var load: @Sendable () -> ReminderSettings
    var save: @Sendable (ReminderSettings) -> Void
}
