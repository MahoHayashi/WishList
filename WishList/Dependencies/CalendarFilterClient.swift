import Foundation

/// カレンダーの絞り込みの読み書きの窓口。
nonisolated struct CalendarFilterClient: Sendable {
    /// 保存したものがなければ、絞り込みなしを返す。
    var load: @Sendable () -> CalendarFilter
    var save: @Sendable (CalendarFilter) -> Void
}

#if DEBUG
nonisolated extension CalendarFilterClient {
    /// 絞り込みなしで始める。保存はしない。
    static var preview: CalendarFilterClient {
        CalendarFilterClient(load: { CalendarFilter() }, save: { _ in })
    }
}
#endif
