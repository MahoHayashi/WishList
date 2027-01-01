# WishBook — ARCHITECTURE

- バージョン：0.2（MVVM採用版）
- 参照：`spec.md` v0.2（2026-12-30）
- 対象：iPhone / iOS
- 状態：実装前の技術設計。機能仕様は spec.md を正とし、本書の未承認の技術選定・補完仕様は提案として扱う。

## 1. 設計目標

- 本棚・ページ・付箋・Bingoという独自UIをSwiftUIで実現する。
- 個人本はログイン不要、オフラインで利用可能にする。
- 共有本は認証・アクセス制御・リアルタイム同期を備える。
- Wishを唯一の達成状態の情報源とし、Bingo・Calendar・進捗を導出する。
- 個人開発に適した規模を維持し、必要な段階で機能を追加する。

## 2. 技術スタック

| 領域 | 採用推奨技術 | 理由・用途 |
|---|---|---|
| 言語 | Swift 6（言語モードも6、決定） / Swift Concurrency | 型安全性、async/await、データ競合の抑制 |
| UI | SwiftUI | 宣言的UI、独自の本棚・ページ表現 |
| 画面の向き | 縦のみ（決定） | 横向きのデザインがないため |
| 最低OS | iOS 18（決定） | 動作を確かめられる一番古い版。iOS 26以降のAPIは`if #available`で分け、18での代わりの表示を用意する |
| 対応機種 | iPhoneのみ（決定） | iPadは将来候補 |
| 状態管理 | MVVM / Observation（@Observable） | 画面状態と操作ロジックの分離 |
| ローカルDB | SwiftData | 個人本の永続化、スキーマ移行 |
| 設定 | UserDefaults / AppStorage | 表示設定など小規模な非機密データ |
| 認証 | AuthenticationServices + Firebase Authentication | Sign in with Apple、共有利用時の本人確認 |
| 共有DB | Cloud Firestore | リアルタイム更新、キャッシュ |
| 写真 | PhotosUI / ImageIO / FileManager / Cloud Storage for Firebase | 選択、縮小、ローカル保存、共有写真 |
| バックエンド | Cloud Functions for Firebase（TypeScript） | 招待・権限変更・削除・通知など信頼境界の処理 |
| 定期処理 | Cloud Scheduler + Cloud Functions | 期限切れ招待の削除 |
| 通知 | UserNotifications / FCM / APNs | ローカル・共有通知 |
| Calendar | Foundation Calendar + SwiftUI | 写真付き月間カレンダーの独自UI |
| 画像共有 | ImageRenderer / ShareLink | 本・Bingoの画像生成と共有 |
| Widget | WidgetKit / App Intents / App Groups | 後続機能 |
| テスト | Swift Testing（単体、決定） / XCTest（UIテスト） / Firebase Emulator Suite | ロジック・状態遷移・権限の検証 |
| CI/CD | GitHub Actions / Xcode / TestFlight | ビルド・テスト・配布 |

依存ライブラリはSwift Package Managerで管理する。Firebase SDKの具体的バージョンは実装開始時にXcode・最低OSとの互換性を確認し、Package.resolvedをコミットする。本書は最新SDKの実機検証結果ではない。

### MVVMを選ぶ理由

ユーザーの決定によりMVVMを採用する。SwiftUIのObservationを活用し、Viewは描画と入力、ViewModelは画面状態と操作、ModelはDomainモデルとビジネスルールを担当する。Repositoryで永続化を抽象化し、個人開発に適した構成を維持する。小さな表示コンポーネントには専用ViewModelを設けない。

## 3. 全体アーキテクチャ

```mermaid
flowchart TD
  V[SwiftUI Views] --> F[MVVM ViewModels]
  F --> D[Domain models / Use cases]
  F --> C[Dependency clients]
  C --> R[Repository implementations]
  R --> L[SwiftData / Local image files]
  R --> S[Firestore / Storage]
  C --> A[Authentication]
  C --> B[Callable Cloud Functions]
  C --> N[Notifications]
  B --> S
```

依存方向はPresentation → Domain / Clientの抽象 → Infrastructureの実装。DomainはSwiftUI、SwiftData、Firebaseに依存しない。ViewModelはSDKを直接呼び出さず、初期化時に注入されたClientまたはRepositoryの抽象を利用する。永続化モデル・Firestore DTO・画面表示用モデルを分離し、必要な変換はInfrastructureで行う。

