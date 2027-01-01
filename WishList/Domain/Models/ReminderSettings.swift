import Foundation

/// 前日の通知の設定。
nonisolated struct ReminderSettings: Equatable, Codable, Sendable {
    var notifiesDueDate = true
    var notifiesPlannedDate = true
    /// 前の日に知らせる時刻。
    var hour = 20
    var minute = 0

    /// 知らせる日付の種類。
    var kinds: Set<CalendarEvent.Kind> {
        var kinds: Set<CalendarEvent.Kind> = []
        if notifiesDueDate { kinds.insert(.due) }
        if notifiesPlannedDate { kinds.insert(.planned) }
        return kinds
    }
}

/// 通知を出してよいか。iPhoneの設定で決まる。
nonisolated enum ReminderPermission: Sendable {
    /// まだ聞いていない。
    case undetermined
    case allowed
    case denied
}
