import SwiftUI

/// 本のアーカイブやゴミ箱の操作に失敗したときに伝える内容。
struct BookActionError: Equatable {
    let title: String
    let message: String

    static func trash(_ error: any Error) -> BookActionError {
        BookActionError(title: "ゴミ箱に入れられませんでした", message: error.localizedDescription)
    }

    static func archive(_ error: any Error, isArchived: Bool) -> BookActionError {
        BookActionError(
            title: isArchived ? "アーカイブできませんでした" : "本棚に戻せませんでした",
            message: error.localizedDescription
        )
    }
}

extension View {
    /// 失敗したことを知らせる。閉じると`nil`に戻す。
    func bookActionAlert(_ error: Binding<BookActionError?>) -> some View {
        alert(
            error.wrappedValue?.title ?? "",
            isPresented: Binding(get: { error.wrappedValue != nil }, set: { if !$0 { error.wrappedValue = nil } })
        ) {
            Button("OK") {}
        } message: {
            Text(error.wrappedValue?.message ?? "")
        }
    }
}
