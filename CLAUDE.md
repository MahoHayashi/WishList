# WishBook（iOSアプリ）

やりたいこと（Wish）を一冊の本にまとめ、叶えた思い出を残すiPhoneアプリ。SwiftUI・個人開発。
アプリ名は**WishBook**で決定。Xcodeのプロジェクト名、ターゲット名、Bundle IDは`WishList`のまま変えない。

名前の使い分け

- `WishBook`：使う人に見えるアプリの名前。コードでは、一冊の本を表すデータの型の名前。
- `WishList`：プロジェクトとモジュールの名前。画面では、本の中の「WishList」の章だけに使う。
- `WishList`という名前の型は作らない（アプリのモジュール名と重なるため）。章の画面は`WishListView`、`WishListViewModel`のように名付ける。

会話・コメント・コミットメッセージは日本語、コード中の名前は英語で書く。

## 作業の前に読むもの

| ファイル | 内容 | 読むとき |
|---|---|---|
| `docs/spec.md` | 何を作るか | 機能を作る・変えるとき |
| `docs/ARCHITECTURE.md` | どう作るか | コードを書くとき |
| `docs/DESIGN.md` | どう見せるか | UIを作るとき |
| `docs/screens/WishList-png/` | 17画面の完成形 | UIを作るとき、該当画面を必ず見る |

全部を毎回読まず、作業に関係する章だけ読む。
`docs/screens/WishList.html` は1.5MBのひとまとめのファイルなので、丸ごと読み込まない。寸法や色は`DESIGN.md`で確認する。

### 食い違っていたら

- 機能は`spec.md`、技術は`ARCHITECTURE.md`、見た目は`DESIGN.md`とPNGを優先する。
- デザインと仕様の対応は`DESIGN.md`の8章にまとめてある。
- `spec.md`で「案」「未決定」「要確認」とあるもの、`DESIGN.md`の9章（デザインがない画面）に当たるものは、作る前に質問する。

## プロジェクトの構成

```
WishList/               リポジトリのルート
├─ docs/                仕様とデザイン。アプリには含めない
├─ WishList/            アプリのコード
├─ WishListTests/       単体テスト
├─ WishListUITests/     UIテスト
└─ WishList.xcodeproj
```

- `ARCHITECTURE.md` 4章のフォルダ構成は、アプリのコードを置く内側の`WishList/`の下に作る。テストと`docs/`は上の図の場所のままにする。内側は`App/` `Features/` `Domain/` `Dependencies/` `Infrastructure/` `DesignSystem/` `Resources/`に分ける。
- `WishList/`などのフォルダはXcodeと同期している。ファイルを足すだけでターゲットに入るので、そのために`project.xcproj`を編集しない。
- 資料やメモを`WishList/`（アプリ側）に置かない。アプリに含まれてしまう。

## コードのルール

- MVVM + Repository。Viewは表示と入力、ViewModel（`@MainActor @Observable`）は画面の状態と操作を受け持つ。小さな部品にはViewModelを作らない。
- `Domain`はSwiftUI・SwiftData・Firebaseをimportしない。ViewModelもSDKを直接呼ばず、initで渡されたClientを使う。
- 達成状態の正本はWishだけ。Bingoのライン、カレンダーの予定、進捗はWishから計算し、別に保存しない。
- 予定日・期限・達成日は時刻を持たない日付（`LocalDate`）、本の期間は年月（`YearMonth`）で扱う。
- 写真はファイルに保存し、DBには相対パスだけを入れる。一覧ではサムネイルを使う。
- このプロジェクトは初期設定でMainActorに隔離される（`SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`）。Domainの型や裏側で動かす処理には、必要に応じて`nonisolated`を付ける。
- 強制アンラップ（`!`）と`try!`を使わない。エラーは握りつぶさず画面に伝える。
- 外部ライブラリは、入れる前に理由を説明して確認する。Firebaseは共有機能のPhase 3まで入れない。

## UIのルール

- 色・文字・余白・角丸は`DesignSystem/Tokens`に定義し、画面に値を直接書かない。
- 先に`DesignSystem/Components`を探し、同じ部品を作り直さない。
- 390ptの固定サイズにせず、Safe Areaと画面幅に合わせる。押せる範囲は44pt以上。
- Dynamic Type、VoiceOver、「視差効果を減らす」に対応する。色だけで状態を伝えない。
- ダークモードはデザインがないため、決まるまでライト固定。
- 画面と部品には`#Preview`を付ける。デザインの本・Wish・人名・数字はサンプルなので、プレビュー用のデータにだけ使う。
- まだ動かないボタンやタブを、押せる状態のまま残さない。

## ビルドとテスト

```bash
xcrun simctl list devices available     # 使えるシミュレータを確認
xcodebuild -project WishList.xcodeproj -scheme WishList -destination 'platform=iOS Simulator,name=<機種名>' build
xcodebuild -project WishList.xcodeproj -scheme WishList -destination 'platform=iOS Simulator,name=<機種名>' test
```

