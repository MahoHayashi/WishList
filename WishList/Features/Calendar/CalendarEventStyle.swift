import SwiftUI

extension CalendarEvent.Kind {
    var name: String {
        switch self {
        case .planned: "予定日"
        case .due: "期限"
        case .completed: "達成"
        }
    }

    /// 「表示する項目」のメニューでの名前。
    var filterName: String {
        self == .planned ? "予定" : name
    }

    var systemImage: String {
        switch self {
        case .planned: "pin"
        case .due: "alarm"
        case .completed: "camera"
        }
    }

    var colors: TagColors {
        switch self {
        case .planned: .calendarPlanned
        case .due: .calendarDue
        case .completed: .calendarCompleted
        }
    }
}

extension WishBook {
    /// 表紙で折り返すために入れた改行を除いたタイトル。1行で出すときに使う。
    var singleLineTitle: String { title.replacing("\n", with: "") }
}
