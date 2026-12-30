import CoreGraphics
import Testing
@testable import WishList

@MainActor
struct ShelfLayoutTests {
    @Test("2冊は画面に収まり、3冊目の端が見える", arguments: [320.0, 375, 390, 402, 440])
    func twoBooksFitAndThirdPeeks(screenWidth: Double) {
        let book = AppSize.shelfBookWidth(in: screenWidth)
        let twoBooksEnd = AppSpacing.screenHorizontal + book * 2 + AppSpacing.shelfBook
        let thirdBookStart = twoBooksEnd + AppSpacing.shelfBook

        #expect(twoBooksEnd + AppSpacing.screenHorizontal <= screenWidth)
        #expect(thirdBookStart < screenWidth)
    }

    @Test func 幅が広くても本は大きくなりすぎない() {
        #expect(AppSize.shelfBookWidth(in: 874) == 190)
    }
}
