import Foundation

/// 自分のプロフィール。端末の中だけに置く。
nonisolated struct UserProfile: Equatable, Codable, Sendable {
    /// 空のときは未設定。
    var name = ""
    /// `nil`は未設定。名前の頭文字か、人の絵を代わりに出す。
    var photo: WishPhoto?
    var frameColor = ProfileFrameColor.dustyPink

    /// 写真がないときにアバターに出す文字。名前が未設定なら`nil`。
    var initial: String? { name.first.map { String($0).uppercased() } }
}

/// アバターの枠の色。
///
/// rawValueは保存に使う。変えると、保存済みのプロフィールが読めなくなる。
nonisolated enum ProfileFrameColor: String, CaseIterable, Codable, Sendable {
    case dustyPink
    case sage
    case beige
}
