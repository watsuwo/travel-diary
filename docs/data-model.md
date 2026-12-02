# データの設計(Firestore・Storage)

保存するデータの形と、だれが読み書きするかの一覧。正はコード(`firebase/firestore.rules`・`firebase/storage.rules`・`firebase/firestore.indexes.json`・`app/lib/domain/models.dart`・`firebase/functions/src/`・`crawler/src/db.ts`)で、このページはその見取り図。ルールや項目を変えたら、ここも直す。守りの理由は [security.md](security.md)、全体の構成は [architecture.md](architecture.md)。

データは 3 つに分かれる。

| まとまり | 中身 | 書く | 読む |
| --- | --- | --- | --- |
| ふたりのデータ | ペアと、その下の行きたい場所・予定・思い出など | アプリ(ルールで形を確かめる)。一部は関数だけ | そのペアの 2 人だけ |
| 人のデータ | 入っているペア・通知の設定・通知の端末 | アプリ(本人)と関数 | 本人だけ |
| 週末の案の材料 | 駅・店・イベント・天気と、収集の記録 | crawler と関数だけ(管理者の権限) | 関数。駅だけはログインした人も |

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
  pairs ||--o{ busy : "予定ありの日 (人ごと)"
  pairs ||--o{ answers : "質問の答え"
  pairs ||--o{ questions : "だれが答えたか"
  pairs ||--o{ suggestions : "週末の案 (週ごと)"
  plans }o--o{ places : "placeIds"
  memories |o--o| plans : "planId"
  memories }o--o{ places : "placeIds"
  suggestions |o--o| plans : "この案で行く"
  pairs }o--o| stations : "weekend.stationId"
  eventSources }o--|| spots : "spotId (会場)"
  eventSources ||--o{ sourcePages : "巡回したページ"
  sourcePages ||--o{ events : "pageId"
  events }o--|| spots : "spotId"
  suggestions }o--o{ events : "stops[].eventId"
  suggestions }o--o{ spots : "stops[].spotId"
```

## パスの木

```text
users/{uid}                              本人の情報 { pairId, notifications }
├─ devices/{fid}                         通知を受け取る端末
├─ notifyState/placeSaved                相手の保存をまとめている状態 (関数だけ)
└─ notifyQueue/{種類}                    夜のあいだにためた通知 (関数だけ)
pairs/{pairId}                           ペア (英小文字と数字 20 文字)
├─ places/{placeId}                      行きたい場所
├─ plans/{planId}                        予定 (案から作ったものは ID が決まった形)
├─ memories/{memoryId}                   思い出
├─ specialDays/{dayId}                   記念日・誕生日
├─ busy/{uid}                            端末カレンダーの「予定あり」の日
├─ answers/{questionId}_{uid}            答え合わせの質問の答え
├─ questions/{questionId}                だれがいつ答えたか
└─ suggestions/{土曜の日付}              週末の案 (週に 1 つ)
invites/{code}                           招待コード → ペア
rateLimits/{uid_… か ip_…}               呼べる回数の記録 (関数だけ)
stations/{stationId}                     駅
spots/{spotId}                           店・施設
events/{eventId}                         イベント
weather/{regionId}_{日付}                天気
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
| `pairs/{pairId}` | 2 人 | 作る(自分だけのペア)・呼び名・付き合った日・解除・招待コードの発行し直し | 加える(`members`)・`weekend` を書く・消す | — |
| `places`・`plans`・`memories`・`specialDays` | 2 人 | 2 人(解除したあとは書けない) | 読む・`plans` の案の項目を書く・消す | — |
| `busy/{uid}` | 2 人 | 本人の分だけ | 読む・消す | — |
| `answers` | 自分の答えと、自分も答えた質問の相手の答え | 自分の答えを作るだけ | 消す | — |
| `questions` | 2 人 | 自分が答えたことだけ | 消す | — |
| `suggestions` | 2 人 | — | 読み書き | 読む(当日の取り直し) |
| `invites/{code}` | — | 作る・古いコードを消す | 読む・消す | — |
| `rateLimits` | — | — | 読み書き | — |
| `stations` | ログインした人 | — | 読む | 書く |
| `spots`・`events`・`weather` | — | — | 読む | 書く |
| `eventSources`・`sourcePages`・`crawlRuns` | — | — | 読む | 書く |

運営の管理画面([consoles.md](consoles.md))は、Firestore を直接読み書きせず、呼び出し可能な関数 `adminConsole` を通す。

## コレクションごとの項目

型の `日付` は `yyyy-MM-dd` の文字列、`時刻` は ISO 8601 の文字列か Firestore の時刻。「書く」の列の「アプリ」はルールで形を確かめている。

### users/{uid}

| 項目 | 型 | 意味 | 書く |
| --- | --- | --- | --- |
| `pairId` | 文字列 | 入っているペア。自分が members にいるペアだけ書ける。関数はこれを信じず、`members` で探す | アプリ・`joinPair` |
| `notifications` | map | 通知の設定 `{ lang, timeZone, hideContent, categories: { 種類: bool } }` | アプリ |

`devices/{fid}`: `platform`(`ios`・`android`)・`updatedAt`。文書の ID は Firebase のインストール ID。1 人 10 台まで送る。

### pairs/{pairId}

| 項目 | 型 | 意味 | 書く |
| --- | --- | --- | --- |
| `members` | uid の並び | 1 人(相手を待っている)か 2 人 | 作るときアプリ(自分だけ)、加えるのは `joinPair` |
| `names` | map `uid → 呼び名` | 1〜40 文字。自分の分だけ変えられる | アプリ |
| `startedOn` | 日付(なくてもよい) | 付き合った日。はじめは入れず、設定であとから入れる。なければ付き合った日からの記念日は出さない・通知しない | アプリ |
| `inviteCode`・`inviteIssuedAt` | 文字列・時刻 | 招待コード(10 文字。2026-12-01 に 6 文字から増やした)と発行した時刻(サーバーの時刻) | アプリ(相手が加わる前だけ) |
| `unpairedAt`・`unpairedBy` | 時刻・uid | 解除した時刻(サーバーの時刻)と人。解除したあとは何も変えられない | アプリ・`deleteAccount` |
| `weekend` | map | 週末の案の設定 `{ active, stationId, stationName, stationLat, stationLng(駅の位置。「駅から近い順」の並べ替えに使う。保存のとき駅の文書の lat・lng を写す。2026-12-02), genres: { uid: [過ごし方] }, updatedAt }` | 関数だけ |

### ペアの下

| コレクション | 項目 | メモ |
| --- | --- | --- |
| `places` | `name`・`tag`(`food`・`shop`・`sightseeing`・`nature`・`trip` か null。任意で、ない・null はタグなし。2026-12-02 に「その他」(`other`)はやめた)・`addedBy`・`createdAt`・`updatedAt`・`url`・`address`・`lat`・`lng`・`area`(`{ prefecture, city }` か null。位置の都道府県・市区町村で、地域で絞り込むため。端末の住所検索で出して入れる。ルールは、null か、`prefecture` 1〜20 文字と `city` 0〜40 文字だけの map。2026-12-02) | 行きたい場所の `memo`・`hearts` は、使わなくなったので 2026-12-02 にデータからも消した |
| `plans` | `title`・`date`・`startTime`(開始時刻 `HH:mm`。なくてもよい)・`createdBy`・`createdAt`・`updatedAt`・`placeIds`(行く場所の並び、30 まで)・`address`。案から作った予定は `stops`・`lat`・`lng`・`suggestionId` も(作るのも関数。`createdAt`・`updatedAt` は関数が `FieldValue.serverTimestamp()` で書く) | 案の項目は関数だけが書く(アプリは消すだけできる)。予定の `memo`・前の形の `placeId` は 2026-12-02 に消した |
| `memories` | `title`・`date`・`createdBy`・`createdAt`・`updatedAt`・`planId`・`placeIds`(行った場所の並び、30 まで)・`photos`(Storage のパスの並び、100 まで) | 前の形の `placeId`・ひとこと日記の `note` は 2026-12-02 に消した |
| `specialDays` | `kind`(`birthday`・`other`)・`title`・`date`・`createdBy`・`createdAt`・`updatedAt`・`yearly` | 毎年の日と「◯周年」は表示のときに計算する |
| `busy/{uid}` | `days`(日付の並び、400 まで)・`updatedAt` | 予定の名前・時刻は送らない |
| `answers/{questionId}_{uid}` | `questionId`・`uid`・`text`(200 文字まで)・`answeredAt` | 書き直せない・消せない |
| `questions/{questionId}` | `answeredOn`(`uid → 日付`) | 自分の答えと同じ書き込みでだけ |
| `suggestions/{土曜}` | 下の表 | |

`places`・`plans`・`memories`・`specialDays` の **`createdAt`・`updatedAt`**(2026-12-02): どちらもサーバーの時刻(Firestore の Timestamp)。作るときは両方、直すときは `updatedAt` だけを `FieldValue.serverTimestamp()` で書く。ルールは、作るときは `createdAt == request.time && updatedAt == request.time`、直すときは `createdAt` を変えさせず `updatedAt == request.time` を求める(端末の時刻をずらして並び順を入れ替えられないように)。アプリは DateTime で持ち、書いた直後でサーバーの時刻が決まるまで(null)は端末の時刻(いま)で読む。端末だけに保存する版は ISO 8601 の文字列。使い道は同じ日の並び順で、思い出は `createdAt` の新しい順、予定は日付・開始時刻のあと `createdAt` の古い順(並べ替えはアプリでする)。答え(`answers`)の `answeredAt` は変えていない。

予定の `stops` の 1 つ: `startsAt`(`HH:mm`)・`name`・`note`・`walkMinutes`・`isMain`・`lat`・`lng`・`placeId`。案から作った予定の ID は、ペアと週から決める(`suggestionPlanId`。二重に押しても 1 つ)。

### pairs/{pairId}/suggestions/{土曜}(週末の案)

| 項目 | 型 | 意味 |
| --- | --- | --- |
| `date` | 日付 | 出かける日(土曜か日曜) |
| `title`・`reasons`・`budgetText`・`weatherSummary` | 文字列ほか | 案のタイトル・なぜ今・予算・天気 |
| `stops` | 並び | 3 か所。`position`・`startsAt`・`name`・`note`・`walkMinutes`・`isMain`・`lat`・`lng`・`placeId`・`spotId`・`eventId` |
| `status` | `proposed`・`accepted` | 出した・この案で行くにした |
| `skipCount`・`lastSkipReason` | 数・文字列 | 別の案を見た回数(1 週に 5 回まで)と最後の理由(`far`・`notInMood`・`beenThere`) |
| `shownIds` | 文字列の並び | この週に出した場所(`event:`・`place:`・`spot:` の付いた ID。別の案で同じものを出さない) |
| `acceptedBy`・`acceptedAt`・`updatedAt` | uid・時刻 | |

### 週末の案の材料と収集の記録

| コレクション | 主な項目 | 書く |
| --- | --- | --- |
| `stations` | `name`・`kana`(ひらがな)・`regionId`・`lat`・`lng` | crawler(`import:stations`) |
| `spots` | `regionId`・`source`(`curated`)・`name`・`genre`・`lat`・`lng`・`area`・`isTrending` | crawler(`seed:sources`) |
| `events` | `status`(`pending`・`published`・`rejected`)・`regionId`・`title`・`genre`・`startsOn`・`endsOn`・`closedDates`・`hoursText`・`priceText`・`priceYen`・`requiresReservation`・`ticketUrl`・`sourceId`・`sourceUrl`・`pageId`・`pageItemKey`・`spotId`・`venueName`・`lat`・`lng`・`area`・`dedupeKey`・`extracted`(取り出しの結果と根拠の原文)・`lastSeenAt`・`lastVerifiedAt`・`cancelledAt`・`reviewedAt` | crawler。公開は運営 |
| `weather/{regionId}_{日付}` | `summary`・`precipitationProbability`・`source`(`気象庁`)・`fetchedAt` | crawler(木曜) |
| `eventSources` | `regionId`・`name`・`url`・`spotId`・`detailLinkSelector`・`autoPublish`・`isActive`・`termsCheckedOn`・`consecutiveFailures`・`lastEventCount`・`lastCrawledAt`・`lastSuccessAt` | crawler。有効にするのは運営 |
| `sourcePages` | `sourceId`・`url`・`contentHash`・`httpStatus`・`lastListedAt`・`lastFetchedAt`・`lastChangedAt` | crawler |
| `meta/notificationZones` | `zones`(通知の設定を書いた人の時間帯の一覧) | `trackNotificationZone`。毎時の通知が、いま 9 時・20 時の時間帯を選ぶのに使う。アプリは読み書きできない |
| `crawlRuns` | `kind`(`daily`・`verify`)・`startedAt`・`finishedAt`・`pagesFetched`・`pagesChanged`・`eventsExtracted`・`failures`・`errors` | crawler |

イベントの項目は、odekake の列名(snake_case)を `crawler/src/db.ts` の `toDoc` で camelCase に置き換えたもの。くわしくは [event-collection.md](event-collection.md)。

## 索引(`firebase/firestore.indexes.json`)

1 つの項目だけで絞る問い合わせは、Firestore が自動で作る索引で足りる。2 つ以上の項目で絞るものだけを書く。

検索に使わない大きな項目は、自動の索引から外す(`fieldOverrides`。書き込みと保存の量を減らす): `events.extracted`(取り出しの結果と根拠の原文)・`crawlRuns.errors`。

| コレクション | 範囲 | 項目 | 使うところ |
| --- | --- | --- | --- |
| `events` | コレクション | `status` ↑・`startsOn` ↑ | 木曜の取り直しで、次の週末に開く公開済みのイベントを探す(`publishedEventsBetween`) |
| `events` | コレクション | `regionId` ↑・`status` ↑・`endsOn` ↑ | 週末の案の材料。地域の公開済みで、その週末より前に終わっていないもの(`loadMaterials`。終わったイベントは残るので、読まないように) |
| `events` | コレクション | `status` ↑・`endsOn` ↑ | 管理画面のイベントの一覧。状態で絞り、終わりが近い順に 100 件ずつ読む(`eventsPage`) |
| `suggestions` | コレクショングループ | `status` ↑・`date` ↑ | 土日の取り直しで、その日のこの案で行くにした案を探す(`eventsInConfirmedPlans`) |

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
| `busy/{uid}` | 端末カレンダーの読み取りを止めたとき | アプリ |
| 収集の記録・イベント | まだ消していない(終わったイベントも残る) | — |
