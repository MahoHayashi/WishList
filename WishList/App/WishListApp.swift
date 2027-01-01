//
//  WishListApp.swift
//  WishList
//
//  Created by maho hayashi on 2026/12/30.
//

import SwiftUI

@main
struct WishListApp: App {
    @State private var viewModel = AppViewModel.live()

    init() {
        // 通知を押して起動したときも受け取れるよう、最初に準備する。
        LocalNotificationCenter.shared.activate()
    }

    var body: some Scene {
        WindowGroup {
            AppView(viewModel: viewModel)
        }
    }
}
