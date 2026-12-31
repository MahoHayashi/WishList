import Foundation

/// 並び替えの設定の読み書きの窓口。
nonisolated struct SortPreferenceClient: Sendable {
    /// 保存したものがなければ、初期値を返す。
    var load: @Sendable () -> SortPreference
    var save: @Sendable (SortPreference) -> Void
}

/// 本棚とBingoの一覧が同じ設定を使うため、書く直前に読み直す。同時に書かないよう、メインで行う。
@MainActor
extension SortPreferenceClient {
    @discardableResult
    func update(_ change: (inout SortPreference) -> Void) -> SortPreference {
        var preference = load()
        change(&preference)
        save(preference)
        return preference
    }
}
