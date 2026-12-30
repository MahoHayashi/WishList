import Foundation
import Testing
@testable import WishList

struct PageBendTests {
    private let width: CGFloat = 300

    private func progress(_ translation: CGFloat, isForward: Bool) -> CGFloat {
        PageBend.progress(translation: translation, width: width, isForward: isForward)
    }

    @Test func 開いた状態では平らでめくり終わると綴じ目に収まる() {
        #expect(PageBend.segments(progress: 0).allSatisfy { $0.angle == 0 && $0.z == 0 })
        #expect(abs(PageBend.edge(progress: 0) - 1) < 0.001)
        #expect(abs(PageBend.edge(progress: 1)) < 0.001)
    }

    @Test(arguments: [0.1, 0.3, 0.5, 0.7, 0.9] as [CGFloat])
    func 途中では綴じ目から端へなめらかに傾きが減る(progress: CGFloat) {
        let angles = PageBend.segments(progress: progress).map(\.angle)
        for (inner, outer) in zip(angles, angles.dropFirst()) {
            #expect(inner > outer)
            #expect(inner - outer < 0.06)
        }
    }

    @Test func めくるほど端が綴じ目に近づく() {
        let edges = stride(from: 0, through: 1, by: 0.02).map { PageBend.edge(progress: $0) }
        for (before, after) in zip(edges, edges.dropFirst()) {
            #expect(before > after)
        }
    }

    @Test(arguments: [30, 100, 200] as [CGFloat])
    func 紙の端が指に付いてくる(distance: CGFloat) {
        let moved = (distance - PageBend.minimumDrag) / width
        #expect(abs(PageBend.edge(progress: progress(-distance, isForward: true)) - (1 - moved)) < 0.001)
        #expect(abs(PageBend.edge(progress: progress(distance, isForward: false)) - moved) < 0.001)
    }

    @Test func 逆向きや幅を超えて動かしても開いた状態とめくり終わりの間に収まる() {
        #expect(progress(100, isForward: true) == 0)
        #expect(progress(-900, isForward: true) == 1)
        #expect(progress(-100, isForward: false) == 1)
        #expect(progress(900, isForward: false) == 0)
    }

    @Test func めくる向きに半分を超える勢いがあるときだけめくる() {
        #expect(PageBend.shouldTurn(predictedTranslation: -200, width: width, isForward: true))
        #expect(!PageBend.shouldTurn(predictedTranslation: -100, width: width, isForward: true))
        #expect(!PageBend.shouldTurn(predictedTranslation: 200, width: width, isForward: true))
        #expect(PageBend.shouldTurn(predictedTranslation: 200, width: width, isForward: false))
        #expect(!PageBend.shouldTurn(predictedTranslation: -200, width: width, isForward: false))
    }
}
