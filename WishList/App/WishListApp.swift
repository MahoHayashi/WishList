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

    var body: some Scene {
        WindowGroup {
            AppView(viewModel: viewModel)
        }
    }
}