- コードを変えたらビルドし、通ったことを確かめてから完了と伝える。確かめられなかったときは、そう伝える。
- Domainのロジック（Bingo判定、日付、進捗）には単体テストを付ける。
- UIを作ったら、シミュレータの表示を該当するPNGと見比べ、違いを報告する。

## 進め方

- `ARCHITECTURE.md` 18章の順に進める。**Phase 2（Bingo/Calendar）まで完了**。個人向けのプロフィール、検索、並び替え、期限と予定日の通知も完了。Phase 3（共有）はまだ始めていない。表紙の写真を選ぶ機能は後回し。アーカイブとゴミ箱は作らない。Phaseが終わったら、この行を更新する。
- 頼まれた範囲だけを作る。先のPhaseの機能を先回りして作らない。
- 複数のファイルにまたがる作業は、先に短い計画を出して確認を取る。
- 設計や仕様を変えたほうがよいときは、変える前に提案する。決まったら`docs/`も一緒に更新する。

## ブランチ

- `main`は、いつでもビルドできて動く状態に保つ。`main`に直接コミットしない。
- 作業を始める前に、最新の`main`からブランチを作る。1つのブランチでは1つの機能だけを扱う。
- 名前は「種類/内容」を英語で付ける。
  - `feature/home-bookshelf`：機能の追加
  - `fix/wish-progress`：不具合の修正
  - `refactor/wish-repository`：整理
  - `docs/architecture-update`：資料の更新
- 今の作業と関係のない変更が必要になったら、混ぜずに知らせる。
- `main`へは、必ずPRを通して入れる。

## PR（プルリクエスト）

**すべてのPRは、開発者本人が見て承認する。Claudeは承認もマージもしない。** 自動マージも設定しない。小さな修正や資料だけの変更も同じ。

- 機能が1つできたら、ビルドとテストが通ることを確かめ、作業ブランチをプッシュしてPRを作る。
- 1つのPRは1つの機能だけにし、見て確かめられる大きさに収める。大きくなりそうなら、作る前に分け方を提案する。
- PRを作ったら、URLと見てほしいところを伝えて止まる。承認を待つ間に、そのPRの変更を前提にした次の作業を始めない。
- 指摘を受けたら同じブランチで直し、新しいコミットとして追加する。何をどう直したかを伝える。
- マージとブランチの削除は本人が行う。マージされたと聞いたら、最新の`main`を取り込んでから次のブランチを作る。

PRのタイトルはコミットと同じ「種類: 何をしたか」の形にする。本文は日本語で、次の形にする。

```markdown
## 何をしたか

## 見てほしいところ
（迷った点、仕様やデザインと変えた点。なければ「なし」）

## 確かめ方
（シミュレータで試す手順）

## 確認したこと
- [ ] ビルドが通った
- [ ] テストが通った
- [ ] デザインのPNGと見比べた（UIを変えたとき）

## 画面
（UIを変えたときはスクリーンショット。付けられないときは保存場所を書く）
```

確認していない項目にチェックを付けない。

## コミット

- 機能や部品が1つできるたびに、こまめにコミットする。確認を待たなくてよい。
- 1つのコミットには1つの変更だけを入れる。機能の追加、見た目の調整、整理（リファクタリング）、資料の更新は分ける。
- 大きな機能は、動く単位に分けてコミットする（例：データの型 → 保存処理 → 画面 → テスト）。
- コミットの前にビルドし、関係するテストが通ることを確かめる。ビルドできない状態ではコミットしない。
- コミットの前に`git status`と`git diff`を見て、関係のない変更が混ざっていないか確かめる。`git add .`でまとめて追加しない。自分が変えていないファイルの変更は、含めずに知らせる。
- メッセージは「種類: 何をしたか」を日本語で1行にまとめる。

```
feat: Homeに本棚の2列表示を追加
fix: 達成を取り消しても進捗が戻らない問題を修正
style: 本の表紙の余白をデザインに合わせて調整
refactor: Wishの保存処理をRepositoryに移動
test: Bingoのライン判定のテストを追加
docs: 最低iOSの決定をARCHITECTURE.mdに反映
```

- プッシュは、PRを作るときと指摘を直したときに、作業ブランチだけを対象に行う。`main`にはプッシュしない。
- 履歴の書き換え（`amend`、`rebase`、`reset --hard`、強制プッシュ）は、頼まれたときだけ行う。
- 鍵、トークン、`GoogleService-Info.plist`、`.DS_Store`、`xcuserdata/`をコミットしない。

## 動作環境（決定）

- 最低iOSは**18**。iOS 26以降のAPIは`if #available`で分け、18での代わりの表示を用意する。
- **Swift 6**（言語モードも6）。
- 単体テストは**Swift Testing**（`@Test`、`#expect`）。UIテストはXCTest。
- **iPhoneのみ**。iPadは対象外。画面は縦向きに固定する。
