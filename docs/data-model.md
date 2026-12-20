# データの設計(Firestore・Storage)

保存するデータの形と、だれが読み書きするかの一覧。正はコード(`firebase/firestore.rules`・`firebase/storage.rules`・`firebase/firestore.indexes.json`・`app/lib/domain/models.dart`・`firebase/functions/src/`・`crawler/src/db.ts`)で、このページはその見取り図。ルールや項目を変えたら、ここも直す。守りの理由は [security.md](security.md)、全体の構成は [architecture.md](architecture.md)。

データは 3 つに分かれる。

| まとまり | 中身 | 書く | 読む |
| --- | --- | --- | --- |
| ふたりのデータ | ペアと、その下の行きたい場所・予定・思い出など | アプリ(ルールで形を確かめる)。一部は関数だけ | そのペアの 2 人だけ |
| 人のデータ | 入っているペア・通知の設定・通知の端末 | アプリ(本人)と関数 | 本人だけ |
| イベント | 店・イベントと収集の記録、都道府県ごとの一覧 | crawler と関数だけ(管理者の権限) | 関数。都道府県ごとの一覧(`eventFeeds`)だけはログインした人も |

## 全体の図

```mermaid
erDiagram
  users ||--o{ devices : "通知の端末"
  users ||--o{ notifyState : "通知のまとめ"
  users ||--o{ notifyQueue : "夜にためた通知"
  users }o--|| pairs : "pairId"
  invites }o--|| pairs : "招待コードの索引"
  pairs ||--o{ places : "行きたい場所"
  pairs ||--o{ plans : "予定"
  pairs ||--o{ memories : "思い出"
  pairs ||--o{ specialDays : "記念日・誕生日"
  pairs ||--o{ busy : "予定ありの日 (やめた。消す前)"
  pairs ||--o{ answers : "質問の答え"
  pairs ||--o{ questions : "だれが答えたか"
  plans }o--o{ places : "placeIds"
  memories |o--o| plans : "planId"
  memories }o--o{ places : "placeIds"
  pairs }o--o| eventFeeds : "eventRegion"
  places }o--o| events : "eventId (イベントから入れた場所)"
  eventSources }o--|| spots : "spotId (会場)"
  eventSources ||--o{ sourcePages : "巡回したページ"
  sourcePages ||--o{ events : "pageId"
  events }o--|| spots : "spotId"
  eventFeeds }o--o{ events : "events[].id (公開してよい項目の写し)"
```

## パスの木

```text
users/{uid}                              本人の情報 { pairId, notifications }
├─ devices/{fid}                         通知を受け取る端末
├─ notifyState/{placeSaved,planAdded}    相手の保存・予定をまとめている状態 (関数だけ)
└─ notifyQueue/{種類}                    夜のあいだにためた通知 (関数だけ)
pairs/{pairId}                           ペア (英小文字と数字 20 文字)
├─ places/{placeId}                      行きたい場所
├─ plans/{planId}                        予定
├─ memories/{memoryId}                   思い出
├─ specialDays/{dayId}                   記念日・誕生日
├─ busy/{uid}                            端末カレンダーの「予定あり」の日 (2026-12-16 にやめた。下の「やめた busy」)
├─ answers/{questionId}_{uid}            今日の質問の答え
└─ questions/{questionId}                だれがいつ答えたか
invites/{code}                           招待コード → ペア
rateLimits/{uid_… か ip_…}               呼べる回数の記録 (関数だけ)
eventFeeds/{regionId}                    都道府県ごとのイベントの一覧 (関数が作る)
spots/{spotId}                           店・施設
events/{eventId}                         イベント
eventSources/{sourceId}                  巡回先
sourcePages/{pageId}                     巡回したページ
crawlRuns/{runId}                        巡回の記録
```

## だれが読み書きできるか

アプリはセキュリティルールを通る。関数と crawler は管理者の権限(ルールを通らない)。`—` はできない。

