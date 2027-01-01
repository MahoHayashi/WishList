import Foundation
import Observation

/// 前日の通知の設定と予約を受け持つ。アプリに1つだけ作り、Wishが変わるたびに予約し直す。
@MainActor
@Observable
final class ReminderViewModel {
    private(set) var settings: ReminderSettings
    /// 読み終わるまでは`nil`。
    private(set) var permission: ReminderPermission?
    /// 予約できなかったときのメッセージ。次に予約できたら消える。
    private(set) var errorMessage: String?

    private struct DatedWish: Hashable {
        let wishID: UUID
        let date: LocalDate
    }

    private var wishes: [Wish]?
    private var scheduled: [Reminder]?
    private var isScheduling = false
    private var needsScheduling = false

    private let reminderClient: ReminderClient
    private let settingsClient: ReminderSettingsClient
    private let wishClient: WishClient
    private let now: () -> Date
    private let timeZone: () -> TimeZone

    init(
        reminderClient: ReminderClient,
        settingsClient: ReminderSettingsClient,
        wishClient: WishClient,
        now: @escaping () -> Date = { .now },
        timeZone: @escaping () -> TimeZone = { .current }
    ) {
        self.reminderClient = reminderClient
        self.settingsClient = settingsClient
        self.wishClient = wishClient
        self.now = now
        self.timeZone = timeZone
        settings = settingsClient.load()
    }

    convenience init(dependencies: AppDependencies) {
        self.init(
            reminderClient: dependencies.reminderClient,
            settingsClient: dependencies.reminderSettingsClient,
            wishClient: dependencies.wishClient
        )
    }

    // MARK: - 設定

    func setNotifiesDueDate(_ isOn: Bool) async { await change { $0.notifiesDueDate = isOn } }

    func setNotifiesPlannedDate(_ isOn: Bool) async { await change { $0.notifiesPlannedDate = isOn } }

    func setTime(hour: Int, minute: Int) async {
        await change {
            $0.hour = hour
            $0.minute = minute
        }
    }

    private func change(_ update: (inout ReminderSettings) -> Void) async {
        update(&settings)
        settingsClient.save(settings)
        await schedule()
    }

    /// iPhoneの確認を出す。
    func requestPermission() async {
        do {
            permission = try await reminderClient.requestPermission()
        } catch {
            errorMessage = error.localizedDescription
            return
        }
        await schedule()
    }

    // MARK: - 予約

    /// Wishの変更を受け取り、予約し直し続ける。
    func observe() async {
        permission = await reminderClient.permission()
        do {
            for try await wishes in wishClient.observeAll() {
                let previous = self.wishes
                self.wishes = wishes
                // 日付を入れた直後なら、何のための通知かが伝わる。起動してすぐには聞かない。
                if let previous, permission == .undetermined, !settings.kinds.isEmpty,
                   !datedWishes(in: wishes).isSubset(of: datedWishes(in: previous)) {
                    await requestPermission()
                } else {
                    await schedule()
                }
            }
        } catch is CancellationError {
            // 画面を閉じたときの正常な終了
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// アプリに戻ったときに呼ぶ。iPhoneの設定の変更と、過ぎた日付を反映する。
    func refresh() async {
        permission = await reminderClient.permission()
        await schedule()
    }

    private func datedWishes(in wishes: [Wish]) -> Set<DatedWish> {
        Set(CalendarEventBuilder.eventsByDate(wishes: wishes).flatMap { date, events in
            events.filter { settings.kinds.contains($0.kind) }.map { DatedWish(wishID: $0.wish.id, date: date) }
        })
    }

    private func schedule() async {
        // 予約の途中で次の変更が来たら、古い内容が後から残らないよう、終わってからやり直す。
        needsScheduling = true
        guard !isScheduling else { return }
        isScheduling = true
        defer { isScheduling = false }
        while needsScheduling {
            needsScheduling = false
            guard let wishes, permission == .allowed else { continue }
            let reminders = ReminderPlanner.reminders(
                for: wishes, settings: settings, now: now(), timeZone: timeZone()
            )
            guard reminders != scheduled else { continue }
            do {
                try await reminderClient.schedule(reminders)
                scheduled = reminders
                errorMessage = nil
            } catch {
                scheduled = nil
                errorMessage = error.localizedDescription
            }
        }
    }
}
