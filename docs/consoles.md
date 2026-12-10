# 運営の管理画面(と、あとで掲載者の画面)

アプリのほかに、運営がイベントの一覧の材料を確かめる Web の画面。odekake の `admin/`(Next.js と Supabase の SQL の関数)を、Firebase の Authentication と呼び出し可能な関数に作り替えて持ち込む(2026-11-30、段階 3)。何を・なぜは [PRODUCT.md](PRODUCT.md) の「イベント」、材料の集め方は [event-collection.md](event-collection.md)。

掲載者の画面(odekake の `partner/`)は、PRODUCT.md の「掲載(後で)」のとおり、ユーザーが集まってから開く。作るときは同じ仕組み(下の「仕組み」)に、掲載者の役割を足す。

## 画面

| 画面 | 中身 | odekake の画面 |
| --- | --- | --- |
| 確認待ち | 確認待ちのイベント。次の週末に開くものが先 | 確認待ち |
| イベント | 終わっていないイベントを状態・タイトルか会場名で探す | イベント |
| イベントの詳細 | 直して、公開する・外す・確認待ちに戻す。公開の前に、公式ページで会期と休館日を確かめたというチェックを入れる(チェックは画面だけの状態)。確認待ちから開いたときは、判断せずに次の確認待ちへ移れる。AI の取り出しの結果(根拠の原文)も見られる | 同じ |
| 巡回先 | 有効なもの・失敗が続いているものが先。終わっていない公開済みと確認待ちの件数付き | 巡回先 |
| 巡回先の編集 | 名前・URL・詳細ページへのリンク・確かめずに公開するか・規約を確かめた日。巡回を始めるのは、規約を確かめた日を入れてから。巡回先を足すのは、会場の施設と位置もいっしょに作るので、crawler の `seed:sources` で([event-collection.md](event-collection.md) の「巡回先」) | 同じ(足すのは画面から) |
| 掲載の停止 | 巡回を止め、終わっていないイベントをすべて外す(施設から止めてほしいと言われたとき) | 同じ |
| 巡回の記録 | 新しいものが先。取れたページ・変わったページ・取り出したイベント・失敗(URL と理由) | 巡回の記録 |
| 数字 | 週ごとの、イベントから行きたいに入れた数・入れたペアの数・そのうち予定に入っている数・思い出に入っている数(行った) | 数字(共有ページ・送客・評価の列はない) |

odekake の「報告」(誤りの報告)と「外れたプラン」(評価)は、アプリにその機能がないので持ち込まない。「重複候補」は、重なりの候補の作り方を決めてから足す([event-collection.md](event-collection.md) の「未確認のこと」)。

見た目は DESIGN.md の色と文字(テラコッタ・Noto Sans JP)を使い、表と書式だけの簡素な画面にする。言葉は [glossary.md](glossary.md) と ui-text スキルの決まり(ボタンはサ変動詞の語幹、説明は句点まで)に合わせる。

画面のつながり:

```mermaid
flowchart LR
  login["ログイン<br>Google のアカウント"] -->|運営の印がある| queue["確認待ち"]
  login -->|印がない| denied["運営のアカウントではありません"]
  queue --> event["イベントの詳細<br>直す・公開・外す"]
  event -->|確認待ちから開いたとき| event
  events["イベント<br>状態と言葉で探す"] --> event
  sources["巡回先"] --> source["巡回先の編集<br>巡回の開始・停止<br>掲載の停止"]
  crawls["巡回の記録"]
  metrics["数字"]
```

## 仕組み

```mermaid
flowchart LR
  subgraph browser["運営のブラウザ"]
    admin["admin/<br>Vite と React"]
  end
  subgraph firebase["Firebase (odekake-techo)"]
    auth["Authentication<br>クレーム admin"]
    fn["関数 adminConsole<br>役割と回数を確かめる"]
    fs[("Firestore<br>events・eventSources<br>crawlRuns・places (件数だけ)")]
  end
  script["setAdmin.ts<br>運営が手元で流す"] -->|クレームを付ける| auth
  admin -->|ログイン| auth
  admin -->|"{ action, ... }"| fn
  fn -->|管理者の権限で読み書き| fs
  admin -.->|直接は読み書きしない| fs
```

- コードは `admin/`(Vite・React・TypeScript の 1 ページのアプリ)。Firebase の JavaScript SDK のうち、Authentication と Functions だけを使う
- **画面は Firestore を直接読み書きしない**(odekake の決まりを引き継ぐ。ルールもアプリ以外には何も許していない)。呼ぶのは呼び出し可能な関数 `adminConsole` だけで、`{ action, ... }` で中身を選ぶ(関数を 1 つにして、役割を確かめるところを 1 か所にする)
- ログインは Google のアカウント。運営かどうかは、Authentication のカスタムクレーム `admin: true` と、確かめ済みのメールアドレス(`email_verified`)で決める。クレームは本人には付けられず、運営が手元のスクリプトで付ける(下の「運営を足す」)
- 関数は最初に役割を確かめ、違えば `permission-denied` を返す。返すのはイベント・巡回先・巡回の記録と、件数の集計だけ。ペアの中身(行きたい場所・予定・思い出・呼び名・都道府県)は返さない
- App Check は求めない(Web の管理画面は App Check に登録していない)。守りは役割の確認。呼べる回数は 1 人 1 時間 600 回まで
- 置き場所: いまは手元で `npm run dev` で開き、本番の Firebase につなぐ(ネットに置かないので、ログインの画面も外から見えない)。ネットに置くときは、Hosting の別のサイトにして、`ode-kake.com` とは分ける

