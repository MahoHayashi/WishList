//
//  WishListUITests.swift
//  WishListUITests
//
//  Created by maho hayashi on 2026/12/30.
//

import XCTest

final class WishListUITests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    /// 端末のデータベースを開けて、Homeがエラーなしで表示されること。
    @MainActor
    func testLaunchShowsHome() throws {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.staticTexts["My WishList"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["もう一度試す"].waitForExistence(timeout: 2))
    }

    /// 0冊の状態から本を作ると、本棚に並ぶこと。
    @MainActor
    func testCreateBook() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-inMemoryStore"]
        app.launch()

        XCTAssertTrue(app.staticTexts["まだ本がありません"].waitForExistence(timeout: 5))
        app.buttons["本を作る"].firstMatch.tap()

        let titleField = app.textFields["本のタイトル、必須"]
        XCTAssertTrue(titleField.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["完了"].firstMatch.isEnabled)
        titleField.tap()
        titleField.typeText("Trip 2027")
        app.buttons["セージ"].tap()
        app.buttons["花束"].tap()
        app.buttons["完了"].firstMatch.tap()

        XCTAssertTrue(app.buttons["完了"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["Trip 2027"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["まだ本がありません"].exists)

        // 本を開くとカテゴリが並び、戻ると本棚が出ること。
        app.buttons["Trip 2027"].tap()
        XCTAssertTrue(app.staticTexts["まだWishがありません"].waitForExistence(timeout: 5))
        app.buttons["Travel"].tap()
        XCTAssertTrue(app.staticTexts["このカテゴリのWishはありません"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["My WishList"].waitForExistence(timeout: 5))
    }

    /// 本を開いて、カテゴリとWishを追加し、達成、編集、削除ができること。
    @MainActor
    func testManageWish() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-inMemoryStore"]
        app.launch()
        XCTAssertTrue(app.staticTexts["まだ本がありません"].waitForExistence(timeout: 5))
        app.buttons["本を作る"].firstMatch.tap()
        let titleField = app.textFields["本のタイトル、必須"]
        XCTAssertTrue(titleField.waitForExistence(timeout: 5))
        titleField.tap()
        titleField.typeText("Trip")
        app.buttons["完了"].firstMatch.tap()
        XCTAssertTrue(app.buttons["完了"].waitForNonExistence(timeout: 5))
        app.buttons["Trip"].tap()
        XCTAssertTrue(app.staticTexts["まだWishがありません"].waitForExistence(timeout: 5))

        app.buttons["追加"].tap()
        app.buttons["カテゴリを追加"].tap()
        let nameField = app.textFields["カテゴリの名前、必須"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        nameField.tap()
        nameField.typeText("Live")
        app.buttons["保存"].tap()
        XCTAssertTrue(nameField.waitForNonExistence(timeout: 5))

        app.buttons["追加"].tap()
        app.buttons["Wishを追加"].tap()
        let wishField = app.textFields["叶えたいこと、必須"]
        XCTAssertTrue(wishField.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["保存"].isEnabled)
        wishField.tap()
        wishField.typeText("See the sea\n")
        app.buttons["Live"].firstMatch.tap()
        app.buttons["予定日"].tap()
        app.buttons["保存"].tap()
        XCTAssertTrue(wishField.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["See the sea"].firstMatch.waitForExistence(timeout: 5))

        // 丸を押すと達成、それより右を押すと編集が開くこと。
        let check = app.descendants(matching: .any)["See the seaの達成"].firstMatch
        XCTAssertEqual(check.value as? String, "未達成")
        check.tap()
        XCTAssertTrue(app.descendants(matching: .any)["1個中1個達成"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Wishを編集"].exists)
        check.tap()
        XCTAssertTrue(app.descendants(matching: .any)["1個中0個達成"].firstMatch.waitForExistence(timeout: 5))

        app.buttons["See the sea"].tap()
        XCTAssertTrue(app.staticTexts["Wishを編集"].waitForExistence(timeout: 5))
        wishField.tap()
        wishField.typeText(" again\n")
        app.buttons["保存"].tap()
        XCTAssertTrue(wishField.waitForNonExistence(timeout: 5))
        let edited = app.buttons.matching(NSPredicate(format: "label CONTAINS 'again' AND NOT label ENDSWITH '達成'")).firstMatch
        XCTAssertTrue(edited.waitForExistence(timeout: 5))

        edited.tap()
        XCTAssertTrue(wishField.waitForExistence(timeout: 5))
        if !app.buttons["Wishを削除"].isHittable { app.swipeUp() }
        app.buttons["Wishを削除"].tap()
        app.alerts.buttons["削除"].tap()
        XCTAssertTrue(app.staticTexts["まだWishがありません"].waitForExistence(timeout: 5))
    }

    /// 達成したWishに思い出を残し、本を編集してゴミ箱に入れ、元に戻せること。
    @MainActor
    func testMemoryAndTrash() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-inMemoryStore"]
        app.launch()
        app.buttons["本を作る"].firstMatch.tap()
        let titleField = app.textFields["本のタイトル、必須"]
        XCTAssertTrue(titleField.waitForExistence(timeout: 5))
        titleField.tap()
        titleField.typeText("Trip\n")
        app.buttons["完了"].firstMatch.tap()
        XCTAssertTrue(titleField.waitForNonExistence(timeout: 5))
        app.buttons["Trip"].tap()

        XCTAssertTrue(app.buttons["追加"].waitForExistence(timeout: 5))
        app.buttons["追加"].tap()
        app.buttons["Wishを追加"].tap()
        let wishField = app.textFields["叶えたいこと、必須"]
        XCTAssertTrue(wishField.waitForExistence(timeout: 5))
        wishField.tap()
        wishField.typeText("Sea\n")
        app.buttons["保存"].tap()
        XCTAssertTrue(wishField.waitForNonExistence(timeout: 5))

        app.buttons["Seaの達成"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["1個中1個達成"].firstMatch.waitForExistence(timeout: 5))
        app.buttons["Sea"].tap()
        XCTAssertTrue(app.buttons["思い出を残す"].waitForExistence(timeout: 5))
        app.buttons["思い出を残す"].tap()
        let comment = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'コメント' AND value != nil")).firstMatch
        XCTAssertTrue(wishField.waitForExistence(timeout: 5))
        if !comment.isHittable { app.swipeUp() }
        comment.tap()
        comment.typeText("Beautiful")
        app.buttons["保存"].tap()
        XCTAssertTrue(app.staticTexts["Beautiful"].waitForExistence(timeout: 5))
        app.buttons["閉じる"].firstMatch.tap()

        XCTAssertTrue(app.buttons["本の操作"].waitForExistence(timeout: 5))
        app.buttons["本の操作"].tap()
        app.buttons["ゴミ箱に入れる"].tap()
        app.alerts.buttons["ゴミ箱に入れる"].tap()
        XCTAssertTrue(app.staticTexts["まだ本がありません"].waitForExistence(timeout: 5))
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'ゴミ箱'")).firstMatch.tap()
        XCTAssertTrue(app.buttons["Tripを元に戻す"].waitForExistence(timeout: 5))
        app.buttons["Tripを元に戻す"].tap()
        XCTAssertTrue(app.staticTexts["ゴミ箱は空です"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["Trip"].waitForExistence(timeout: 5))
    }

    /// カレンダーで本を選んでWishを追加すると、その本のWishListにも入ること。
    @MainActor
    func testAddWishFromCalendar() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-inMemoryStore"]
        app.launch()
        for title in ["Trip", "Food trip"] {
            app.buttons["本を作る"].firstMatch.tap()
            let titleField = app.textFields["本のタイトル、必須"]
            XCTAssertTrue(titleField.waitForExistence(timeout: 5))
            titleField.tap()
            titleField.typeText("\(title)\n")
            app.buttons["完了"].firstMatch.tap()
            XCTAssertTrue(titleField.waitForNonExistence(timeout: 5))
        }

        app.tabBars.buttons["Calendar"].tap()
        XCTAssertTrue(app.buttons["この日にWishを追加"].waitForExistence(timeout: 5))
        app.buttons["この日にWishを追加"].tap()
        let wishField = app.textFields["叶えたいこと、必須"]
        XCTAssertTrue(wishField.waitForExistence(timeout: 5))
        wishField.tap()
        wishField.typeText("Sea\n")
        XCTAssertFalse(app.buttons["保存"].isEnabled)
        app.buttons["追加する本、必須"].tap()
        // シートの後ろにも、同じ名前の絞り込みのチップがある。見出しより下にあるメニューの項目を押す。
        let sheetTop = app.staticTexts["Wishを追加"].firstMatch.frame.maxY
        XCTAssertTrue(app.buttons["Food trip"].firstMatch.waitForExistence(timeout: 5))
        let menuItem = app.buttons.matching(identifier: "Food trip").allElementsBoundByIndex.first { $0.frame.minY > sheetTop }
        try XCTUnwrap(menuItem).tap()
        app.buttons["保存"].tap()
        XCTAssertTrue(wishField.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Sea"].waitForExistence(timeout: 5))

        app.tabBars.buttons["Home"].tap()
        app.buttons["Food trip"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["1個中0個達成"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Sea"].exists)
    }

    /// 付箋からBingoを作り、Wishを達成するとBingoにも反映されること。
    @MainActor
    func testCreateBingo() throws {
        let app = launchWithWish()

        app.buttons["Bingoの章"].tap()
        XCTAssertTrue(app.buttons["Bingoを作成する"].waitForExistence(timeout: 5))
        app.buttons["Bingoを作成する"].tap()
        XCTAssertTrue(app.buttons["1行1列、空きマス"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["完了"].isEnabled)
        app.buttons["1行1列、空きマス"].tap()
        XCTAssertTrue(app.staticTexts["Wishを選ぶ"].waitForExistence(timeout: 5))
        app.buttons["Sea"].firstMatch.tap()
        XCTAssertTrue(app.buttons["1行1列、Sea"].waitForExistence(timeout: 5))
        app.buttons["完了"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["9マス中0マス達成"].firstMatch.waitForExistence(timeout: 5))

        app.buttons["WishListの章"].tap()
        XCTAssertTrue(app.buttons["Seaの達成"].waitForExistence(timeout: 5))
        app.buttons["Seaの達成"].tap()
        app.buttons["Bingoの章"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["9マス中1マス達成"].firstMatch.waitForExistence(timeout: 5))

        // マスのメニューから取り消し、外せること。
        app.buttons["1行1列、Sea、達成済み"].tap()
        XCTAssertTrue(app.buttons["達成を取り消す"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["思い出を見る"].exists)
        app.buttons["達成を取り消す"].tap()
        XCTAssertTrue(app.buttons["1行1列、Sea"].waitForExistence(timeout: 5))
        app.buttons["1行1列、Sea"].tap()
        XCTAssertTrue(app.buttons["達成にする"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Wishを編集"].exists)
        app.buttons["マスから外す"].tap()
        XCTAssertTrue(app.buttons["1行1列、空きマス"].waitForExistence(timeout: 5))
    }

    /// Bingoを足して、めくり、削除し、下のタブの一覧からも開けること。
    @MainActor
    func testBingoPagesAndList() throws {
        let app = launchWithWish()
        app.buttons["Bingoの章"].tap()
        XCTAssertTrue(app.buttons["Bingoを作成する"].waitForExistence(timeout: 5))
        app.buttons["Bingoを作成する"].tap()
        XCTAssertTrue(app.buttons["ランダム配置"].waitForExistence(timeout: 5))
        app.buttons["ランダム配置"].tap()
        app.buttons["完了"].tap()
        XCTAssertTrue(app.buttons["Bingoを追加"].waitForExistence(timeout: 5))

        // 2枚目を作るとそのページが開き、マスの上からスワイプしても戻れること。
        app.buttons["Bingoを追加"].tap()
        XCTAssertTrue(app.buttons["ランダム配置"].waitForExistence(timeout: 5))
        app.buttons["ランダム配置"].tap()
        app.buttons["完了"].tap()
        let secondPage = app.descendants(matching: .any)["2ページ中2ページ目"].firstMatch
        XCTAssertTrue(secondPage.waitForExistence(timeout: 5))
        let sea = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Sea'")).firstMatch
        XCTAssertTrue(sea.waitForExistence(timeout: 5))
        let start = sea.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 260, dy: 0)))
        XCTAssertTrue(app.descendants(matching: .any)["2ページ中1ページ目"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["別のWishに変える"].exists)

        app.buttons["このBingoの操作"].tap()
        app.buttons["Bingoを削除"].tap()
        app.alerts.buttons["削除"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["1ページ中1ページ目"].firstMatch.waitForExistence(timeout: 5))

        // 下のタブの一覧から、その本のBingoのページが開き、戻ると一覧に戻ること。
        app.tabBars.buttons["Bingo"].tap()
        let card = app.buttons["Trip、まだ0ライン、9マス中0マス達成"]
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        card.tap()
        XCTAssertTrue(app.buttons["Bingoを追加"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(card.waitForExistence(timeout: 5))
    }

    /// アーカイブすると本棚から消え、Archived Booksから開いて、本棚に戻せること。
    @MainActor
    func testArchiveBook() throws {
        let app = launchWithWish()
        app.buttons["本の操作"].tap()
        app.buttons["アーカイブする"].tap()
        XCTAssertTrue(app.staticTexts["まだ本がありません"].waitForExistence(timeout: 5))
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Archived Books'")).firstMatch.tap()
        XCTAssertTrue(app.buttons["Tripを本棚に戻す"].waitForExistence(timeout: 5))
        app.buttons["Trip"].tap()
        XCTAssertTrue(app.buttons["Seaの達成"].waitForExistence(timeout: 5))
        app.buttons["本の操作"].tap()
        app.buttons["本棚に戻す"].tap()
        XCTAssertTrue(app.staticTexts["アーカイブした本はありません"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["Trip"].waitForExistence(timeout: 5))
    }

    /// 「Trip」の本に、Wish「Sea」を1つ入れて開いた状態にする。
    @MainActor
    private func launchWithWish() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-inMemoryStore"]
        app.launch()
        app.buttons["本を作る"].firstMatch.tap()
        let titleField = app.textFields["本のタイトル、必須"]
        XCTAssertTrue(titleField.waitForExistence(timeout: 5))
        titleField.tap()
        titleField.typeText("Trip\n")
        app.buttons["完了"].firstMatch.tap()
        XCTAssertTrue(titleField.waitForNonExistence(timeout: 5))
        app.buttons["Trip"].tap()
        XCTAssertTrue(app.buttons["追加"].waitForExistence(timeout: 5))
        app.buttons["追加"].tap()
        app.buttons["Wishを追加"].tap()
        let wishField = app.textFields["叶えたいこと、必須"]
        XCTAssertTrue(wishField.waitForExistence(timeout: 5))
        wishField.tap()
        wishField.typeText("Sea\n")
        app.buttons["保存"].tap()
        XCTAssertTrue(wishField.waitForNonExistence(timeout: 5))
        return app
    }

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
