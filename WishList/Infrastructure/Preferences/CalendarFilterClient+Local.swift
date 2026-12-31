import Foundation

nonisolated extension CalendarFilterClient {
    private static let bookIDKey = "calendar.filter.bookID"
    private static let hiddenKindsKey = "calendar.filter.hiddenKinds"

    /// 端末のUserDefaultsに保存する。
    /// - Parameter suiteName: 保存先の名前。`nil`はアプリの標準の場所。
    static func local(suiteName: String? = nil) -> CalendarFilterClient {
        let defaults: @Sendable () -> UserDefaults = {
            suiteName.flatMap { UserDefaults(suiteName: $0) } ?? .standard
        }
        return CalendarFilterClient(
            load: {
                let kinds = defaults().stringArray(forKey: hiddenKindsKey) ?? []
                return CalendarFilter(
                    bookID: defaults().string(forKey: bookIDKey).flatMap(UUID.init(uuidString:)),
                    hiddenKinds: Set(kinds.compactMap(CalendarEvent.Kind.init(rawValue:)))
                )
            },
            save: { filter in
                defaults().set(filter.bookID?.uuidString, forKey: bookIDKey)
                defaults().set(filter.hiddenKinds.map(\.rawValue).sorted(), forKey: hiddenKindsKey)
            }
        )
    }
}
