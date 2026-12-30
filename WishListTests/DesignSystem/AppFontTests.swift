import Foundation
import Testing
import UIKit
@testable import WishList

@MainActor
struct AppFontTests {
    /// 登録や名前を間違えると、エラーなしで標準の書体に置き換わるため確かめる。
    @Test(arguments: AppFont.Face.allCases)
    func 同梱したフォントを使える(face: AppFont.Face) {
        #expect(UIFont(name: face.rawValue, size: 16)?.fontName == face.rawValue)
    }

    @Test(arguments: ["KleeOne-OFL", "ZenMaruGothic-OFL"])
    func フォントのライセンス文がアプリに入っている(name: String) {
        #expect(Bundle.main.url(forResource: name, withExtension: "txt") != nil)
    }

    @Test func ライト表示に固定されている() {
        #expect(Bundle.main.object(forInfoDictionaryKey: "UIUserInterfaceStyle") as? String == "Light")
    }
}