### データの責務

| データ | 正本 | 補足 |
|---|---|---|
| 個人本・Wish | SwiftData | 端末内。ログインしても自動アップロードしない |
| 共有本・Wish | Firestore | SDKキャッシュを利用。SwiftDataへの二重書き込みは初期版で行わない |
| 個人写真 | Application Support配下のファイル | DBには相対パス・メタデータのみ |
| 共有写真 | Firebase Storage | Firestoreにオブジェクト参照を保持 |
| 表示設定 | UserDefaultsまたはユーザー別設定DB。UserDefaultsの使用は`Resources/PrivacyInfo.xcprivacy`で申告する | 共有本の並び順などは他メンバーに影響させない |
| Bingo達成・Calendarイベント | Wishから導出 | 独立した編集可能な状態として保存しない |

## 4. ディレクトリ構成

初期は単一iOSターゲット内でFeature単位に整理し、必要になった時点でSwift Packageへ分割する。

```text
WishList/
├── App/
│   ├── WishListApp.swift
│   ├── AppViewModel.swift
│   └── AppView.swift
├── Features/
│   ├── Home/
│   ├── BookCreation/
│   ├── BookDetail/
│   ├── WishList/
│   ├── WishEditor/
│   ├── WishMemory/
│   ├── BingoList/
│   ├── BingoDetail/
│   ├── BingoEditor/
│   ├── Calendar/
│   ├── Profile/
│   ├── Membership/
│   └── Settings/
├── Domain/
│   ├── Models/
│   ├── UseCases/
│   ├── BingoEngine.swift
│   └── CalendarEventBuilder.swift
├── Dependencies/
│   ├── BookClient.swift
│   ├── WishClient.swift
│   ├── BingoClient.swift
│   ├── MemoryClient.swift
│   ├── PhotoClient.swift
│   ├── AuthClient.swift
│   └── NotificationClient.swift
├── Infrastructure/
│   ├── Persistence/SwiftData/
│   ├── Firebase/
│   ├── Repositories/
│   └── Images/
├── DesignSystem/
│   ├── Tokens/
│   ├── Components/
│   └── Animations/
├── Resources/
│   ├── Assets.xcassets
│   └── Localizable.xcstrings
├── WishListTests/
├── WishListUITests/
├── firebase/
│   ├── functions/src/
│   ├── firestore.rules
│   ├── firestore.indexes.json
│   └── storage.rules
├── spec.md
└── ARCHITECTURE.md
```

各Featureは原則 `HomeView.swift` / `HomeViewModel.swift` のように画面名付きのViewとViewModelで構成する。Domainモデルは共通のDomainに配置する。Appで依存関係を組み立て、ViewModelのinitializerへ注入する。

## 5. 状態管理とナビゲーション

AppViewModelが選択中のタブ、認証状態、各タブのナビゲーションを管理する。Home / Bingo / CalendarはそれぞれNavigationStackを持ち、タブ切替時も画面状態を保持する。プロフィールは右上アバターから共通の画面を開く。

BookDetailViewModelはbookID、選択中の付箋（WishList/Bingo）、ページ番号、フィルターを管理する。Homeから新しく本を開く場合はWishListの1ページ目。Bingo一覧から開く場合は対象カードを指定してBingo章へ直接遷移する。最新モックに従い本の内部でもTabBarを表示する案とする。

```swift
import Observation

@MainActor
@Observable
final class WishListViewModel {
    let bookID: UUID
    private let client: WishClient
    private(set) var wishes: [Wish] = []
    var selectedCategoryID: UUID?
    var page = 0
    private(set) var isLoading = false
    private(set) var errorMessage: String?

    init(bookID: UUID, client: WishClient) {
        self.bookID = bookID
        self.client = client
    }

    func observe() async {
        isLoading = true
        defer { isLoading = false }
        do {
            for try await snapshot in client.observe(bookID) {
                try Task.checkCancellation()
                wishes = snapshot
                isLoading = false
            }
        } catch is CancellationError {
            // 画面終了時の正常なキャンセル
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func setCompletion(wishID: UUID, completed: Bool) async {
        do {
            try await client.setCompletion(bookID, wishID, completed)
        } catch is CancellationError {
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
```

