# 全体の構成

どの部品がどこで動き、何とつながるかの見取り図。なぜこの構成にしたかは [PRODUCT.md](PRODUCT.md) の「システム構成」、データの形は [data-model.md](data-model.md)、関数の一覧は [functions.md](functions.md)、守りは [security.md](security.md)。

## システム構成

```mermaid
flowchart LR
  subgraph Phone["スマートフォン"]
    App["Flutter のアプリ<br/>iOS・Android"]
    Cal["端末のカレンダー<br/>写真"]
  end

  subgraph Firebase["Firebase (odekake-techo・東京)"]
    Auth["Authentication<br/>ゲスト・Apple・Google"]
    AC["App Check"]
    FS[("Firestore")]
    ST[("Cloud Storage<br/>思い出の写真")]
    FN["Cloud Functions"]
    FCM["Cloud Messaging"]
    Hosting["Hosting<br/>ode-kake.com"]
  end

  subgraph GHA["GitHub Actions"]
    Crawler["crawler<br/>イベントの収集"]
    CI["check・deploy・release"]
  end

  Admin["管理画面 admin/<br/>運営の手元のブラウザ"]
  Sites["施設の公式サイト"]
  JMA["気象庁の天気予報"]
  Claude["Claude API"]
  Web["共有された URL のページ"]
  Maps["Google マップ"]
  Stores["App Store・Google Play"]

  Cal -. "予定のある日付だけ" .-> App
  App --> Auth
  App --> AC
  App --> FS
  App --> ST
  App -- "onCall" --> FN
  App --> Maps
  FN --> FS
  FN --> FCM
  FCM --> App
  FN -- "OGP を読む" --> Web
  Crawler -- "管理者の権限" --> FS
  Crawler --> Sites
  Crawler --> JMA
  Crawler -- "取り出し" --> Claude
  Admin -- "adminConsole だけ" --> FN
  Admin --> Auth
  CI --> Firebase
  CI --> Stores
```

- アプリがつなぐのは Firebase と Google マップだけ。外のサイトを読むのは Cloud Functions(共有された URL)と crawler(施設の公式サイト)に閉じ込める
- アプリから Firestore・Storage へは、セキュリティルールを通る。関数と crawler は管理者の権限で読み書きする(ルールを通らないので、関数の中で確かめる)
- 管理画面は、呼び出し可能な関数だけを呼び、Firestore を直接読み書きしない。運営かどうかは、Authentication のカスタムクレーム `admin` で決める([consoles.md](consoles.md))
- Hosting にはプライバシーポリシーとサポートのページ(`firebase/hosting/`)を置く。ストアに載せる URL は `https://ode-kake.com/`

## 主な流れ

### ペアになる(UC1)

```mermaid
sequenceDiagram
  actor A as 招待する人
  actor B as 招待された人
  participant App as アプリ
  participant FS as Firestore
  participant FN as joinPair
  A->>App: はじめる
  App->>FS: pairs/{pairId} を作る (members は自分だけ)<br/>invites/{code} も同じ書き込みで
  A-->>B: 招待コードを LINE で送る
  B->>App: コードを入れる
  App->>FN: joinPair { code, name }
  FN->>FS: コードを読み、members に加える<br/>使ったコードを消す (1 つのトランザクション)
  FN-->>App: { pairId }
  FS-->>A: ペアの変化
  Note over FS,A: notifyPairChanged が「相手が加わった」を送る
```

### 行きたい場所を保存する(UC2)

```mermaid
sequenceDiagram
  actor U as 保存する人
  participant App as アプリ (保存シート)
  participant FN as fetchPlacePreview
  participant Web as 共有された URL
  participant FS as Firestore
  participant N as notifyPlaceSaved
  actor P as 相手
  U->>App: Instagram などから共有
  App->>FN: { url }
  FN->>Web: ページを読む (内側のアドレスには行かない)
  FN-->>App: 名前・位置の候補
  U->>App: タグを付けて保存
  App->>FS: places に書く
  FS-->>N: できた
  N-->>P: 通知 (続けて保存したらまとめる)
```

### 週末の案から思い出まで(UC7)

```mermaid
sequenceDiagram
  participant Cron as Cloud Scheduler
  participant FN as Cloud Functions
  participant FS as Firestore
  actor A as ふたり
  participant App as アプリ
  Cron->>FN: 木曜 20 時 sendWeekendSuggestions
  FN->>FS: weekend.active のペアを読む
  FN->>FS: 空き日・行きたい場所・駅のまわりの店とイベント・天気を読む
  FN->>FS: suggestions/{土曜} を書く (status proposed)
  FN-->>A: 通知「今週末の案が届きました」
  A->>App: 12 週末の案を開く
  alt 別の案を見る
    App->>FN: skipSuggestion { weekId, reason }
    FN->>FS: 次の案に書き換える (5 回まで)
  else この案で行く
    App->>FN: acceptSuggestion { weekId }
    FN->>FS: plans に 3 か所の予定を作る<br/>案を accepted に (1 つのトランザクション)
  end
  Note over A,App: 当日の翌朝「思い出にする？」の通知<br/>(sendScheduledNotifications)
  A->>App: 08 思い出にする
  App->>FS: memories に書く (planId で予定とつなぐ)
```

### イベントを集めて案に使うまで

