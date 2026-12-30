nonisolated extension YearMonth {
    /// 画面に出す形。例：`2026.04`
    var displayText: String {
        string.replacing("-", with: ".")
    }

    /// VoiceOverで読み上げる形。例：`2026年4月`
    var spokenText: String {
        "\(year)年\(month)月"
    }
}

nonisolated extension BookPeriod? {
    /// 画面に出す形。例：`2026.04 – 2027.03`、`期限なし`
    var displayText: String {
        guard let self else { return "期限なし" }
        return "\(self.start.displayText) – \(self.end.displayText)"
    }
}
