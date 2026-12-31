import Foundation

/// 画面に伝えるエラー。
nonisolated enum DomainError: Error, Equatable, Sendable {
    case validation(ValidationError)
    /// 対象が見つからない。すでに削除されたときなど。
    case notFound
    /// 端末への保存や読み込みに失敗した。
    case storage
}

nonisolated enum ValidationError: Error, Equatable, Sendable {
    case emptyBookTitle
    case emptyWishTitle
    case emptyCategoryName
    case periodEndsBeforeStart
    case tooManyPhotos
    case unreadablePhoto
    case otherCategoryIsRequired
    case invalidBingoLayout
    case wishAlreadyInBingo
}

nonisolated extension DomainError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .validation(let error): error.message
        case .notFound: "データが見つかりませんでした。"
        case .storage: "データの保存または読み込みに失敗しました。もう一度お試しください。"
        }
    }
}

nonisolated extension ValidationError {
    var message: String {
        switch self {
        case .emptyBookTitle: "本のタイトルを入力してください。"
        case .emptyWishTitle: "叶えたいことを入力してください。"
        case .emptyCategoryName: "カテゴリの名前を入力してください。"
        case .periodEndsBeforeStart: "終了は開始と同じか、後の年月にしてください。"
        case .tooManyPhotos: "写真は\(WishMemory.maximumPhotoCount)枚まで追加できます。"
        case .unreadablePhoto: "この写真は読み込めませんでした。別の写真をお試しください。"
        case .otherCategoryIsRequired: "ほかのカテゴリを削除したときの移動先になるため、このカテゴリは削除できません。"
        case .invalidBingoLayout: "このマスには置けません。"
        case .wishAlreadyInBingo: "同じWishは、1つのBingoに1回だけ置けます。"
        }
    }
}

nonisolated extension String {
    /// 前後の空白と改行を除く。何も残らないときは、渡された入力エラーを投げる。
    func trimmedOrThrow(_ error: ValidationError) throws(DomainError) -> String {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw .validation(error) }
        return trimmed
    }
}
