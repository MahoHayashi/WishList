import Foundation
import Testing
@testable import WishList

@MainActor
struct ReminderViewModelTests {
    /// 許可の状態と、予約された内容を覚える。
    private actor Center {
        private(set) var permission: ReminderPermission
        private(set) var requestCount = 0
        private(set) var scheduled: [[Reminder]] = []
        private var failures: Int
        private let answer: ReminderPermission

        init(_ permission: ReminderPermission, answer: ReminderPermission = .allowed, failures: Int = 0) {
            self.permission = permission
            self.answer = answer
            self.failures = failures
        }

        func set(_ permission: ReminderPermission) { self.permission = permission }

        func request() -> ReminderPermission {
            requestCount += 1
            permission = answer
            return permission
        }

        func schedule(_ reminders: [Reminder]) throws {
            if failures > 0 {
                failures -= 1
                throw DomainError.storage
            }
            scheduled.append(reminders)
        }
    }

    private func wish(_ title: String, due: String? = nil) throws -> Wish {
        try Wish(
            id: UUID(), bookID: UUID(), title: title, dueDate: due.flatMap(LocalDate.init(string:)),
            sortIndex: 0, createdAt: .now, updatedAt: .now
        )
    }

    /// 渡した一覧を順に流して終わる。
    private func makeViewModel(
        _ center: Center, wishes: [[Wish]], settings: ReminderSettingsClient = .inMemory()
    ) -> ReminderViewModel {
        var wishClient = AppDependencies.preview().wishClient
        wishClient.observeAll = {
            AsyncThrowingStream { continuation in
                for list in wishes { continuation.yield(list) }
                continuation.finish()
            }
        }
        return ReminderViewModel(
            reminderClient: ReminderClient(
                permission: { await center.permission },
                requestPermission: { await center.request() },
                schedule: { try await center.schedule($0) },
                openedDates: { AsyncStream { $0.finish() } }
            ),
            settingsClient: settings,
            wishClient: wishClient,
            now: { Date(timeIntervalSince1970: 1_798_765_200) }, // 2027-01-01 01:00 UTC
            timeZone: { .gmt }
        )
    }

    @Test func Wishが変わると予約し直す() async throws {
        let center = Center(.allowed)
        let sea = try wish("海", due: "2027-02-01")
        let viewModel = makeViewModel(center, wishes: [[sea], [sea], []])
        await viewModel.observe()
        // 内容が同じときは、予約し直さない。
        #expect(await center.scheduled.map { $0.map(\.body) } == [["「海」"], []])
        #expect(await center.requestCount == 0)
    }

    @Test func 日付のあるWishが増えたときに許可を聞く() async throws {
        let center = Center(.undetermined)
        let old = try wish("前からあるWish", due: "2027-02-01")
        let plain = try wish("日付なし")
        let onlyOld = makeViewModel(center, wishes: [[old], [old, plain]])
        await onlyOld.observe()
        #expect(await center.requestCount == 0)
        #expect(await center.scheduled.isEmpty)

        let added = makeViewModel(center, wishes: [[old], [old, try wish("海", due: "2027-02-02")]])
        await added.observe()
        #expect(await center.requestCount == 1)
        #expect(added.permission == .allowed)
        #expect(await center.scheduled.last?.map(\.body) == ["「前からあるWish」", "「海」"])
    }

    @Test func 断られたら予約せず設定で許可して戻ると予約する() async throws {
        let center = Center(.undetermined, answer: .denied)
        let sea = try wish("海", due: "2027-02-01")
        let viewModel = makeViewModel(center, wishes: [[], [sea], [sea, try wish("宿", due: "2027-02-02")]])
        await viewModel.observe()
        #expect(viewModel.permission == .denied)
        #expect(await center.requestCount == 1)
        #expect(await center.scheduled.isEmpty)

        await center.set(.allowed)
        await viewModel.refresh()
        #expect(viewModel.permission == .allowed)
        #expect(await center.scheduled.last?.count == 2)
    }

    @Test func 設定を変えると保存して予約し直す() async throws {
        let center = Center(.allowed)
        let suiteName = "ReminderViewModelTests.\(UUID().uuidString)"
        defer { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }
        let viewModel = makeViewModel(
            center, wishes: [[try wish("海", due: "2027-02-01")]], settings: .local(suiteName: suiteName)
        )
        #expect(viewModel.settings == ReminderSettings())
        await viewModel.observe()
        await viewModel.setTime(hour: 9, minute: 15)
        #expect(await center.scheduled.last?.map(\.hour) == [9])
        #expect(await center.scheduled.last?.map(\.minute) == [15])
        await viewModel.setNotifiesDueDate(false)
        #expect(await center.scheduled.last == [])
        await viewModel.setNotifiesPlannedDate(false)
        #expect(
            ReminderSettingsClient.local(suiteName: suiteName).load()
                == ReminderSettings(notifiesDueDate: false, notifiesPlannedDate: false, hour: 9, minute: 15)
        )
    }

    @Test func 予約に失敗するとメッセージを出し次に成功すると消える() async throws {
        let center = Center(.allowed, failures: 1)
        let viewModel = makeViewModel(center, wishes: [[try wish("海", due: "2027-02-01")]])
        await viewModel.observe()
        #expect(viewModel.errorMessage == DomainError.storage.localizedDescription)
        await viewModel.refresh()
        #expect(viewModel.errorMessage == nil)
        #expect(await center.scheduled.count == 1)
    }
}