上記は構造例であり、Domain型・Client定義・import Foundation等を含む完成コードではない。実装では達成日・達成者、操作中の重複送信防止、エラー表示も追加する。

Viewは所有するViewModelを`@State`で保持し、編集用のバインディングが必要な場合は`@Bindable`を使用する。購読は`.task(id:)`で画面のライフサイクルに結び付ける。タブ選択やNavigationStackのpathはAppViewModelまたは各タブのViewModelが管理し、単純な表示状態はViewの`@State`に留める。

### 更新フロー

1. ViewがViewModelのメソッドを呼ぶ。
2. ViewModelが入力検証し、Client経由で保存を実行。
3. Repositoryが対象の正本を更新する。
4. 購読ストリームが新しいスナップショットを配信する。
5. 各ViewModelがHome進捗・WishList・Bingo・Calendarを再計算し、ObservationでViewに反映する。

同じWishを各画面で独立して変更・保存しない。Repositoryは同じインスタンスを共有し、ローカル保存後にも変更通知を配信する。購読は画面終了・認証変更時にキャンセルする。UI更新はMainActor、DB操作はModelActor等で隔離し、境界を越える値はSendableなDomainモデルに変換する。共有操作の失敗は表示し、未確定の書き込みを成功扱いしない。

## 6. データモデル

IDはクライアント生成UUIDを基本とし、FirestoreのユーザーIDはFirebase Auth UID（String）を使用する。ローカルゲストIDは認証UIDとは区別する。日時の作成・更新は共有側でserver timestampを利用する。

| モデル | 主要フィールド |
|---|---|
| User | id, displayName, avatarRef, profileColor |
| WishBook | id, title, type, ownerID, themeColor, decoration, coverPhotoRef, startMonth, endMonth, createdAt, updatedAt |
| Membership | bookID, userID, role, status, joinedAt |
| UserBookPreference | bookID, userID, lastOpenedAt, sortIndex |
| Wish | id, bookID, title, categoryID, plannedDate, dueDate, isCompleted, completedDate, createdBy, sortIndex, createdAt, updatedAt |
| WishMemory | wishID, commonComment, achieverIDs, representativePhotoID |
| WishPhoto | id, wishID, storageRef, thumbnailRef, sortIndex |
| PersonalComment | wishID, authorID, text, updatedAt |
| Category | id, bookID, name, emoji, preset, sortIndex |
| BingoCard | id, bookID, size, hasFreeCenter, wishIDs（空きマスとFREEはnil）, createdAt, updatedAt |
| Invitation | id, bookID, tokenHash, status, expiresAt, createdBy |

### 関連と制約

- WishBook 1:N Wish / Category / BingoCard / Membership。
- Wish 1:0..1 WishMemory、1:0..5 WishPhoto、1:N PersonalComment（著者ごとに1件）。
- BingoCardのwishIDsは、左上から順に並べた最大25件の固定長配列として保持。FREEは中央位置とhasFreeCenterから判定し、wishIDを割り当てない。
- Wishの`isCompleted`は保存せず、`completedDate`があるかどうかから求める。達成を取り消すと`completedDate`は消える。再達成時は前の日付を戻さず、その日の日付にする。
- Categoryの`preset`は最初から用意するカテゴリの種類。独自カテゴリでは空にする。
- Wishのカテゴリは同じ本に属するもののみ。カテゴリ削除時はOtherへ移動する。
- 共有本のメンバーはオーナーを含め最大10人。
- 個人本のSwiftDataモデルは@Relationshipを使わず、bookIDなどのidで結び付ける。WishBookを完全に削除するときの関連データの削除と、Bingo参照のnull化は、保存処理で行い、明示的にテストする。画像ファイルはDBのcascadeでは消えないため別途削除する。
- SwiftDataのVersionedSchema / SchemaMigrationPlanを初期段階から用意する。保存する形を変えるときは新しい版を足し、前の版からの移行をテストする。
- 思い出（`WishMemoryRecord`）と写真（`WishPhotoRecord`）は第3版で追加した。写真もコメントもないときは、思い出の行を作らない。
- 並び替えの設定（本棚の順、最後に開いた時刻、手動の本の順、本ごとのWishの順）とプロフィールは、JSONにしてUserDefaultsに保存する（`SortPreferenceClient`、`ProfileClient`）。`UserBookPreference`とプロフィールのDBへの保存は、共有を作るときに検討する。
- 手動で決めたWishの順は、Wishの`sortIndex`に保存する。作成順は`createdAt`で並べる。
- プロフィールの写真は、思い出の写真と同じフォルダに置く。起動時の片付けで消さないよう、使用中の写真に含める。
- 本を作ると、最初から用意する8つのカテゴリを同時に保存する。

