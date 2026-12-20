# Cloud Functions と状態の移り変わり

関数の一覧と、状態を持つもの(ペア・イベント)の移り変わりの図。正は `firebase/functions/src/`(デプロイするのは `index.ts` から export したものだけ)。守りのくわしい理由は [security.md](security.md) の「Cloud Functions」、データの形は [data-model.md](data-model.md)。

リージョンはすべて `asia-northeast1`(東京)。関数を足すときは、ログイン・メンバーかどうか・入力の形を確かめ、ここと security.md の一覧に足す。

## 一覧

```mermaid
flowchart LR
  subgraph App["アプリから呼ぶ (onCall・App Check)"]
    joinPair
    fetchPlacePreview
    deleteAccount
  end
  subgraph Trigger["Firestore の変化で動く"]
    notifyPlaceSaved
    notifyPlanAdded
    notifyMemoryAdded
    notifyPairChanged
    notifyQuestionAnswered
    cleanUpMemoryPhotos
    trackNotificationZone
  end
  subgraph Schedule["時刻で動く (Cloud Scheduler)"]
    flushNotificationQueue
    sendScheduledNotifications
    purgeUnpairedPairs
    buildEventFeeds
    sendWeekendEvents
  end
  App --> FS[("Firestore")]
  Trigger --> FCM["Cloud Messaging"]
  Trigger --> ST[("Storage")]
  Schedule --> FS
  Schedule --> FCM
```

### アプリから呼ぶ関数(onCall)

どれもログインが要り、`ENFORCE_APP_CHECK` が `true` なら App Check のトークンも求める(`src/appCheck.ts`)。ペアは `users/{uid}.pairId`(本人が書き換えられる)ではなく、`members` で探す。

| 関数 | 入力 | 返り値 | すること | 回数の上限 |
| --- | --- | --- | --- | --- |
| `joinPair` | `{ code, name }` | `{ pairId }` | 招待コードでペアに加わる(メンバー・呼び名・`users/{uid}.pairId`・使ったコードの削除を 1 つのトランザクションで) | コードが見つからない失敗を 1 人 1 時間 10 回・1 つの IP から 50 回 |
| `fetchPlacePreview` | `{ url }` | `{ title, siteName, location }` | 共有された URL のページを読み、場所の名前と位置の候補を返す(内側のアドレスには行かない) | 1 人 1 時間 60 回 |
| `deleteAccount` | なし | なし | 呼んだ本人のアカウントと投稿を消す(相手の投稿は 30 日残す) | — |

#### エラーのコード

失敗は `HttpsError` のコードで返す(アプリでは `FirebaseFunctionsException.code`)。どの関数も、ログインしていなければ `unauthenticated`、回数の上限を超えたら `resource-exhausted`(`src/limits.ts`)、思わぬ失敗は `internal`。それ以外は次のとおり。

| 関数 | コード | いつ | アプリでの扱い |
| --- | --- | --- | --- |
| `joinPair` | `invalid-argument` | コード・呼び名の形が違う(コードは 10 文字。区切りの「-」と空白は除いて読む。呼び名は 1〜40 文字) | 「招待コードが見つかりません」(`PairJoinError.notFound`) |
| | `not-found` | コードが見つからない・もう使われていない・解除されたペア | 同上 |
| | `permission-denied` | 招待コードの有効期限(24 時間)が切れている | 期限切れ(`expired`) |
| | `failed-precondition` | 相手のペアがもう 2 人そろっている | ペアがいっぱい(`pairFull`) |
| | `already-exists` | 自分がもう別のペアに入っている | もう別のペア(`alreadyPaired`) |
| | `resource-exhausted` | 見つからない失敗が 1 人 1 時間 10 回・1 つの IP から 50 回を超えた | 試しすぎ(`tooManyAttempts`) |
| `fetchPlacePreview` | `invalid-argument` | URL の形が違う(http・https 以外・ポートや ID・パスワード付き・長すぎる・内側のアドレス) | 「名前を読み取れませんでした。手で入力してください。」と出す |
| | `not-found` | ページが見つからない | 同上 |
| | `unavailable` | ページを読めなかった(時間切れ・大きすぎるなど) | 同上 |
| `deleteAccount` | (ほかにない) | 途中で失敗したら `internal`。やり直すと続きから進む | 「削除できませんでした」と出し、画面に残る |