| コレクション | アプリ: 読む | アプリ: 書く | 関数 | crawler |
| --- | --- | --- | --- | --- |
| `users/{uid}` | 本人 | 本人(`pairId`・`notifications` だけ) | 読む・`pairId` を書く・消す | — |
| `users/{uid}/devices` | 本人 | 本人 | 読む・古い端末を消す | — |
| `users/{uid}/notifyState`・`notifyQueue` | — | — | 読み書き | — |
| `pairs/{pairId}` | 2 人 | 作る(自分だけのペア)・呼び名・付き合った日・解除・招待コードの発行し直し | 加える(`members`)・読む(`eventRegion` で探す)・消す | — |
| `places`・`plans`・`memories`・`specialDays` | 2 人 | 2 人(解除したあとは書けない) | 読む・消す | — |
| `busy/{uid}` (やめた) | 2 人 | 本人の分だけ (1.23.0 までのアプリだけが書く) | 読む・消す | — |
| `answers` | 自分の答えと、自分も答えた質問の相手の答え | 自分の答えを作るだけ | 消す | — |
| `questions` | 2 人 | 自分が答えたことだけ | 消す | — |
| `invites/{code}` | — | 作る・古いコードを消す | 読む・消す | — |
| `rateLimits` | — | — | 読み書き | — |
| `eventFeeds` | ログインした人 | — | 書く(`buildEventFeeds`) | — |
| `spots`・`events` | — | — | 読む | 書く |
| `eventSources`・`sourcePages`・`crawlRuns` | — | — | 読む | 書く |

運営の管理画面([consoles.md](consoles.md))は、Firestore を直接読み書きせず、呼び出し可能な関数 `adminConsole` を通す。

## コレクションごとの項目

型の `日付` は `yyyy-MM-dd` の文字列、`時刻` は ISO 8601 の文字列か Firestore の時刻。「書く」の列の「アプリ」はルールで形を確かめている。

### users/{uid}

| 項目 | 型 | 意味 | 書く |
| --- | --- | --- | --- |
| `pairId` | 文字列 | 入っているペア。自分が members にいるペアだけ書ける。関数はこれを信じず、`members` で探す | アプリ・`joinPair` |
| `notifications` | map | 通知の設定 `{ lang, timeZone, hideContent, categories: { 種類: bool } }`。「通知を受け取る」をオフにして、ほかに登録した端末がなければ消す | アプリ |

`devices/{fid}`: `platform`(`ios`・`android`)・`updatedAt`。文書の ID は Firebase のインストール ID。1 人 10 台まで送る。

### pairs/{pairId}

| 項目 | 型 | 意味 | 書く |
| --- | --- | --- | --- |
| `members` | uid の並び | 1 人(相手を待っている)か 2 人 | 作るときアプリ(自分だけ)、加えるのは `joinPair` |
| `names` | map `uid → 呼び名` | 1〜40 文字。自分の分だけ変えられる | アプリ |
| `startedOn` | 日付(なくてもよい) | 付き合った日。はじめは入れず、設定であとから入れる。なければ付き合った日からの記念日は出さない・通知しない | アプリ |
| `inviteCode`・`inviteIssuedAt` | 文字列・時刻 | 招待コード(10 文字。2026-12-01 に 6 文字から増やした)と発行した時刻(サーバーの時刻) | アプリ(相手が加わる前だけ) |
| `unpairedAt`・`unpairedBy` | 時刻・uid | 解除した時刻(サーバーの時刻)と人。解除したあとは何も変えられない | アプリ・`deleteAccount` |
| `eventRegion` | 文字列(なくてもよい) | イベントを受け取る都道府県(`eventFeeds` の ID。`tokyo` など)。ペアで 1 つ。ないときは受け取らない。ルールは、消すか、`eventFeeds/{eventRegion}` があるものだけ(相手が加わる前も書ける)。2026-12-10 に週末の案の設定 `weekend` から替えた | アプリ |

### ペアの下