### 日付の扱い

予定日・期限・達成日は時刻ではなく暦日として扱う。DomainにLocalDate（年・月・日）、YearMonth（年・月）を定義し、Firestoreでは `YYYY-MM-DD` / `YYYY-MM` の正規化文字列を利用する。作成・更新・削除時刻は絶対時刻Date/Timestampで保存する。タイムゾーン変更で予定日がずれないようにする。達成日の初期値は端末の現在の暦日。

## 7. Repositoryと依存性注入

```swift
struct WishClient: Sendable {
    var observeAll: @Sendable () -> AsyncThrowingStream<[Wish], Error>
    var observe: @Sendable (UUID) -> AsyncThrowingStream<[Wish], Error>
    var save: @Sendable (Wish) async throws -> Void
    var delete: @Sendable (UUID) async throws -> Void
}
```

個人本では、達成と取り消しも`completedDate`を変えた`save`で行う。共有本では、達成日・達成者を一つのコマンドにまとめる処理を足す。Homeの進捗は`observeAll`のWishから計算する。個人の本、Wish、カテゴリ、思い出は1つの`LocalRepository`が保存し、写真のファイルは`PhotoStore`が受け持つ。削除は、データベースから外した後にファイルを消す。Bookの保存先を識別するLocatorを用い、個人本はLocalRepository、共有本はRemoteRepositoryにルーティングする。ViewModelのinitializerにClientを明示的に注入する。テストではin-memory clientを注入する。Clock、UUID生成、現在日付、通知、写真選択も依存として置換可能にする。

## 8. Firestore設計（共有フェーズ）

```text
users/{uid}                         # 本人の非公開設定
users/{uid}/bookPreferences/{bookId}
books/{bookId}
  members/{uid}                     # role, status, 表示用プロフィール
  wishes/{wishId}                   # Wish + 共通コメント等の小規模メタデータ
    photos/{photoId}
    comments/{uid}                  # 個人コメント
  categories/{categoryId}
  bingoCards/{cardId}               # 最大25セルの配列
invitations/{invitationId}          # サーバー専用
```

本の一覧取得はユーザー自身の所属インデックス（サーバー管理のbookPreferencesまたは専用membership index）からbookIDを取得する方式を推奨する。所属インデックスは権限の正本にせず、各bookのmembersをRulesで検証する。プロフィールは公開検索可能にしない。表示名・アバターはメンバー限定のスナップショットを利用する。

### 同期と競合

- Firestore snapshot listenerを利用し、購読範囲をアクセス可能な本に限定する。
- 通常の単一フィールド編集はフィールド単位更新。全文同時編集は最終確定書き込み優先を暫定方針とする。
- メンバー上限、招待消費、権限譲渡、写真上限、Bingo配置整合性などはサーバー側トランザクションで検証する。
- Wish削除はCallable Functionで処理し、関連Bingoの参照解除と写真削除を行う。大量の関連カードは削除マーカーと再試行可能な分割ジョブを利用し、完了までUIから非表示にする。
- 共有本のオフライン閲覧はキャッシュ範囲で提供する案。初期共有版では整合性が必要な更新はオンライン必須とし、未送信状態を明示する。完全なオフライン編集・競合解決は後続設計。
- ログアウト時は購読・画面状態・共有写真キャッシュを破棄し、Firestore永続キャッシュのアカウント間漏えい対策を実装する。初期共有版はメモリキャッシュを優先する案。

### 検索と集計

初期版はアクセス可能な本の取得済みWishを端末でタイトル・カテゴリ検索する（`WishSearch`）。Firestoreは任意の部分一致全文検索を標準提供しないため、全件取得のコストが問題になる段階で検索設計を見直す。Bingo一覧・Calendarも共通スナップショットから導出する。件数増加時は日付別クエリ・ページング・必要な複合インデックスを追加する。集計値のサーバー保存は性能計測後に検討する。

