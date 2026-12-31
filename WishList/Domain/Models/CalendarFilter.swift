import Foundation

/// カレンダーに出すWishの絞り込み。本と種類の両方が同時に効く。
nonisolated struct CalendarFilter: Equatable, Sendable {
    /// `nil`はすべての本。
    var bookID: UUID?
    var hiddenKinds: Set<CalendarEvent.Kind> = []
}