| コレクション | 項目 | メモ |
| --- | --- | --- |
| `places` | `name`・`tag`(`food`・`shop`・`sightseeing`・`nature`・`trip` か null。任意で、ない・null はタグなし。2026-12-02 に「その他」(`other`)はやめた)・`addedBy`・`createdAt`・`updatedAt`・`url`・`address`・`lat`・`lng`・`area`(`{ prefecture, city }` か null。位置の都道府県・市区町村で、地域で絞り込むため。端末の住所検索で出して入れる。ルールは、null か、`prefecture` 1〜20 文字と `city` 0〜40 文字だけの map。2026-12-02)。イベントから入れた場所は `eventId`(1〜64 文字)と `startsOn`・`endsOn`(会期の始まり・終わりの日付)も(なくてもよい。2026-12-10、`startsOn` は 2026-12-11。3 か月先のイベントも入れられるので、「この日行く」の候補を始まりからにする) | 行きたい場所の `memo`・`hearts` は、使わなくなったので 2026-12-02 にデータからも消した |
| `plans` | `title`・`date`(初日)・`endDate`(最後の日。必ず書き、1 日の予定は `date` と同じ。`date` から 14 日目まで。2026-12-12)・`startTime`(開始時刻 `HH:mm`。なくてもよい)・`createdBy`・`createdAt`・`updatedAt`・`placeIds`(行く場所の並び、30 まで)・`address`・`skipped`(「行かなかった」。true だけを書き、取り消すときは消す。ふたりで共有し、行った日に数えず「思い出にする？」も聞かない。2026-12-16)・`owner`(個人の予定の持ち主の uid。ないものはふたりの予定。個人の予定も相手は読めるが、作る・直す・消すのは持ち主だけで、`placeIds` は空。ふたりの予定に戻すときは項目ごと消す。2026-12-17)・`memo`(メモ。1000 文字まで。なくてもよく、空にしたら項目ごと消す。2026-12-20) | 予定の `memo` は 2026-12-02 に消し(入れる画面がなかった)、2026-12-20 に入れる欄と合わせて戻した。前の形の `placeId` は 2026-12-02 に、週末の案の `stops`・`lat`・`lng`・`suggestionId` は 2026-12-10 に消した |
| `memories` | `title`・`date`・`endDate`(最後の日。1 日の思い出は `date` と同じ。`date` から 14 日目まで。2026-12-16 に足し、それまでの思い出には移行で `date` と同じ日を書いた。古い版のアプリは書かないので、ルールではまだなくてもよい)・`createdBy`・`createdAt`・`updatedAt`・`planId`・`placeIds`(行った場所の並び、30 まで)・`photos`(Storage のパスの並び、500 まで。2026-12-15 に 100 から増やした) | 前の形の `placeId`・ひとこと日記の `note` は 2026-12-02 に消した |
| `specialDays` | `kind`(`birthday`・`other`)・`title`・`date`・`createdBy`・`createdAt`・`updatedAt`・`yearly` | 毎年の日と「◯周年」は表示のときに計算する |
| `busy/{uid}` | `days`(日付の並び、400 まで)・`updatedAt` | 予定の名前・時刻は送らない。2026-12-16 にアプリから外した(下の「やめた busy」) |
| `answers/{questionId}_{uid}` | `questionId`・`uid`・`text`(200 文字まで)・`answeredAt` | 書き直せない・消せない |
| `questions/{questionId}` | `answeredOn`(`uid → 日付`) | 自分の答えと同じ書き込みでだけ |

`places`・`plans`・`memories`・`specialDays` の **`createdAt`・`updatedAt`**(2026-12-02): どちらもサーバーの時刻(Firestore の Timestamp)。作るときは両方、直すときは `updatedAt` だけを `FieldValue.serverTimestamp()` で書く。ルールは、作るときは `createdAt == request.time && updatedAt == request.time`、直すときは `createdAt` を変えさせず `updatedAt == request.time` を求める(端末の時刻をずらして並び順を入れ替えられないように)。アプリは DateTime で持ち、書いた直後でサーバーの時刻が決まるまで(null)は端末の時刻(いま)で読む。端末だけに保存する版は ISO 8601 の文字列。使い道は同じ日の並び順で、思い出は `createdAt` の新しい順、予定は日付・開始時刻のあと `createdAt` の古い順(並べ替えはアプリでする)。答え(`answers`)の `answeredAt` は変えていない。

### eventFeeds/{regionId}(都道府県ごとのイベントの一覧)

関数 `buildEventFeeds` が 1 時間ごとに作り直す。`events` のうち、公開済みで中止・収集元から消えていない(`usableEvent`)、今月から 3 か月(今月・来月・再来月の末日まで)のうちに開くものを、アプリに見せてよい項目だけ写す。始まりが近いもの(始まっているものは終わりが近いもの)から 600 件まで(1 つの文書は 1MiB まで。1 件は 1KB に届かない)。2026-12-11 に「今日から 2 週間・300 件」から延ばした