## 9. Bingoの設計

BingoEngineは純粋なSwiftロジックとし、UIやDBから分離する。

- sizeは3/4/5。wishIDs.countはsize²。FREEは3/5の中央のみ。
- 配置候補は同一bookIDのWish。重複ID禁止。ランダム配置は重複なし抽選。
- 空欄または存在しないWishは未達成。FREEは常に達成。
- 行・列・主対角線・副対角線を列挙し、全セル達成のラインID集合を返す。
- Wish達成数の分母はFREEを除いた必要マス数とし、空欄は未達成として扱う。1マス以上置いてあれば保存できる（作成画面で確かめる）。
- 更新前後のライン集合の差分で新規達成を判定。初回購読時や単なる画面再表示では演出しない。複数ラインは一回の演出にまとめる。
- 共有通知はサーバー側でも同じ判定規則を実装し、イベントIDで重複送信を抑制する。Swift/TypeScript間の共通テストケースを用意する。

## 10. Calendarの設計

CalendarEventBuilderがWishから予定・期限・達成イベントを生成する。イベントIDはwishIDと種別の組み合わせ。独立したCalendar DBは設けない。

`YearMonth`の計算で月末と曜日の配置を求め（端末の暦やタイムゾーンに左右されないようにするため）、SwiftUI LazyVGridで月表示する。月・本ID・種別フィルター・選択日をCalendarViewModelの状態で管理する。日付別イベントを辞書にまとめ、各セルで全Wishを繰り返し走査しない。写真はサムネイルのみ読み込む。絞り込みは`CalendarFilterClient`がUserDefaultsに保存する。「この日にWishを追加」は、本とカテゴリを扱う`CalendarWishAddViewModel`が、入力と保存を`WishAddViewModel`に任せる。端末の標準カレンダーへの書き込みは初期仕様に含めない。

## 11. 写真管理

PhotosPickerでユーザー選択画像を取得し、ImageIOでダウンサンプリングする。提案初期値は長辺1600px、JPEG品質0.8、一覧用サムネイル長辺320px。画質と容量を実測して調整する。位置情報など不要なEXIFは再エンコード時に除去する。

- 個人本：Application Supportの`Photos`フォルダにUUID名で保存。選んだ時点でファイルに保存し、編集をやめて使わなかった写真は次の起動時に片付ける。DBには相対パスを保存。キャッシュは再生成可能なものに限定する。
- 共有本：`books/{bookId}/wishes/{wishId}/{photoId}/...` に保存。公開URLをDBに保存せず認証付きSDKで取得する。
- 写真の登録は予約→アップロード→メタデータ確定の順に行い、5枚制限をサーバーで検証する。失敗・期限切れの予約と孤立ファイルを清掃する。
- 削除時は参照を外し、ファイル削除を再試行可能にする。代表写真を削除したら、残りの先頭の写真に切り替える。
- NSCache等でサムネイルをキャッシュし、一覧で原寸画像を一括デコードしない。共有画像のキャッシュは退出・ログアウト時に破棄する。

## 12. UI / Design System

spec.mdのカラーパレットをColor AssetsとDesign Tokensに定義する。Spacing、Radius、Typography、Shadowを共通化する。

| コンポーネント | 実装案 |
|---|---|
| BookCoverView | ZStack、背表紙、装飾、進捗 |
| BookshelfView | 2列のLazyVGrid、縦スクロール |
| MainTabView | 標準のTabView。iOS 26以降は浮いたカプセルになる。独自のタブバーは作らない |
| BookPageView | 方眼紙をCanvas等で描画、内容は通常のView |
| ChapterTabs | WishList/Bingoの付箋、選択状態を明示 |
| WishRow | チェック、カテゴリ、日付、サムネイル |
| CategoryChip | 横スクロール、選択状態 |
| BingoGrid | サイズ可変のLazyVGrid、達成ラインの強調 |
| PageTurn | めくる間だけページを画像にし、縦に切った層を立体に並べて紙をしならせる。DragGesture、ページ送りボタン |
| EditorSheet | sheet / presentationDetents、入力バリデーション |

