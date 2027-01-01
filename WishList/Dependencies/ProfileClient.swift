import Foundation

/// プロフィールの読み書きの窓口。
nonisolated struct ProfileClient: Sendable {
    /// 保存したものがなければ、未設定のプロフィールを返す。
    var load: @Sendable () -> UserProfile
    /// 使わなくなった写真のファイルは、次の起動時に片付ける。
    var save: @Sendable (UserProfile) -> Void
}
