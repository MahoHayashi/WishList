import Foundation
import Testing
@testable import WishList

@MainActor
struct ProfileViewModelTests {
    private func makeViewModel(
        client: ProfileClient = .inMemory(), dependencies: AppDependencies = .preview(), photoClient: PhotoClient = .preview
    ) -> ProfileViewModel {
        ProfileViewModel(
            profileClient: client, bookClient: dependencies.bookClient, wishClient: dependencies.wishClient, photoClient: photoClient,
            reminders: ReminderViewModel(dependencies: dependencies)
        )
    }

    @Test func 名前と枠の色が次に開いたときも残る() {
        let suiteName = "ProfileViewModelTests.\(UUID().uuidString)"
        defer { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }
        let client = ProfileClient.local(suiteName: suiteName)
        let photo = WishPhoto.sample()
        let viewModel = makeViewModel(client: client)
        #expect(viewModel.profile == UserProfile())
        #expect(viewModel.profile.initial == nil)

        viewModel.update(name: "  aoi ", photo: photo)
        viewModel.setFrameColor(.beige)
        let reopened = makeViewModel(client: .local(suiteName: suiteName))
        #expect(reopened.profile == UserProfile(name: "aoi", photo: photo, frameColor: .beige))
        #expect(reopened.profile.initial == "A")
    }

    @Test func 写真を選ぶとすぐに変わり外すと消える() async {
        let viewModel = makeViewModel()
        await viewModel.changePhoto { Data() }
        #expect(viewModel.profile.photo != nil)
        await viewModel.loadPhoto()
        #expect(viewModel.photoImage != nil)

        viewModel.update(name: "", photo: nil)
        await viewModel.loadPhoto()
        #expect(viewModel.photoImage == nil)
        #expect(viewModel.photoErrorMessage == nil)
    }

    @Test func 写真を読めないと理由を出し今の写真は残る() async {
        let photo = WishPhoto.sample()
        let client = ProfileClient.inMemory(UserProfile(photo: photo))
        let viewModel = makeViewModel(client: client)
        await viewModel.changePhoto { nil }
        #expect(viewModel.photoErrorMessage == DomainError.validation(.unreadablePhoto).localizedDescription)
        #expect(client.load().photo == photo)
        #expect(!viewModel.isAddingPhoto)
    }

    @Test(.timeLimit(.minutes(5))) func 本と達成したWishを数える() async {
        let books = WishBook.samples
        let viewModel = makeViewModel(dependencies: .preview(books: books, wishes: Wish.samples(for: books)))
        let observation = Task { await viewModel.observeTotals() }
        while viewModel.totals == nil { await Task.yield() }
        #expect(viewModel.totals == ProfileViewModel.Totals(bookCount: 3, completedWishCount: 73))
        observation.cancel()
        await observation.value
        #expect(viewModel.totalsErrorMessage == nil)
    }

    @Test func 編集は保存するまで反映しない() async {
        let original = UserProfile(name: "Aoi", photo: .sample(), frameColor: .sage)
        let editor = ProfileEditViewModel(profile: original, photoImage: nil, photoClient: .preview)
        #expect(editor.draft == original)

        editor.name = " Sora "
        editor.removePhoto()
        #expect(editor.draft == UserProfile(name: "Sora", photo: nil, frameColor: .sage))
        await editor.changePhoto { Data() }
        #expect(editor.draft.photo != nil)
        #expect(editor.photoImage != nil)
        await editor.changePhoto { nil }
        #expect(editor.errorMessage != nil)
        #expect(editor.draft.photo != nil)
    }
}
