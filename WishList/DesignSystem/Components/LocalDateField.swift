import SwiftUI

/// 日付の欄。押すと、カレンダーを下から出す。
struct LocalDateField: View {
    /// VoiceOverで読み上げる、何の日付かの名前
    let label: String
    @Binding var value: LocalDate
    /// 選べる最後の日。`nil`は制限なし。
    var latest: LocalDate?

    @State private var isPicking = false

    var body: some View {
        Button {
            isPicking = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "calendar")
                    .foregroundStyle(AppColor.textSub)
                Text(value.fieldText)
                    .foregroundStyle(AppColor.textStrong)
            }
            .font(AppFont.fieldValue.font)
            .padding(.horizontal, AppSpacing.inputHorizontal)
            .frame(maxWidth: .infinity, minHeight: AppSize.inputHeight, alignment: .leading)
            .background(AppColor.background, in: .rect(cornerRadius: AppRadius.input))
            .overlay {
                RoundedRectangle(cornerRadius: AppRadius.input).strokeBorder(AppColor.lineStrong)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(value.spokenText)
        .accessibilityAddTraits(.isButton)
        .sheet(isPresented: $isPicking) {
            LocalDatePickerSheet(title: label, value: $value, latest: latest)
        }
    }
}

private struct LocalDatePickerSheet: View {
    let title: String
    @Binding var value: LocalDate
    let latest: LocalDate?

    @Environment(\.dismiss) private var dismiss
    private let timeZone = TimeZone.current

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(title)
                    .font(AppFont.formSheetTitle.font)
                    .foregroundStyle(AppColor.textStrong)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button("決定") { dismiss() }
                    .buttonStyle(.primaryNavigation)
            }
            DatePicker(title, selection: date, in: ...latestDate, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .labelsHidden()
                .tint(AppColor.accentText)
                // 端末の設定が和暦でも、欄と同じ西暦で出す。
                .environment(\.calendar, Calendar(identifier: .gregorian))
                .environment(\.locale, Locale(identifier: "ja_JP"))
                .environment(\.timeZone, timeZone)
        }
        .padding(AppSpacing.screenHorizontal)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(AppColor.surface)
        .presentationDetents([.height(480), .large])
    }

    private var latestDate: Date {
        latest?.noon(in: timeZone) ?? .distantFuture
    }

    private var date: Binding<Date> {
        Binding(
            get: { value.noon(in: timeZone) ?? .now },
            set: { value = LocalDate($0, in: timeZone) }
        )
    }
}

#if DEBUG
#Preview {
    @Previewable @State var value = LocalDate(.now, in: .current)
    LocalDateField(label: "予定日", value: $value)
        .padding()
        .background(AppColor.surface)
}
#endif