| 項目 | 型 | 意味 |
| --- | --- | --- |
| `regionId`・`name`・`nameEn` | 文字列 | 都道府県の ID と名前(`東京都`・`Tokyo`) |
| `updatedAt` | 時刻 | 作り直した時刻 |
| `events` | 並び | 1 件は `id`(`events` の ID)・`title`・`genre`・`venueName`・`area`・`startsOn`・`endsOn`・`closedDates`・`hoursText`・`priceText`・`requiresReservation`・`url`(チケットか収集元のページ。http・https だけ)・`lat`・`lng`・`addedOn`(一覧に初めて入った日。前の一覧から引き継ぐ。「新着」に使う) |

### イベントの材料と収集の記録

| コレクション | 主な項目 | 書く |
| --- | --- | --- |
| `spots` | `regionId`・`source`(`curated`)・`name`・`genre`・`lat`・`lng`・`area`・`isTrending` | crawler(`seed:sources`) |
| `events` | `status`(`pending`・`published`・`rejected`)・`regionId`・`title`・`genre`・`startsOn`・`endsOn`・`closedDates`・`hoursText`・`priceText`・`priceYen`・`requiresReservation`・`ticketUrl`・`sourceId`・`sourceUrl`・`pageId`・`pageItemKey`・`spotId`・`venueName`・`lat`・`lng`・`area`・`dedupeKey`・`extracted`(取り出しの結果と根拠の原文)・`lastSeenAt`・`lastVerifiedAt`・`cancelledAt`・`reviewedAt` | crawler。公開は運営 |
| `eventSources` | `regionId`・`name`・`url`・`spotId`・`detailLinkSelector`・`autoPublish`・`isActive`・`termsCheckedOn`・`consecutiveFailures`・`lastEventCount`・`lastCrawledAt`・`lastSuccessAt` | crawler。有効にするのは運営 |
| `sourcePages` | `sourceId`・`url`・`contentHash`・`httpStatus`・`lastListedAt`・`lastFetchedAt`・`lastChangedAt` | crawler |
| `meta/notificationZones` | `zones`(通知の設定を書いた人の時間帯の一覧) | `trackNotificationZone`。毎時の通知が、いま 9 時・20 時の時間帯を選ぶのに使う。アプリは読み書きできない |
| `crawlRuns` | `kind`(`daily`・`verify`)・`startedAt`・`finishedAt`・`pagesFetched`・`pagesChanged`・`eventsExtracted`・`failures`・`errors` | crawler |

駅(`stations`)と天気(`weather`)は、週末の案をやめたので 2026-12-10 になくした。

イベントの項目は、odekake の列名(snake_case)を `crawler/src/db.ts` の `toDoc` で camelCase に置き換えたもの。くわしくは [event-collection.md](event-collection.md)。

## 索引(`firebase/firestore.indexes.json`)

1 つの項目だけで絞る問い合わせは、Firestore が自動で作る索引で足りる。2 つ以上の項目で絞るものだけを書く。

検索に使わない大きな項目は、自動の索引から外す(`fieldOverrides`。書き込みと保存の量を減らす): `events.extracted`(取り出しの結果と根拠の原文)・`crawlRuns.errors`。

`places.createdAt` は、コレクショングループの索引も足す(`fieldOverrides`)。運営の数字(`weeklyMetrics`)が、すべてのペアの行きたい場所から、その週に入れたものを探すため。

| コレクション | 範囲 | 項目 | 使うところ |
| --- | --- | --- | --- |
| `events` | コレクション | `status` ↑・`startsOn` ↑ | 木曜の取り直しで、次の週末に開く公開済みのイベントを探す(`publishedEventsBetween`) |
| `events` | コレクション | `regionId` ↑・`status` ↑・`endsOn` ↑ | 都道府県の一覧を作るとき。公開済みで、今日より前に終わっていないもの(`rebuildFeeds`。終わったイベントは残るので、読まないように) |
| `events` | コレクション | `status` ↑・`endsOn` ↑ | 管理画面のイベントの一覧。状態で絞り、終わりが近い順に 100 件ずつ読む(`eventsPage`) |

## Storage

```text
pairs/{pairId}/memories/{memoryId}/{ファイル}   思い出の写真
```

