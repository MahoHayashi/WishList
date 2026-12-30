import SwiftUI

/// 年月の欄。押すと、年と月のホイールを下から出す。
struct YearMonthField: View {
    let title: String
    @Binding var value: YearMonth

    @State private var isPicking = false

    var body: some View {
        Button {
            isPicking = true
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(AppFont.tag.font)
                    .foregroundStyle(AppColor.textSub)
                Text(value.displayText)
                    .font(AppFont.fieldValue.font)
                    .foregroundStyle(AppColor.textStrong)
            }
            .padding(.horizontal, AppSpacing.inputHorizontal)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, minHeight: AppSize.periodFieldHeight, alignment: .leading)
            .background(AppColor.background, in: .rect(cornerRadius: AppRadius.input))
            .overlay {
                RoundedRectangle(cornerRadius: AppRadius.input).strokeBorder(AppColor.lineStrong)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(value.spokenText)
        .accessibilityAddTraits(.isButton)
        .sheet(isPresented: $isPicking) {
            YearMonthPickerSheet(title: title, value: $value)
        }
    }
}

private struct YearMonthPickerSheet: View {
    let title: String
    @Binding var value: YearMonth
    /// 選べる年。開いたときの年を中心にし、選んでいる間は変えない。
    @State private var years: ClosedRange<Int>
    @Environment(\.dismiss) private var dismiss

    init(title: String, value: Binding<YearMonth>) {
        self.title = title
        _value = value
        let year = value.wrappedValue.year
        _years = State(initialValue: max(1, year - 50)...min(9999, year + 50))
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(title)
                    .font(AppFont.sheetTitle.font)
                    .foregroundStyle(AppColor.textStrong)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button("決定") { dismiss() }
                    .buttonStyle(.primaryNavigation)
            }
            HStack(spacing: 0) {
                Picker("年", selection: year) {
                    ForEach(years, id: \.self) { Text(verbatim: "\($0)年").tag($0) }
                }
                Picker("月", selection: month) {
                    ForEach(1...12, id: \.self) { Text(verbatim: "\($0)月").tag($0) }
                }
            }
            .pickerStyle(.wheel)
        }
        .padding(AppSpacing.screenHorizontal)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(AppColor.surface)
        .presentationDetents([.height(300)])
    }

    private var year: Binding<Int> {
        Binding(get: { value.year }, set: { set(year: $0, month: value.month) })
    }

    private var month: Binding<Int> {
        Binding(get: { value.month }, set: { set(year: value.year, month: $0) })
    }

    private func set(year: Int, month: Int) {
        if let newValue = YearMonth(year: year, month: month) { value = newValue }
    }
}

#if DEBUG
#Preview {
    @Previewable @State var value = YearMonth(.now, in: .current)
    YearMonthField(title: "開始", value: $value)
        .padding()
        .background(AppColor.surface)
}
#endif