```mermaid
sequenceDiagram
  participant GHA as GitHub Actions
  participant C as crawler
  participant Site as 施設の公式サイト
  participant AI as Claude API
  participant FS as Firestore
  actor Op as 運営
  participant FN as 週末の案の関数
  GHA->>C: 毎日 3:17 daily
  C->>Site: 巡回 (robots.txt・1 秒に 1 回・内側のアドレスに行かない)
  alt 本文が前と同じ
    C->>FS: lastSeenAt だけ進める
  else 変わった
    C->>AI: イベントを取り出す (JSON-LD があれば使わない)
    C->>FS: events を確認待ちで足す・書き換える
  end
  Op->>FS: 管理画面で確かめて公開する
  GHA->>C: 木曜 15:07 verify-thursday
  C->>Site: 次の週末の公開済みを取り直す
  C->>FS: 中止・会期の変更を書く。天気も書く
  FN->>FS: 木曜 20 時、案に使ってよいイベントだけを読む
  GHA->>C: 土日 6:07 verify-weekend
  C->>Site: その日の決めた案に入っているイベントを取り直す
```

## 置き場所(ディレクトリ)

| 場所 | 中身 |
| --- | --- |
| `app/` | Flutter のアプリ。`lib/domain`(計算と形)・`lib/data`(保存先と Firebase)・`lib/state`(Riverpod)・`lib/ui`(画面)・`lib/l10n`(文言)。テストは `test/`(ユニット)と `integration_test/`(結合・スモーク・画面ツアー)。置き場所の決まりは下の「アプリの中の置き場所」 |
| `app/ios`・`app/android` | 各 OS の設定と、共有シートの受け口。ストアの掲載文は `fastlane/metadata/` |
| `firebase/` | `firebase.json`・ルール(`firestore.rules`・`storage.rules`)・索引・Hosting のページ(`hosting/`)。ルールのテストは `tests/` |
| `firebase/functions/` | Cloud Functions(TypeScript)。入口は `src/index.ts`、週末の案は `src/suggestion/`、管理画面の関数は `src/consoles/` |
| `crawler/` | イベントの収集(TypeScript を Node 26 でそのまま動かす)。巡回先の候補は `sources/`、駅は `stations/` |
| `admin/` | 運営の管理画面(Vite・React・TypeScript)。呼ぶのは `adminConsole` だけ([consoles.md](consoles.md)) |
| `docs/` | 設計の文書。一覧は [README.md](README.md) |
| `.github/workflows/` | CI・デプロイ・リリース・収集の定期実行・Claude の自動化([release-flow.md](release-flow.md)) |
| `.claude/` | Claude Code の設定とスキル(PR のレビュー・Issue の実装・リリース) |

## ワークフロー

| ワークフロー | きっかけ | 中身 |
| --- | --- | --- |
| `pr.yml` | PR を作る・更新する | `check.yml`(アプリ・バックエンド・crawler・管理画面のテスト)と Claude のレビュー・直し。main 向けはエミュレーターでの e2e も。dev 向けは、通って人が Approve していれば squash でマージする |
| `check.yml` | ほかのワークフローから | flutter analyze・テスト、ルールと Functions のテスト、crawler の型とテスト、管理画面の型・テスト・ビルド |
| `merge.yml` | 人が Approve した | チェックと Claude のレビューが通っていれば、dev 向けの PR を squash でマージする |
| `deploy-backend.yml` | main への push(`firebase/` が変わったとき) | ルール・索引・Functions・Hosting をデプロイする |
| `release.yml` | main への push | 両 OS をビルドしてテスト配信し、タグを付ける |
| `promote.yml` | 手で動かす | テスト配信の版を審査・本番に出す |
| `sync-dev.yml` | main への push | main に入った変更を dev に戻す |
| `crawl-events.yml` | 毎日・木曜・土日(cron) | イベントの収集([event-collection.md](event-collection.md)) |
| `claude.yml`・`implement.yml` | PR・Issue のコメントの `@claude` | PR で Claude に頼む・Issue を実装して PR を作る |

## アプリの中の置き場所

画面のファイルに、ほかの画面も使う部品や処理を置かない(使う側が、その画面のファイルを import することになり、画面どうしが循環する)。2026-12-03 に整理した。

| 置くもの | 置き場所 | 例 |
| --- | --- | --- |
| 何を出すかの判断(表示の条件・並べ方)。言語を知らない | `lib/domain` | ホームに出すもの(`home_view.dart`)、場所の次の予定と行った日(`placeVisits`) |
| それをアプリのデータと端末の記録から作るプロバイダー | `lib/state` | `homeViewProvider`・`placeVisitsProvider`(一覧・詳細・選ぶ一覧・ホームが同じ結果を使う) |
| 端末の機能の入口(写真を選ぶ・共有シートなど)。テストで差し替える | `lib/data` | `photoPickerProvider`・`shareFilesProvider` |
| いくつかの画面で使う見た目の部品。状態や画面遷移は持たず、引数とコールバックで受け取る | `lib/ui` の独立したファイル | `PlaceRow`・`PickField`・`FormSaveButton`・`SettingsRow`・`ConsequenceCard` |
| 下部タブへの頼み(タブの切り替え・カレンダーでその日を開く) | `lib/state/home_navigation.dart` | タブの中の画面は `HomeShell` を直接たどらない |


## アプリが読む範囲

アプリは、開いているあいだ、ペアの行きたい場所・予定・思い出・記念日などを全部購読する(`FirestoreAppRepository.watch`)。期間やページで区切らないのは、「行った」の判定・検索・書き出し・地図が、ペアの全部の履歴を使うため。ペアごとのデータで、何年使っても数百〜数千件にとどまる見込み。

- 届くたびに全部をモデルに直さない。変わった文書(`docChanges`)だけを読み直し、ほかは前のモデルを使い回す(2026-12-03)。変わらなかったコレクションの一覧は同じものなので、ID の表(`placeById` など)や、場所の行った日(`placeVisitsProvider`)も作り直さない
- 件数が増えて、起動の時間やメモリが目立つようになったら、思い出の一覧のページ分け・カレンダーの月ごとの読み込みと、「行った」の判定を集計した値に置き換えることを考える(先に計る)
