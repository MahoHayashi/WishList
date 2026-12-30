nonisolated extension LocalDate {
    /// 画面に出す形。例：`2026.12.06`
    var displayText: String {
        string.replacing("-", with: ".")
    }

    /// 日付を選ぶ欄に出す形。例：`2027/02/14`
    var fieldText: String {
        string.replacing("-", with: "/")
    }

    /// VoiceOverで読み上げる形。例：`2026年12月6日`
    var spokenText: String {
        "\(year)年\(month)月\(day)日"
    }
}