固定390pxのレイアウトにせず、Dynamic Type、VoiceOver、44ptを目安としたタップ領域、Reduce Motionに対応する。大きい文字サイズでは1ページの件数を減らすかスクロール可能にする。色だけで達成状態を伝えない。ダークモードは別途デザイン確認し、未対応のまま低コントラストにならないよう初期はライト配色固定も候補とする。

## 13. 認証・共有・セキュリティ

ゲスト利用時は認証不要。共有本作成・参加時のみSign in with Appleを要求する。Appleのnonce検証を含むFirebase認証フローを使用する。認証トークンを独自にUserDefaultsへ保存しない。

### 招待

Callable Functionでオーナー権限を検証して推測困難な招待トークンを発行し、サーバーにはハッシュを保存する。招待リンクは独自ドメインのUniversal Linksを推奨する。Firebase Dynamic Linksには依存しない。未インストール時は案内ページと手動コード入力を利用する。コード入力はレート制限を設ける。参加処理は認証・有効期限・取消状態・人数上限をトランザクションで確認する。リンクだけで本のデータを取得できないようにする。招待期限・再利用可否は未確定。

### 権限

Firestore Rules / Storage Rulesはデフォルト拒否とする。認証済みかつ対象本の有効なメンバーのみ閲覧・許可された編集が可能。ownerID、role、membership、deletedAt等の権限に関わるフィールドはクライアントから自由に変更させない。個人コメントの編集はauthor本人のみ。削除中の本は通常アクセスを拒否し、オーナーの復元処理はFunction経由とする。Storageも本の所属を検証し、ファイルサイズ・contentTypeを制限する。Admin SDKはRulesを迂回するためFunction側でも認証・認可・入力検証を必ず行う。

App Checkを共有版で導入する候補とし、認可の代替にはしない。ログには招待トークン・コメント・写真URLなどを出力しない。アカウント削除はアプリ内導線を設け、Apple認証の取り消し、所有本・共有投稿の扱いをリリース前に決定する。退出後に他者が既に保存した画像まで回収できる保証はしない。

## 14. 削除・バックアップ

- 本の削除は、確認の後に、関連するデータと写真ごとすぐに完全に削除する。`WishBookRecord`の`deletedAt`は以前のゴミ箱で使っていた項目で、保存する形を変えないために残しているが、読み書きしない。共有本の削除はオーナーだけができる。
- 共有本はFunctionで、サブコレクション・写真・招待・所属インデックスを再試行可能なジョブで削除する。Firestoreの親ドキュメント削除だけでは子は削除されない。
- Wish単体は確認後に復元不可。ローカルDB更新と関連参照解除を一括処理し、ファイル清掃を行う。共有側は論理的に即時非表示とし物理削除完了まで追跡する。
- 個人本の端末紛失・アンインストール時の復元は初期版では保証しない。OSバックアップと独自エクスポート・移行の方針は別途決定する。

## 15. 通知・ウィジェット（後続）

期限と予定日の前日の通知は作成済み。`ReminderPlanner`（Domain）が予約する内容をWishから計算し、`LocalNotificationCenter`（Infrastructure）が予約する。`ReminderViewModel`はアプリに1つだけ作り、Wishの変更、設定の変更、アプリに戻ったときに予約し直す。予約は日付ごとに1つで、iPhoneの上限の64個まで近い日から入れる。設定はUserDefaultsに保存する。

個人通知はUNUserNotificationCenterを使用。Wish編集・達成・削除時に関連通知を再スケジュールする。OSの保留通知数制限を考慮し、近い予定から登録する。共有通知はFunctionからFCM/APNsへ送信し、本人操作を除外、ユーザー・本・種別の設定を確認する。端末トークンの更新・無効化を管理し、通知本文に機微なWish内容を載せるかはプライバシー設定で検討する。

WidgetKitにはApp Group内の最小限の読み取り専用スナップショットを渡す。WidgetからFirestoreへ直接アクセスする設計は初期採用しない。更新頻度はOSに依存する。ディープリンクは対象本・Wish・Bingoを解決し、アクセス権を再確認する。

## 16. エラー処理・性能・運用

