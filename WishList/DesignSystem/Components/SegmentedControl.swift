import SwiftUI

/// 2〜3個から1つを選ぶ。
struct SegmentedControl<Value: Hashable>: View {
    /// VoiceOverで読み上げる、何を選ぶものかの名前
    let label: String
    let options: [(value: Value, title: String)]
    @Binding var selection: Value

    @Namespace private var namespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.value) { option in
                let isSelected = option.value == selection
                Button {
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) {
                        selection = option.value
                    }
                } label: {
                    Text(option.title)
                        .font(AppFont.itemTitle.font)
                        .foregroundStyle(AppColor.textStrong)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: AppSize.minimumTapTarget, maxHeight: .infinity)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: AppRadius.segmentThumb)
                                    .fill(AppColor.surface)
                                    .appShadow(.segmentThumb)
                                    .matchedGeometryEffect(id: "thumb", in: namespace)
                            }
                        }
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        // 文字が大きくて折り返したときも、つまみの高さをそろえる。
        .fixedSize(horizontal: false, vertical: true)
        .padding(3)
        .background(AppColor.track, in: .rect(cornerRadius: AppRadius.segmentTrack))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}

#Preview {
    @Previewable @State var hasPeriod = true
    @Previewable @State var date = 1
    VStack {
        SegmentedControl(
            label: "目標期間",
            options: [(true, "期間を決める"), (false, "期限なし")],
            selection: $hasPeriod
        )
        SegmentedControl(
            label: "日付の指定",
            options: [(0, "指定なし"), (1, "予定日"), (2, "期限")],
            selection: $date
        )
    }
    .padding()
    .background(AppColor.surface)
}
