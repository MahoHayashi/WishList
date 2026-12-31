import SwiftUI

/// 月のカレンダーの1日。
struct CalendarDayCell: View {
    let date: LocalDate
    let events: [CalendarEvent]
    /// 達成したWishの写真。あれば、マス全体に出す。
    let photo: WishPhoto?
    let isSelected: Bool
    let isToday: Bool
    let photoClient: PhotoClient
    let select: () -> Void

    private var kinds: [CalendarEvent.Kind] {
        CalendarEvent.Kind.allCases.filter { kind in
            // 写真があれば、達成したことは写真で分かる。
            !(kind == .completed && photo != nil) && events.contains { $0.kind == kind }
        }
    }

    var body: some View {
        Button(action: select) {
            ZStack {
                events.isEmpty ? AppColor.calendarDay : AppColor.calendarEventDay
                if let photo { PhotoView(photo: photo, maxPixelSize: 240, photoClient: photoClient) }
            }
            .overlay(alignment: .topLeading) { dayNumber }
            .overlay(alignment: .bottomTrailing) { markers }
            .frame(height: AppSize.calendarCellHeight)
            .clipShape(.rect(cornerRadius: AppRadius.calendarCell))
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: AppRadius.calendarCell).strokeBorder(AppColor.text, lineWidth: 2)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        // 7日を横に並べるため、マスの中の文字はこれ以上大きくしない。日付は下のカードでも読める。
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenText)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private var dayNumber: some View {
        Text("\(date.day)")
            .font(AppFont.caption.font)
            .fontWeight(.bold)
            .foregroundStyle(AppColor.textStrong)
            .frame(minWidth: 20, minHeight: 20)
            .background {
                // 写真の上でも読めるようにする。
                if photo != nil { Circle().fill(AppColor.surface) }
            }
            .padding(3)
    }

    private var markers: some View {
        HStack(spacing: 2) {
            ForEach(kinds, id: \.self) { kind in
                Image(systemName: kind.systemImage)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(kind.colors.text)
                    .frame(width: 13, height: 14)
            }
        }
        .padding(.horizontal, 2)
        .background {
            if photo != nil, !kinds.isEmpty { Capsule().fill(AppColor.surface) }
        }
        .padding(3)
    }

    private var spokenText: String {
        let counts = CalendarEvent.Kind.allCases.compactMap { kind in
            let count = events.count { $0.kind == kind }
            return count == 0 ? nil : "\(kind.name)\(count)件"
        }
        return (["\(date.month)月\(date.day)日", isToday ? "今日" : nil].compactMap(\.self) + counts).joined(separator: "、")
    }
}
