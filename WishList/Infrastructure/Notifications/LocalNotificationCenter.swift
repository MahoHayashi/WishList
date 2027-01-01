import os
import UserNotifications

/// iPhoneの通知機能とのやり取り。
///
/// 通知を押して起動したときも受け取れるよう、アプリの起動時に`activate()`を呼ぶ。
nonisolated final class LocalNotificationCenter: NSObject, Sendable {
    static let shared = LocalNotificationCenter()

    private static let identifierPrefix = "reminder-"

    private struct State {
        /// 画面の準備ができる前に押された通知の日付。
        var pendingDate: LocalDate?
        var continuation: AsyncStream<LocalDate>.Continuation?
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    func activate() {
        UNUserNotificationCenter.current().delegate = self
    }

    func permission() async -> ReminderPermission {
        switch await UNUserNotificationCenter.current().notificationSettings().authorizationStatus {
        case .notDetermined: .undetermined
        case .denied: .denied
        default: .allowed
        }
    }

    func requestPermission() async throws -> ReminderPermission {
        _ = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        return await permission()
    }

    func schedule(_ reminders: [Reminder]) async throws {
        let center = UNUserNotificationCenter.current()
        let requests = reminders.map(Self.request(for:))
        let newIDs = Set(requests.map(\.identifier))
        let oldIDs = await center.pendingNotificationRequests().map(\.identifier)
        center.removePendingNotificationRequests(
            withIdentifiers: oldIDs.filter { $0.hasPrefix(Self.identifierPrefix) && !newIDs.contains($0) }
        )
        // 同じ日の予約は、新しい内容に置き換わる。
        for request in requests { try await center.add(request) }
    }

    func openedDates() -> AsyncStream<LocalDate> {
        let (stream, continuation) = AsyncStream.makeStream(of: LocalDate.self, bufferingPolicy: .bufferingNewest(1))
        state.withLock {
            $0.continuation = continuation
            if let date = $0.pendingDate { continuation.yield(date) }
            $0.pendingDate = nil
        }
        return stream
    }

    static func request(for reminder: Reminder) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = reminder.title
        content.body = reminder.body
        content.sound = .default
        let day = reminder.date.previousDay
        // 端末の設定が和暦でも西暦の年として扱われるよう、暦を指定する。
        let components = DateComponents(
            calendar: Calendar(identifier: .gregorian),
            year: day.year, month: day.month, day: day.day, hour: reminder.hour, minute: reminder.minute
        )
        return UNNotificationRequest(
            identifier: identifierPrefix + reminder.date.string,
            content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        )
    }

    static func date(fromIdentifier identifier: String) -> LocalDate? {
        guard identifier.hasPrefix(identifierPrefix) else { return nil }
        return LocalDate(string: String(identifier.dropFirst(identifierPrefix.count)))
    }

    private func open(_ date: LocalDate) {
        state.withLock {
            // 受け取る画面がまだないか、閉じた後なら、次に受け取るときまで取っておく。
            if let continuation = $0.continuation, case .enqueued = continuation.yield(date) { return }
            $0.pendingDate = date
        }
    }
}

nonisolated extension LocalNotificationCenter: UNUserNotificationCenterDelegate {
    /// アプリを開いている間も、通知を出す。
    func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        if response.actionIdentifier == UNNotificationDefaultActionIdentifier,
           let date = Self.date(fromIdentifier: response.notification.request.identifier) {
            open(date)
        }
        completionHandler()
    }
}

nonisolated extension ReminderClient {
    static func local(_ center: LocalNotificationCenter = .shared) -> ReminderClient {
        ReminderClient(
            permission: { await center.permission() },
            requestPermission: { try await center.requestPermission() },
            schedule: { try await center.schedule($0) },
            openedDates: { center.openedDates() }
        )
    }
}
