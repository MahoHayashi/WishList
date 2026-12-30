/// 本の進捗。保存せず、Wishからその都度計算する。
nonisolated struct WishProgress: Equatable, Sendable {
    let completedCount: Int
    let totalCount: Int

    init(completedCount: Int, totalCount: Int) {
        self.completedCount = completedCount
        self.totalCount = totalCount
    }

    init(wishes: [Wish]) {
        self.init(completedCount: wishes.count(where: \.isCompleted), totalCount: wishes.count)
    }

    /// 達成率（0〜1）。Wishが0件のときは0。
    var fraction: Double {
        guard totalCount > 0 else { return 0 }
        return Double(completedCount) / Double(totalCount)
    }
}