アプリの読み替えは、`app/lib/data/firestore_app_repository.dart` の `pairJoinErrorFromCode`。コードを足す・変えるときは、ここと一緒に直す。

イベントの一覧を読むのと、ペアの都道府県(`eventRegion`)を選ぶのは、関数を通さずにアプリが Firestore を直接読み書きする(ルールで守る。`app/lib/data/firebase_event_service.dart`)。

### 運営の管理画面から呼ぶ関数(onCall)

App Check は求めない(Web の管理画面は登録していない)。運営は、カスタムクレーム `admin: true` と確かめ済みのメールアドレスで見分ける。中身は `{ action }` で選ぶ。一覧は [consoles.md](consoles.md) の「関数 adminConsole の中身」。

| 関数 | 入力 | 返り値 | すること | 回数の上限 |
| --- | --- | --- | --- | --- |
| `adminConsole` | `{ action, ... }` | action ごと | 確認待ち・イベントの検索と詳細・直して公開する・巡回先の編集と開始・停止・掲載の停止・巡回の記録・週ごとの数字 | 1 人 1 時間 600 回 |

エラーのコード: ログインしていなければ `unauthenticated`、運営のアカウントでなければ `permission-denied`、`action` や値の形が違えば `invalid-argument`、回数の上限を超えたら `resource-exhausted`。

### Firestore の変化で動く関数

外から直接は呼べない。通知の送り先はいつもそのペアの `members` から決める。決まりは `src/notify.ts` と [DESIGN.md](DESIGN.md) の「通知」。

| 関数 | きっかけ | すること |
| --- | --- | --- |
| `notifyPlaceSaved` | `places` ができた | 相手が行きたい場所を保存した(続けて保存したらまとめる) |
| `notifyPlanAdded` | `plans` ができた | 相手が予定を入れた(何日も続く予定は「12月27日(日)〜12月29日(火)」と初日から最後の日まで)。30 分のあいだの予定は `users/{uid}/notifyState/planAdded` で数え、1 つの通知を差し替える(予定の取り込みで何件も入れたとき)。個人の予定 (`owner` がある) は送らない(2026-12-17) |
| `notifyMemoryAdded` | `memories` ができた | 相手が思い出を残した |
| `notifyPairChanged` | `pairs/{pairId}` が変わった | 相手が加わった・ペアが解除された |
| `notifyQuestionAnswered` | `questions` が書かれた | 相手が答えた・ふたりの答えがそろった |
| `trackNotificationZone` | `users/{uid}` の通知の時間帯が変わった | その時間帯を `meta/notificationZones` に足す(毎時の通知が、その時刻の人だけを読むため) |
| `cleanUpMemoryPhotos` | `memories` が変わった・消えた | 思い出から外した写真・消した思い出の写真を Storage から消す(`src/memoryPhotos.ts`)。アプリは手元の写真だけを消す。思い出の変更がサーバーに届いてから消すので、変更が断られたときに、思い出が指したままの写真を消さない。消すのはその思い出の置き場所の下だけ。失敗したらやり直し(`retry`)、もう消えたものは飛ばす |

夜(各自の時間帯の 22 時〜8 時)の通知は `users/{uid}/notifyQueue` にためて、朝に送る。

### 時刻で動く関数

