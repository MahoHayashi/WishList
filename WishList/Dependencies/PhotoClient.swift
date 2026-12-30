import CoreGraphics
import Foundation

/// 写真のファイルの読み書きの窓口。
nonisolated struct PhotoClient: Sendable {
    /// 画像を縮小してファイルに保存する。思い出に保存しなかった写真は、次の起動時に片付ける。
    /// 画像として読めないときは`ValidationError.unreadablePhoto`を投げる。
    var add: @Sendable (Data) async throws -> WishPhoto
    /// 長いほうの辺が`maxPixelSize`以下の画像を読む。
    var load: @Sendable (_ photo: WishPhoto, _ maxPixelSize: Int) async throws -> CGImage
}
