import CoreGraphics
import Testing
@testable import WishList

@MainActor
struct ShelfLayoutTests {
    @Test("iPhoneを縦に持つと、本がちょうど2列に並ぶ", arguments: [320.0, 375, 390, 402, 440])
    func shelfHasTwoColumns(screenWidth: Double) {
        let shelf = screenWidth - AppSpacing.screenHorizontal * 2
        let columns = (shelf + AppSpacing.shelfBook) / (AppSize.shelfBookMinWidth + AppSpacing.shelfBook)
        #expect(Int(columns) == 2)
        // 右側に余りが出ないこと。
        #expect((shelf - AppSpacing.shelfBook) / 2 <= AppSize.shelfBookMaxWidth)
    }
}
