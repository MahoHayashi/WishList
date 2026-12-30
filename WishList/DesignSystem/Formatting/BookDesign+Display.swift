nonisolated extension BookThemeColor {
    var displayName: String {
        switch self {
        case .dustyPink: "ダスティピンク"
        case .sage: "セージ"
        case .blue: "ブルー"
        case .camel: "キャメル"
        case .lavender: "ラベンダー"
        case .beige: "ベージュ"
        }
    }
}

nonisolated extension BookDecoration {
    var displayName: String {
        switch self {
        case .plain: "なし"
        case .flower: "花"
        case .bouquet: "花束"
        case .photo: "写真"
        case .photoAndFlower: "写真と花"
        case .garland: "ガーランド"
        }
    }
}
