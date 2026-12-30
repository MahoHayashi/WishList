import SwiftUI

/// Wishに付ける日付の種類。予定日と期限は、どちらか1つだけ選ぶ。
enum WishDateKind: Hashable {
    case none
    case planned
    case due
}

/// Wishの日付を指定する欄。「指定なし」のときは日付の欄を隠す。
struct WishDatePicker: View {
    @Binding var kind: WishDateKind
    @Binding var date: LocalDate

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.formInner) {
            FormItemTitle("日付の指定")
            SegmentedControl(
                label: "日付の指定",
                options: [(.none, "指定なし"), (.planned, "予定日"), (.due, "期限")],
                selection: $kind
            )
            if kind != .none {
                LocalDateField(label: kind == .planned ? "予定日" : "期限", value: $date)
            }
        }
    }
}

#if DEBUG
#Preview {
    @Previewable @State var kind = WishDateKind.planned
    @Previewable @State var date = LocalDate(.now, in: .current)
    WishDatePicker(kind: $kind, date: $date)
        .padding()
        .background(AppColor.surface)
}
#endif