- DomainErrorをvalidation / unauthorized / notFound / offline / conflict / storage / unknown等に分類し、UIに再試行可能なメッセージを表示する。
- 共有データの書き込みは操作IDを使って必要な処理を冪等にする。連打による重複作成を防ぐ。
- Instruments（Allocations、Time Profiler、SwiftUI関連計測）で画像メモリ・スクロール・ページめくりを検証する。
- 100件、1000件のWish、複数本・複数Bingoのテストデータを用意する。登録数に固定上限を設けない仕様でも読み込みは段階化する。
- Firebaseは開発・本番プロジェクトを分離する。EmulatorでRulesとFunctionsを検証してからデプロイする。
- Firestoreの読み取り数、Storage容量・転送量、Functions実行数を監視し、予算アラートを設定する。予算アラートは支出の強制停止ではない。共有版の運用料金は未試算。
- Crashlyticsは共有版以降の候補。導入時はプライバシー表示と収集項目を確認する。

## 17. テスト戦略

| レベル | 重点項目 |
|---|---|
| Domain unit | Bingo全サイズ・FREE・空欄・重複・複数ライン・取り消し、日付・閏年・月境界、進捗0件 |
| ViewModel | Swift TestingとモックClientで追加・達成・失敗・再試行・購読解除・画面遷移 |
| Persistence | in-memory SwiftData、再起動、関連削除、スキーマ移行 |
| Firebase integration | Emulatorで招待同時参加、10人上限、非メンバー拒否、オーナー限定操作、他人コメント編集拒否 |
| Photo | 大画像、5枚上限、アップロード失敗、代表写真削除、孤立ファイル清掃 |
| UI | 本作成→Wish追加→達成→Bingo/Calendar反映、タブ・付箋、Dynamic Type、VoiceOver |

CIではPRごとにビルド・単体テストを実行し、共有フェーズからRulesテストを追加する。実機で写真・アニメーション・通知を確認しTestFlightへ配布する。署名情報・サービスアカウント鍵はリポジトリにコミットしない。

## 18. 開発順序

| Phase | 実装内容 | 完了条件 |
|---|---|---|
| 0 基盤 | Xcode、MVVM、Domain、Client、SwiftData、DesignSystem、CI | テスト可能な構造で本を永続化できる |
| 1 個人本 | Home、作成、Wish CRUD、カテゴリ、達成、写真、ページ、本の削除 | オフラインで一冊の本を作り思い出を残せる |
| 2 Bingo/Calendar | BingoEngine、作成・詳細・横断一覧、CalendarEventBuilder、フィルター | 3タブが実データで整合する |
| 3 共有 | Firebase、認証、招待、Rules、同期、写真、権限・退出・削除 | 非メンバー拒否と複数端末同期を検証済み |
| 4 拡張 | Memories、Summary、検索強化、通知、画像共有、Widget等 | 機能単位で段階的に配布 |

個人版MVPはPhase 1〜2を推奨。共有を初回リリースに含める場合はPhase 3まで必要。未実装の操作・タブを有効なまま公開しない。検索・プロフィール等は必要な導線から順次実装する。

## 19. 技術選定の判断と未決定事項

| 項目 | 推奨案・残課題 |
|---|---|
| アーキテクチャ | MVVM（ユーザー決定） + Repository（設計案） |
| 最低OS | iOS 18で決定。Firebase導入時にSDKの互換性を確認 |
| 個人データ同期 | SwiftDataローカルのみ。iCloud同期は初期対象外 |
| 個人→共有 | 自動変換しない。明示的なコピー・移行の仕様を決める |
| 共有オフライン | 初期は限定的な閲覧、重要操作はオンライン必須の案 |
| 退出・譲渡・アカウント削除 | 過去投稿の扱いを含め共有版前に確定 |
| 招待 | 期限・コード長・再利用・取消・名前/ID検索の要否 |
| Wish達成取り消し | 個人本では思い出を残す案で実装（再達成日はその日の日付に決定） |
| バックアップ | エクスポート、端末移行、復元保証の範囲 |
| 費用 | Firebaseの利用量・料金・リージョンを実装前に確認 |
| UI | 本内TabBar、Memories/Summaryの導線、ダークモード |

本書は技術設計の初版であり、実装済みコード・動作検証・セキュリティ監査を示すものではない。仕様変更時はspec.mdと本書を同時に更新する。