## 関数 `adminConsole` の中身

入力は `{ action, ... }`。日付は `YYYY-MM-DD`、日時は ISO 8601。

| action | 入力 | 返すもの |
| --- | --- | --- |
| `whoami` | | `{ email }` |
| `reviewQueue` | | 確認待ちのイベント(`isThisWeekend` 付き)。次の週末に開くものが先 |
| `events` | `status?`・`query?`・`cursor?` | 終わっていないイベントを、終わりが近い順に 100 件ずつ。返すのは `{ events, next }`。続きは `next` を `cursor` に渡して読む。状態は DB で絞り、タイトルか会場名の部分一致は読んでから絞る(1 回に読むのは 1000 件まで。全部は読まない) |
| `event` | `id` | 1 件の詳細。取り出しの結果 `extracted` と、巡回先の名前と URL |
| `reviewEvent` | `id`・`status`(`published`・`rejected`・`pending`)・`changes?` | 直して状態を決める。`changes` に書けるのは `title`・`genre`・`venueName`・`startsOn`・`endsOn`・`closedDates`・`hoursText`・`priceText`・`priceYen`・`requiresReservation`・`ticketUrl`・`sourceUrl`。`reviewedAt` を付ける(次の巡回で確認待ちに戻さないため) |
| `sources` | | 巡回先と、終わっていない公開済み・確認待ちの件数 |
| `saveSource` | `id`・`name`・`url`・`detailLinkSelector?`・`autoPublish`・`termsCheckedOn?` | 直す。規約を確かめた日を消すと、巡回も止める |
| `setSourceActive` | `id`・`active` | 巡回を始めるか止める。規約を確かめた日がないと始められない |
| `takeDownSource` | `id` | 掲載を止める。外したイベントの数を返す |
| `crawlRuns` | | 巡回の記録(新しいものから 30 件) |
| `weeklyMetrics` | `weeks?`(1〜26、既定 8) | 週ごとの数字(下記) |

`weeklyMetrics` の列

| 列 | 意味 |
| --- | --- |
| `weekOf` | 週の土曜日(週は月曜から日曜) |
| `eventSaves` | その週に、イベントから行きたいに入れた数(`eventId` のある `places` を、作った時刻で数える) |
| `pairsSaving` | その週に、イベントから行きたいに入れたペアの数 |
| `savesPlanned` | そのうち、いま予定に入っている数 |
| `savesVisited` | そのうち、いま思い出に入っている数。北極星の指標(思い出になったデート)につながる |

数えるのは件数だけで、どのペアか・どのイベントかは返さない。すべてのペアの行きたい場所を作った時刻で探すので、`places.createdAt` のコレクショングループの索引を使う([data-model.md](data-model.md) の「索引」)。

## 運営を足す

管理画面に一度 Google でログインしてアカウントを作ってから、手元でクレームを付ける。

```sh
cd firebase/functions
gcloud auth application-default login   # 本番に書ける Google のアカウントで
npm run build && node lib/consoles/setAdmin.js --project odekake-techo 運営のメールアドレス
```

外すときは `--remove` を付ける。付けたあとは、管理画面でログインし直す(クレームはログインのときに読み直すため)。

## 手元で動かす

```sh
cd firebase && npm run emulators        # 別のターミナルで
cd admin && npm ci && npm run seed:emulator && npm run dev   # http://localhost:3100
```

`admin/.env.local` がなければ、エミュレーター(`demo-odekake`)につなぐ。`cd admin && npm run seed:emulator` で、運営のテスト用のアカウント(`ops@example.com`)と確かめ用の巡回先・イベントを置くと、ログインの画面の「テスト用の運営でログイン」で入れる。本番につなぐときは `admin/.env.example` を写して、Firebase の Web アプリの設定を入れる。

## 本番の前に

- Firebase コンソールで Web アプリを登録し、その設定を `admin/.env.local` に入れる(リポジトリには入れない。値そのものは秘密ではないが、置き場所を 1 つにする)
- ネットに置くなら、Authentication の承認済みドメインに置き場所を足す

## 確かめ方

- 関数: `cd firebase/functions && npm test`(入力の形・運営の見分け。`consoles/admin.test.ts`)と、`cd firebase && npm run test:emulator`(エミュレーターで中身。`consoles/admin.emulator.ts`)
- 画面: `cd admin && npm run typecheck && npm test && npm run build`。動きは上の「手元で動かす」で開いて確かめる
