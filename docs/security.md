# セキュリティ

アプリを開いて取り出せるものはすべて相手に知られている、という前提で守る。2026-11-26 に見直した。

## 想定する攻撃: App-to-Backend (A2B) 攻撃

NICT のサイバー攻撃分析チーム (LETTICE) が 2026-10-13 に注意を呼びかけた攻撃 ([報道発表](https://www.nict.go.jp/press/2026/10/13-1.html)・[注意喚起](https://cynex.nict.go.jp/library/261013-01.html))。

1. 公開されているアプリ (Android の APK・iOS の IPA) を取り出して、静的・動的に調べる
2. 中からサーバーの宛先・API の形・パラメーター・ログインのしかたを抜き出す
3. アプリを通さず、サーバーを直接呼ぶ (AI で自動化されていることが多い)。ふつうのログインが要る API も狙われる
4. ねらうのは SSRF・RCE・SQL インジェクション・IDOR/BOLA (ID を書き換えて、ほかの人のデータを読む・変える)

このアプリから取り出せるもの:

- Firebase の設定 (プロジェクト ID・API キー・Storage のバケット)
- Cloud Functions の名前と、渡す値の形 (`joinPair`・`fetchPlacePreview`・`deleteAccount`)
- Firestore と Storage のパス (`pairs/{pairId}/places/…`・`pairs/{pairId}/memories/…` など)
- Google マップの API キー

これを使えば、だれでも自分の Google・Apple のアカウントでログインして (アプリはゲストのログインを使わないが、Authentication で「匿名」を有効にしたままなら、匿名でも)、Firestore・Storage・Functions を直接呼べる。**アプリの画面で防いでいるだけのことは、守りにならない**。守りはすべてサーバー側 (セキュリティルールと Cloud Functions) に置く。アプリの難読化は主な守りにしない。

## どこで何を守っているか

### Firestore (`firebase/firestore.rules`)

コレクションの図と、アプリ・関数・crawler のだれが読み書きできるかの一覧は [data-model.md](data-model.md)。

| 守ること | 決まり | テスト (`firebase/tests/firestore.rules.test.ts`) |
| --- | --- | --- |
| ほかのペア・ほかの人のデータ (IDOR/BOLA) | ペアの下は、`pairs/{pairId}.members` に入っている 2 人だけが読み書きできる。`pairId` や uid を書き換えても、members に入っていなければ読めない。ペア・ユーザーの一覧や、ペアをまたぐ検索 (collectionGroup) はだれもできない | 「他の人のデータは見えない」 |
| `users/{uid}` (入っているペア・通知の設定・通知の端末) | 本人だけ。決まった項目 (`pairId`・`notifications`) だけ (`notifications` は消してもよい)。`pairId` に書けるのは自分が入っているペアだけ。通知のまとめの状態・ためた通知は本人も読めない | 「ユーザーの情報は本人だけ」「通知 (users/{uid} の下)」「users には決まった項目しか書けない」 |
| ペアのメンバー・招待コード | メンバーはアプリから変えられない (参加は `joinPair` だけ)。ペアは自分 1 人で、自分の呼び名だけを付けて作る。ペアの ID はアプリと同じ形 (英小文字と数字 20 文字) だけ (記号から始まる ID で、ID の順に読む定期の処理の先頭に並べられないように)。招待コードは、相手が加わる前に、新しい索引と同じ書き込みでだけ再発行できる。発行した時刻 (`inviteIssuedAt`) はサーバーの時刻だけ | 「ペアのメンバーと招待コードはアプリから変えられない」「ペアは自分だけが入った形でしか作れない」「相手が加わる前なら、招待コードを発行し直せる」「発行し直しは、決まった形でしか行えない」「相手が加わったあとや、解除したあとは、招待コードを発行し直せない」 |
| 相手へのなりすまし | 作った人 (`addedBy`・`createdBy`) は自分にしかできず、あとから変えられない。呼び名は自分の分だけ変えられる。答えは本人の分だけ、書き直せない。相手の答えは自分が答えたあとだけ読める。「予定あり」の日 (やめた。古い版のために残している) は本人の分だけ。個人の予定 (`plans` の `owner`) は持ち主の分だけ作れ、直す・消すのも持ち主だけ (相手の予定にしたり、相手の個人の予定を書き換えたりできない。2026-12-17) | 「ペアの中でのなりすまし・形の違う書き込み」「今日の質問」「予定あり」の日 (busy)」」「個人の予定 (owner) は相手も読めるが、作る・直す・消すのは持ち主だけ」 |
| 形の違う値・大きすぎる値 (使いすぎ) | 行きたい場所・予定・思い出・記念日は、決まった項目・型・長さ (名前 200 字、住所 300 字、タグは 5 つのどれかか、なし・null、地域 (`area`) は null か `prefecture` 1〜20 字・`city` 0〜40 字だけの map、写真 500 枚まで、予定の最後の日 (`endDate`) は初日と同じか後で 14 日目まで など) だけ。作った時刻・直した時刻 (`createdAt`・`updatedAt`) はサーバーの時刻 (`request.time`) だけで、作ったあとに `createdAt` は変えられない (端末の時刻をずらして、同じ日の並び順を入れ替えられないように。2026-12-02) | 「決まっていない項目・形の違う値・大きすぎる値は書けない」 |
| 解除したペア | 書き込みは止まる (読むのは書き出しのためにできる)。解除の時刻はサーバーの時刻だけ | 「ペアの解除」 |
| 招待コードの索引 (`invites/{code}`) | だれも読めず、一覧もできない。作れるのは自分のペアを指すものだけ。消せるのは作った人だけで、再発行してペアのコードでなくなった古いものだけ | 「招待コード (invites)」 |
| 呼べる回数の記録 (`rateLimits/{key}`) | アプリからは読めず、書けず、消せない (消して数え直させない) | 「呼べる回数の記録 (rateLimits) は…」 |
| イベントの一覧 (`eventFeeds/{regionId}`) | 書くのは Cloud Functions (`buildEventFeeds`) だけ。だれのものでもない公開の情報なので、ログインした人が読める。入れるのは公開済みで中止・収集元から消えていないイベントの、アプリに見せてよい項目だけ (取り出しの原文・収集元・運営の確認の記録は入れない)。公式ページの URL は http・https だけ | 「イベント (eventFeeds・ペアの都道府県・イベントから入れた行きたい場所)」 |
| ペアの都道府県 (`pairs/{pairId}.eventRegion`) | ペアの人が書ける (相手が加わる前も)。消すか、英小文字・数字・`-` の 32 文字までで、`eventFeeds` に一覧がある都道府県だけ (知らない値を書いて、木曜の通知の問い合わせや一覧の読み込みを散らかさないように)。解除したペアでは変えられない | 同上 |
| イベントから入れた行きたい場所 (`places` の `eventId`・`startsOn`・`endsOn`) | ほかの項目と同じく 2 人が書ける。`eventId` は 1〜64 文字の文字列、`startsOn`・`endsOn` は日付だけ (なくてもよい)。会期は表示と「この日行く」の範囲に使うだけで、守りには使わない | 同上 |
| イベントの材料 (`spots`・`events`) | 書くのはサーバーだけ。アプリからは読めない (運営の確認前のイベントや、取り出しの原文を見せない) | 同上 |
| やめた週末の案 (`suggestions`) | ルールから消したので、ペアの人も読み書きできない (2026-12-10) | 「やめた週末の案 (suggestions) は、ペアの人も読めない」 |
| 収集の記録 (`eventSources`・`sourcePages`・`crawlRuns`) | アプリからは読めず書けない (巡回先を有効にして、運営が規約を確かめていないサイトを巡回させたり、自動で公開させたりできないように)。書くのは `crawler/` が GitHub Actions からサービスアカウントで ([event-collection.md](event-collection.md)) | 「収集の記録 (巡回先・巡回したページ・巡回の記録) は…」 |

ペアの下で読めるのは、アプリが使うコレクション (places・plans・memories・specialDays・busy (やめた。[data-model.md](data-model.md) の「やめた busy」まで残す)、答えと質問は専用の規則) だけで、書けるのはコレクションごとの規則があるものだけ。ルールにないコレクション (やめた「この日どう？」の `proposals`・週末の案の `suggestions` など) は、ペアの人でも読み書きできない。

### 写真の暗号化 (2026-12-03)

写真は、端末で暗号化してから Storage に上げる。**鍵はふたりの端末にだけあり、運営 (Firebase コンソール・管理者の鍵) にも写真は見えない**。

| 決まり | 中身 |
| --- | --- |
| 暗号 | AES-128-GCM。写真ごとに、「写真の鍵」(25 文字、約 124 ビット) と、その写真だけの salt (16 バイト) から HKDF-SHA256 で鍵を作る (age と同じ考え方。1 つの鍵で暗号化する回数の上限を気にしなくてよく、nonce が重なっても別の鍵になる)。保存先のパスを認証つきデータに入れるので、暗号化した写真を別のパスに置き換えても開けない (`app/lib/data/photo_cipher.dart`)。形は `ODK1` + salt 16 バイト + nonce 12 バイト + 暗号文 + タグ 16 バイト |
| 鍵の置き場所 | ペアを作る人の端末が作る。iPhone はキーチェーン (iCloud キーチェーンで同期)、Android は Keystore。**Firestore・Storage・Functions のどこにも置かない**。ペアの文書にも入れない (`app/lib/data/photo_key_store.dart`) |
| 鍵の渡し方 | 招待のメッセージに、招待コード (10 文字。サーバーが見る) に続けて写真の鍵 (25 文字) を入れる。受ける人は全部を貼り付け、サーバーには前の 10 文字だけを送る (`app/lib/domain/photo_key.dart`) |
| 鍵をなくしたとき | 相手の端末か、設定の「写真の鍵」の画面にある鍵から戻す。iPhone は同じ Apple ID の端末へ iCloud キーチェーンで戻る。ふたりとも失うと開けない |
| 暗号化しないもの | 題名・場所の名前・日付などの文字。通知や運営の数字がサーバーで使うため。写真の中身だけを守る |
| 鍵がないとき | もとの写真はアップしない (自分の端末には残る)。相手の写真は開けず、鍵の絵を出す |

写真の中身をサーバーで使う機能 (思い出ムービーの自動生成など) は、このままでは作れない。作るなら、端末で作るか、使う人に断ってから、その写真だけを別に扱う。

### Storage (`firebase/storage.rules`)

- 写真は `pairs/{pairId}/` の下に置き、そのペアの 2 人だけが読み書きできる (Firestore の members を見る)
- 上げられるのは、アプリが使う置き場所 `pairs/{pairId}/memories/{memoryId}/{file}` だけ
- 上げられるのは `application/octet-stream` (端末で暗号化した写真) で 10MB 未満だけ。もとの画像 (`image/*`)・SVG・HTML などは断る。運営に見える形の写真を、アプリが誤って上げても通らない (2026-12-03)
- 解除したペアには上げられない
- アプリからは消せない (2026-12-03)。消すのは Cloud Functions だけ: 思い出から外した・消したあとの `cleanUpMemoryPhotos` (思い出の変更がルールを通ってサーバーに届いたあとなので、解除したあとは思い出を変えられず、写真も消えない。30 日のあいだに書き出す前に、相手に写真を消されない)、解除から 30 日後の `purgeUnpairedPairs`、`deleteAccount`。前はアプリが Storage を直接消していて、思い出の変更が断られても写真だけ消えることがあった
- テストは `firebase/tests/storage.rules.test.ts`
- Storage のルールから Firestore を読む (`firestore.get`) には、Storage のサービスエージェント (`service-<プロジェクト番号>@gcp-sa-firebasestorage.iam.gserviceaccount.com`) に `roles/firebaserules.firestoreServiceAgent` が要る (下の「利用者がすること」)。ないとルールの評価がすべてエラーになり、写真を上げることも取ることもできない。エミュレーターでは要らないので、テストでは気づけない (2026-12-14 に、これがなくて写真が 1 枚も上がっていなかった)

### Cloud Functions (公開している関数の一覧)

外から呼べるのは、アプリが呼ぶ 3 つと、運営の管理画面が呼ぶ 1 つ (`onCall`) だけ。入力と返り値・状態の移り変わりの図は [functions.md](functions.md)。HTTP でだれでも呼べる関数 (`onRequest`)・管理用・デバッグ用の関数はない。

| 関数 | 種類 | 守り |
| --- | --- | --- |
| `joinPair` | 呼び出し (onCall) | ログインが要る。コード・呼び名の形と長さを確かめる。ペアのメンバーの変更はトランザクションで、2 人そろったペア・解除したペアには加われない。呼んだ人がもう入っているペアは `users/{uid}.pairId` (本人が書き換えられる) だけでなく、members で探して確かめる。**コードが見つからない失敗を 1 人 1 時間 10 回・同じ IP から 1 時間 50 回までに絞る** (招待コードは 31 種類 × 10 桁 ≒ 8 京通り。2026-12-01 に 6 桁から増やした。総当たりで、相手を待っているペアに入り込めないように)。**招待コードは索引を作ってから 24 時間で使えなくなり** (`permission-denied`。時刻は Firestore が付ける文書の作成時刻なので、アプリから延ばせない)、再発行する前の古いコード (ペアの `inviteCode` と違うもの) も使えない。期限切れも失敗として数える。同時に動く数は 10 まで |
| `fetchPlacePreview` | 呼び出し (onCall) | ログインが要る。SSRF を防ぐ: http・https だけ、ポートの指定・ID とパスワードを含む URL は断る。名前を引いた結果の IP が 1 つでも公開されていないもの (10/8・172.16/12・192.168/16・127/8・169.254/16 (メタデータサーバー)・::1・fc00::/7・fe80::/10 など) なら断り、接続もその結果の IP にだけする (DNS リバインディングを防ぐ)。リダイレクト先も毎回同じように確かめ、5 回まで。8 秒・先頭 512KB まで。**1 人 1 時間 60 回まで**。同時に動く数は 5 まで |
| `deleteAccount` | 呼び出し (onCall) | ログインが要る。**入力を受け取らず、呼んだ本人 (`request.auth.uid`) のものだけを消す** (ほかの人の uid を渡して消させられない)。ペアは `users/{uid}.pairId` (本人が書き換えられる) ではなく members で探す。相手の投稿は消さず、相手のいるペアは解除の形 (`unpairedAt` はサーバーの時刻・`unpairedBy` は本人) にするだけ。Authentication のアカウントは最後に消す (途中で失敗しても、もう一度呼ぶと続きから片づく)。同時に動く数は 10 まで。片づけ方は `accountDeletion.ts`、テストは `accountDeletion.test.ts` と結合テスト |
| `adminConsole` | 呼び出し (onCall) | 運営の管理画面 (`admin/`) だけが呼ぶ。**Authentication のカスタムクレーム `admin: true` と、確かめ済みのメールアドレスの両方がないと `permission-denied`** (クレームは本人には付けられない。運営が手元の `consoles/setAdmin.ts` で付ける)。中身は `{ action }` で決まった 11 種類だけで、入力の形を確かめる (ID は英数字と `_`・`-` の 64 文字まで、イベントの直しで書ける項目は決まったものだけで、状態・確認の時刻・取り出しの結果は書けない、URL は http・https だけ)。返すのはイベント・巡回先・巡回の記録と、週ごとのペアの件数だけで、ペアの中身は返さない。巡回は規約を確かめた日がないと始められない。App Check は求めない (Web の管理画面は登録していない)。**1 人 1 時間 600 回まで**。同時に動く数は 5 まで。決まりは [consoles.md](consoles.md)、テストは `consoles/admin.test.ts` と `consoles/admin.emulator.ts` |
| `notifyPlaceSaved`・`notifyPlanAdded`・`notifyMemoryAdded`・`notifyPairChanged`・`notifyQuestionAnswered` | Firestore の変化で動く | 外から直接は呼べない。送り先はいつもそのペアの members から決める (ほかのペアの人には送れない) |
| `trackNotificationZone` | Firestore の変化で動く (`users`) | 外から直接は呼べない。書くのは `meta/notificationZones` の時間帯の一覧だけ (IANA の時間帯の名前の一覧 (`Intl.supportedValuesOf`、600 ほど) にあるもので、一覧にまだないものだけを足す。表記の揺れ・`+05:30` のような時差の表記は断る。本人が書ける値なので、一覧を際限なく増やされないように。1000 個の上限も付ける)。`meta` はルールにないので、アプリからは読み書きできない |
| `cleanUpMemoryPhotos` | Firestore の変化で動く (`memories`) | 外から直接は呼べない。消すのは、変わった思い出の置き場所 `pairs/{pairId}/memories/{memoryId}/` の下だけ。`photos` は相手も書ける値なので、ほかの思い出・ほかのペアのパスや `..` を含む名前は消さない (`memoryPhotos.test.ts`) |
| `flushNotificationQueue`・`sendScheduledNotifications`・`purgeUnpairedPairs`・`sendWeekendEvents` | 時刻で動く (onSchedule) | Cloud Scheduler だけが呼ぶ。ペアは members から読む (`users/{uid}.pairId` は使わない)。`sendWeekendEvents` は、ペアの `eventRegion` (ペアの人が書ける値) で都道府県ごとに探し、送る中身はサーバーの一覧の件数と都道府県の名前だけ (ペアが書いた文字は通知に入れない) |
| `buildEventFeeds` | 時刻で動く (onSchedule) | Cloud Scheduler だけが呼ぶ。読むのは運営が公開したイベントと巡回先だけで、アプリが書いた値は読まない。都道府県はコードに書いた一覧 (`REGIONS`) だけ。1 つの文書に 600 件まで |

時刻で動く関数は、だれかが作ったデータで全員の分が止まらないようにする (2026-11-28 のスキャンの指摘 F1〜F4・F12):

- 時間の上限を既定 (60 秒) より長く (540 秒) し、ペア・人ごとに try で囲む。1 つで失敗しても (大きすぎる・形がおかしいなど)、ほかは続ける
- 通知を送る端末は 1 人 10 台まで (`MAX_DEVICES`。端末の文書は本人が書けるので、Cloud Messaging の上限 500 を超えさせない)
- 夜のあいだにためる通知は、1 人につき種類ごとに 1 つの文書にまとめる (`notifyQueue/{種類}`)。ためる数が増え続けない
- 続けて作られた行きたい場所・予定の通知は、30 分ごとに 1 つにまとめる (`notifyState/placeSaved`・`planAdded`)。予定の取り込みなどで何件も作られても、相手の端末を何度も鳴らさない
- 共有 URL の OGP の読み取りは、タグを indexOf で探し、1 つのタグは 2,048 文字までしか読まない (`metaTags`・`readTitle`)。長いタグや閉じないタグで、正規表現の後戻りが長引かない (ReDoS)

呼べる回数は `rateLimits/{uid_… か ip_…}` に数える (IP はハッシュにして残す)。決まりは `firebase/functions/src/rateLimit.ts`、テストは `rateLimit.test.ts`・`join.test.ts`。

### イベントの収集 (`crawler/`)

GitHub Actions の中で、運営が登録した巡回先のページを取る。巡回先のサイトが、内側のアドレス (Actions の中のサービス・メタデータなど) を読ませようとしても、つながない。

- `fetch` はリダイレクトを自分でたどり、先ごとに http・https・インターネットのアドレス・robots.txt を確かめる。接続のときの名前引き (`publicOnlyLookup`) も、インターネットのアドレスだけを返す (DNS リバインディングを防ぐ)
- ブラウザでは開かない (JavaScript で描くサイトは巡回しない)。ページが読み込ませる先まで守る仕組みを持たないように、2026-11-30 にやめた
- 公開済みのイベントの会期・タイトル・料金などが変わったら、確認待ちに戻す (運営の確認を、巡回先のページの書き換えで越えられないように)
- テストは `crawler/test/fetcher.test.ts`・`db.test.ts`

### RCE・SQL インジェクション

Cloud Functions とアプリのどちらも、シェル (`child_process`)・`eval`・`new Function`・SQL を使っていない (2026-11-26 に確かめた)。データベースは Firestore だけで、問い合わせは SDK で組み立てる。

### アプリ (`app/lib`)

- 行きたい場所の保存元 (url) は、相手が書いた値でもある。開くのは http・https の URL だけ (`webUrl`)。`intent:`・`tel:`・ほかのアプリの独自のスキーム・`javascript:`・`file:` は開かない
- 思い出の写真のパス (`photos`) も、相手が書き換えられる値。使う前に `pairs/<id>/memories/<id>/<名前>` の形か (`..`・絶対パス・空の区切りがないか) を確かめ (`isStoragePhotoPath`、`photo_store.dart`)、違えば開かない・取ってこない。相手の書いたパスで、アプリのフォルダの外にファイルを書かせたり、別の思い出の写真を消させたりできないように
- 予定の取り込みで読む .ics のファイルは、外から来たもの。10MB より大きいファイルは読まず (`calendar_file_picker.dart`)、読むのは決まった項目 (名前・日時・場所) だけで、正規表現は行ごとに後戻りの少ない形にする (`plan_import.dart`)。名前・場所はルールの上限 (200・300 文字) で切ってから書く。ファイルの中の URL・添付は開かない・取ってこない
- 予定の同期の記録 (どの予定をどのカレンダーの予定から写したか) は、端末の SharedPreferences にだけ置き、サーバーには送らない (`plan_sync_store.dart`)。同期は自分の端末で読んだ予定だけを足す・直す・消す。消すのは、この端末で写した記録がある予定だけ (相手の予定・手で入れた予定を、同期が消すことはない。ただし同じ名前・同じ日の予定は結び付けるので、そのあと元で消すと消える)
- 通知を押したときの行き先は、決まった画面の名前と ID だけを読み、ほかは無視してホームにする (`notification_route.dart`)。開いた画面は自分のペアのデータだけを読む
- 秘密の値 (サービスアカウント・署名の鍵など) はリポジトリに置かない。CI の秘密は GitHub の Secrets
- アプリに入っている API キー (Firebase・Google マップ) は、取り出される前提のもの。守りは下の「キーの制限」で行う

## 利用者がすること (コンソールでの設定)

コードでは決められないので、Firebase / Google Cloud のコンソールで設定する。

1. **App Check を入れる**: 正規のアプリ以外からの呼び出しを断る。A2B 攻撃にいちばん効く
   - Firebase コンソールの App Check で、iOS は App Attest (DeviceCheck)、Android は Play Integrity を登録する
   - アプリは起動時に App Check を始める (`activateAppCheck`、`app/lib/data/firebase_setup.dart`)。リリース版は App Attest (使えない iOS では DeviceCheck)・Play Integrity、デバッグ版はデバッグ用のプロバイダー。デバッグ版を初めて起動したときにログに出るデバッグトークンを、コンソールに登録する。エミュレーターにつなぐときは始めない
   - iOS は App ID に App Attest の機能を付ける (`Runner.entitlements` の `appattest-environment`。配布用は `production`)
   - しばらく「監視」で、正規のアプリからの呼び出しが通ることを確かめてから、Firestore・Storage の「適用」をオンにし、`firebase/functions/.env` の `ENFORCE_APP_CHECK` を `true` にしてデプロイする (`joinPair`・`fetchPlacePreview`・`deleteAccount` の 3 つが App Check のトークンを求める。`src/appCheck.ts`)。エミュレーターでは確かめないので、結合テストは壊れない
2. **API キーを制限する** (Google Cloud コンソールの「認証情報」)
   - Google マップのキー (`AppDelegate.swift`・`AndroidManifest.xml`): アプリの制限を iOS のバンドル ID・Android のパッケージ名と署名の SHA-1 に。API の制限を Maps SDK for iOS / Android だけに
   - Firebase のキー (`GoogleService-Info.plist`・`google-services.json`): API の制限を、Firebase が使う API (Identity Toolkit・Firestore・Storage・Cloud Functions・FCM・Installations など) だけに
3. **匿名のログインを止める**: アプリは 2026-11-30 から Apple・Google のログインだけを使う (docs/DESIGN.md「00 ログイン」)。Authentication の「匿名」を無効にして、使い捨てのアカウントをいくらでも作って回数の上限をすり抜ける総当たりを防ぐ。Google・Apple のアカウントも作れはするので、IP ごとの上限 (`joinPair`) と、同じ IP からの新規作成の上限 (Authentication の設定) はそのまま確かめる
4. **`rateLimits` に TTL を設定する**: Firestore の TTL ポリシーで、コレクション `rateLimits` の `expiresAt` を有効にする (古い記録を自動で消す)
5. **運営の印を付ける人を絞る**: `admin` のクレームは、運営の Google のアカウント (2 段階認証をオンにしたもの) にだけ付ける。外した人は `setAdmin.js --remove` で外す ([consoles.md](consoles.md) の「運営を足す」)
6. **Storage のルールが Firestore を読めるようにする**: Storage のサービスエージェントに `roles/firebaserules.firestoreServiceAgent` を付ける (コンソールでルールを初めて公開したときに聞かれる。CLI でデプロイすると聞かれない)
   ```
   gcloud projects add-iam-policy-binding odekake-techo \
     --member=serviceAccount:service-77091809642@gcp-sa-firebasestorage.iam.gserviceaccount.com \
     --role=roles/firebaserules.firestoreServiceAgent
   ```
   付いているかは、Cloud Monitoring の `firebasestorage.googleapis.com/rules/evaluation_count` で、`result` が `ERROR` ばかりでないかで確かめる
7. **ログを見返す**: Cloud Logging と Firestore の監査ログ (データアクセスのログ) を、**2026 年 8 月以降**について確かめる
   - 同じ uid・IP からの `joinPair` の大量の失敗 (`not-found`)
   - `fetchPlacePreview` の大量の呼び出しや、公開されていない宛先を断った警告
   - ペアの外の uid からの読み取りの拒否 (`PERMISSION_DENIED`) が続いているもの (ID を書き換えて試している跡)
   - 監査ログ (データアクセス) が無効なら、IAM と管理 →「監査ログ」で Cloud Firestore のデータ読み取り・書き込みを有効にする

## 変えるときは

- ルールを変えたら、攻撃が断られることをテストで確かめる (「ペアでない人が読めない」「相手になりすませない」など、失敗するべきこと)。`cd firebase && npm test`
- 関数を足すときは、ログイン・メンバーかどうか・入力の形を確かめ、ここの一覧に足す。外から何回でも呼べてしまうものには回数の上限を付ける