- 読むのは、そのペアの 2 人だけ。上げられるのは、端末で暗号化した写真(`application/octet-stream`)で 10MB 未満。鍵は端末にだけ置き、Firestore・Storage には置かない([security.md](security.md) の「写真の暗号化」)
- 解除したペアには、上げることができない
- アプリからは消せない。思い出から外した写真・消した思い出の写真は `cleanUpMemoryPhotos` が消す(思い出の変更がサーバーに届いたあと)。ほかに消すのは `purgeUnpairedPairs`・`deleteAccount`
- ファイルの名前は写真ごとのランダムな ID(英数字 20 文字 + 小文字の拡張子)。2026-12-03 までは 1 から数えた番号で、ふたりが同時に足すと同じ名前で上書きし合えた。パスの形は `app/lib/data/photo_store.dart` の `storagePhotoPath`
- アプリは端末で縮小し、暗号化してから上げる。端末のフォルダには、もとの写真を置く
- 上げる写真は、上げる前に端末に記録する(アプリのフォルダの `photo_uploads.json`)。圏外・アプリを閉じた・鍵がないなどで上げられなかったものは、起動したとき・アプリに戻ったとき・鍵を入れたときに上げ直す。上がったもの、上がる前に思い出から外したものは記録から外す
- `memories.photos` は 500 枚まで(ルール。1 枚のパスは 70 バイトほどで、500 枚でも文書の上限 1MiB に遠い)。超える書き込みはまるごと断られるので、アプリは写真を選ぶところで残りの枚数までにする(`maxMemoryPhotos`。2026-12-15)
- `memories.photos` は、編集で足した・外した写真だけを書く(`arrayUnion`・`arrayRemove`)。並び全体を書き直すと、相手が同時に足した写真を消してしまうため

## データの寿命

```mermaid
flowchart LR
  A["ふたりで使っている"] -->|"どちらかが解除"| B["解除した<br/>読めるが書けない"]
  B -->|"30 日たつ<br/>purgeUnpairedPairs"| C["ペアの下と写真を<br/>すべて消す"]
  A -->|"アカウントを削除<br/>deleteAccount"| D["解除して<br/>自分の投稿をすぐ消す"]
  D -->|"30 日たつ"| C
```

| データ | いつ消すか | だれが |
| --- | --- | --- |
| ペアの下と写真 | 解除から 30 日後(そのあいだに、それぞれが自分の投稿を書き出せる) | `purgeUnpairedPairs`(毎日 4 時) |
| 自分の投稿・`users/{uid}`・Authentication のアカウント | アカウントの削除のすぐあと。相手の投稿は 30 日残す | `deleteAccount` |
| 相手を待っているだけのペア | アカウントの削除のすぐあと(写真・招待コードも) | `deleteAccount` |
| 古い招待コード | 発行し直したとき(同じ書き込み) | アプリ |
| 通知の端末 | 送れなくなった端末(トークンが無効)を見つけたとき | 通知の関数 |
| 夜にためた通知 | 朝に送ったとき | `flushNotificationQueue` |
| 呼べる回数の記録 | 窓が過ぎたら要らない(`expiresAt`)。消すのは Firestore の TTL の設定([security.md](security.md) の「利用者がすること」) | Firestore |
| `busy/{uid}` | 1.23.0 までのアプリで端末カレンダーの読み取りを止めたとき・アカウントを消したとき。残りは下の「やめた busy」の手順で消す | アプリ・`deleteAccount` |
| 収集の記録・イベント | まだ消していない(終わったイベントも残る) | — |

## やめた busy (2026-12-16)

端末カレンダーの「予定あり」の日 (`pairs/{pairId}/busy/{uid}`) は、1.23.0 の次の版でアプリから外した。新しいアプリは読みも書きもしない。

1.23.0 までのアプリは、ペアのデータといっしょに `busy` を購読している。ルールで読めなくすると、古いアプリはペアのデータ全体が読み込みのエラーになる。そのため、次の順で片づける。

1. 新しい版を出し、ふたりが更新する (ここまでは、ルールと `deleteAccount` の片づけを残す)
2. 本番の `busy` の文書を書き出してバックアップを取り、消す (本番への書き込みなので、実行の前に確かめる)
3. `firestore.rules` の `match /busy/{uid}` と、ペアの下で読めるコレクションの `busy`、`deleteAccount` の `busy` の片づけ、それぞれのテストを消し、この節も消す
