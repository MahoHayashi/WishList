import Foundation
import Testing
@testable import WishList

@MainActor
struct AppViewModelTests {
    /// 呼ばれた回数を数え、最初の`failures`回だけ失敗する。
    private actor Loader {
        private(set) var callCount = 0
        private let failures: Int

        init(failures: Int = 0) {
            self.failures = failures
        }

        func load() async throws -> AppDependencies {
            callCount += 1
            if callCount <= failures { throw DomainError.storage }
            let container = try LocalStore.makeContainer(at: .inMemory)
            let repository = await LocalRepository.make(container: container)
            return AppDependencies(repository: repository, photoStore: PhotoStore(folder: .temporaryDirectory), calendarFilterClient: .preview, sortPreferenceClient: .inMemory(), profileClient: .inMemory(), reminderClient: .preview(), reminderSettingsClient: .inMemory())
        }
    }

    private func isReady(_ viewModel: AppViewModel) -> Bool {
        if case .ready = viewModel.phase { true } else { false }
    }

    @Test func 読み込みが終わると使える状態になる() async {
        let loader = Loader()
        let viewModel = AppViewModel(load: { try await loader.load() })
        await viewModel.start()
        #expect(isReady(viewModel))
    }

    @Test func 失敗するとメッセージを出しやり直すと使える() async throws {
        let loader = Loader(failures: 1)
        let viewModel = AppViewModel(load: { try await loader.load() })

        await viewModel.start()
        guard case .failed(let message) = viewModel.phase else {
            Issue.record("失敗の状態になっていない")
            return
        }
        #expect(message == DomainError.storage.localizedDescription)

        await viewModel.start()
        #expect(isReady(viewModel))
    }

    @Test func 何度呼んでも読み込みは1回だけ() async {
        let loader = Loader()
        let viewModel = AppViewModel(load: { try await loader.load() })
        async let first: Void = viewModel.start()
        async let second: Void = viewModel.start()
        _ = await (first, second)
        await viewModel.start()
        #expect(await loader.callCount == 1)
    }
}
