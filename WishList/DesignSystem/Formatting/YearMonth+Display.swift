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

nonisolated extension BookPeriod {
    /// 画面に出す形。例：`2026.04 – 2027.03`
    var displayText: String {
        "\(start.displayText) – \(end.displayText)"
    }
}