| 関数 | いつ | すること |
| --- | --- | --- |
| `flushNotificationQueue` | 毎時 | 朝になった人に、夜のあいだにためた通知を送る |
| `sendScheduledNotifications` | 毎時 | 各自の時間帯で 9 時・20 時になった人に、予定の前日(何日も続く予定は初日の前日)・翌朝(何日も続く予定は最後の日の翌朝)の「思い出にする？」・記念日・1 年前の今日・削除の予告を送る。予定の前日と「思い出にする？」は、ふたりの予定だけ(個人の予定は送らない。2026-12-17)。1 年前の通知は写真の有無によらず思い出の詳細を案内する。全部のペアは読まない: `meta/notificationZones` から、いま 9 時・20 時の時間帯を選び、その時間帯の人(`users` の `notifications.timeZone`)と、その人が入っているペアだけを読む |
| `purgeUnpairedPairs` | 毎日 4 時(東京) | 解除から 30 日たったペアの、ペアの下と写真を消す(1 回に 100 ペアまで) |
| `buildEventFeeds` | 毎時 30 分(東京) | 都道府県(`REGIONS`)ごとに、公開済みで使える(`usableEvent`)、今月から 3 か月のうちに開くイベントを、アプリに見せてよい項目だけ `eventFeeds/{regionId}` に書く。前の一覧から、一覧に初めて入った日(`addedOn`)を引き継ぐ。中身が変わらなければ書かない |
| `sendWeekendEvents` | 木曜 20 時(東京) | 都道府県ごとに、一覧のうち今週末(残りの土日)に開いているイベントを数え、1 件以上なら、その都道府県を選んだペア(解除したペアは除く)の人に「今週末のイベント」(`weekendEvents`)を送る。通知の設定でオフにした人には送らない |

時刻で動く関数は、時間の上限を 540 秒にし、ペア・人ごとに try で囲む(1 つの失敗で全員の分が止まらないように)。

### 関数の外で動くもの

| もの | どこで | すること |
| --- | --- | --- |
| イベントの収集(`crawler/`) | GitHub Actions(`crawl-events.yml`) | 毎週 1 回の巡回(木曜と土日の取り直しは手で動かすときだけ)。くわしくは [event-collection.md](event-collection.md) |
| 運営の管理画面(`admin/`、[consoles.md](consoles.md)) | 運営の手元のブラウザ | 呼び出し可能な関数 `adminConsole` だけを呼ぶ(運営かどうかは Authentication のカスタムクレーム `admin` で決める)。Firestore は直接読み書きしない |

## ペアの移り変わり

```mermaid
stateDiagram-v2
  [*] --> 相手を待っている: アプリがペアを作る
  相手を待っている --> 相手を待っている: 招待コードを発行し直す
  相手を待っている --> ふたり: joinPair
  相手を待っている --> [*]: deleteAccount ですぐ消す
  ふたり --> 解除した: どちらかが解除する・deleteAccount
  解除した --> [*]: 30 日後に purgeUnpairedPairs
```

解除したペアは、読めるが書けない(それぞれが自分の投稿を書き出せるように)。解除を取り消すことはできない。

## イベントの一覧とペアの都道府県

```mermaid
stateDiagram-v2
  state "受け取らない (eventRegion なし)" as Off
  state "都道府県を選んだ" as On
  [*] --> Off: ペアを作る
  Off --> On: アプリが eventRegion を書く<br/>(eventFeeds にある都道府県だけ)
  On --> On: 別の都道府県にする
  On --> Off: 受け取らない
  On --> [*]: ペアの解除 (変えられなくなる。木曜の通知も止まる)
```

一覧(`eventFeeds/{regionId}`)は状態を持たず、毎時まるごと作り直す。木曜 20 時の通知は、その時点の一覧で今週末に開いているものを数える。

## イベントの移り変わり

```mermaid
stateDiagram-v2
  [*] --> 確認待ち: crawler が見つける
  [*] --> 公開: autoPublish の巡回先
  確認待ち --> 公開: 運営が公式ページで確かめる
  確認待ち --> 外した: 運営が外す
  公開 --> 確認待ち: 巡回で会期・タイトル・料金などが変わった
  公開 --> 外した: 運営が外す・掲載を止める
```

| status | 意味 | 一覧に出すか |
| --- | --- | --- |
| `pending` | 確認待ち | 出さない |
| `published` | 公開 | 出す。ただし中止になっていない・今月から 3 か月のうちに開く・収集元の巡回が 15 日のうちに成功してその巡回で見つかった(運営が直接登録したものは収集元を問わない)、のすべてを満たすもの(`buildFeed`・`usableEvent`) |
| `rejected` | 外した | 出さない |

中止の告知(`cancelledAt`)は状態とは別に持つ。中止になったイベントは、公開のままでも一覧に出さない。一覧は毎時作り直すので、外した・中止にしたイベントは 1 時間のうちにアプリから消える(行きたいに入れた場所は残る)。
