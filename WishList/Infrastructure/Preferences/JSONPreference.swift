import Foundation
import OSLog

/// 小さな設定を、JSONにして端末のUserDefaultsに保存する。
nonisolated struct JSONPreference<Value: Codable & Sendable>: Sendable {
    let key: String
    /// 保存先の名前。`nil`はアプリの標準の場所。
    let suiteName: String?

    private var defaults: UserDefaults { suiteName.flatMap { UserDefaults(suiteName: $0) } ?? .standard }

    /// 保存していないときや、読めないときは`nil`を返す。
    func load() -> Value? {
        guard let data = defaults.data(forKey: key) else { return nil }
        do {
            return try JSONDecoder().decode(Value.self, from: data)
        } catch {
            Self.log("\(key)を読めない: \(error)")
            return nil
        }
    }

    func save(_ value: Value) {
        do {
            defaults.set(try JSONEncoder().encode(value), forKey: key)
        } catch {
            Self.log("\(key)を保存できない: \(error)")
        }
    }

    private static func log(_ message: String) {
        Logger(subsystem: "app.hayashi.mapoko.WishList", category: "JSONPreference").error("\(message)")
    }
}

nonisolated extension SortPreferenceClient {
    static func local(suiteName: String? = nil) -> SortPreferenceClient {
        let stored = JSONPreference<SortPreference>(key: "sortPreference", suiteName: suiteName)
        return SortPreferenceClient(load: { stored.load() ?? SortPreference() }, save: { stored.save($0) })
    }
}

nonisolated extension ProfileClient {
    static func local(suiteName: String? = nil) -> ProfileClient {
        let stored = JSONPreference<UserProfile>(key: "profile", suiteName: suiteName)
        return ProfileClient(load: { stored.load() ?? UserProfile() }, save: { stored.save($0) })
    }
}

nonisolated extension ReminderSettingsClient {
    static func local(suiteName: String? = nil) -> ReminderSettingsClient {
        let stored = JSONPreference<ReminderSettings>(key: "reminderSettings", suiteName: suiteName)
        return ReminderSettingsClient(load: { stored.load() ?? ReminderSettings() }, save: { stored.save($0) })
    }
}
