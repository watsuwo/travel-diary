# イベントの収集(イベントの一覧の材料)

アプリのイベントの一覧に出すイベントを、施設の公式サイトから定期的に集める仕組み。odekake(別のリポジトリ)の `crawler/` と `docs/features/event-collection.md` を、書き込み先を Supabase から Firestore に替えて持ち込んだ(2026-11-29、段階 2)。何を・なぜは [PRODUCT.md](PRODUCT.md) の「イベント」、アプリに配る一覧の作り方は `firebase/functions/src/events/`。

## 方針

- 巡回は週に 1 回、木曜の朝。2026-12-10 に Gemini の利用料を抑えるため毎日から 2 週に 1 回にし、2026-12-11 に、一覧を 3 か月分に延ばしたので週に 1 回にした(先の月のイベントの会期の変更・中止を、2 週も待たずに拾うため)。木曜の朝に巡回し、同じ日の 20 時の「今週末のイベント」の知らせに間に合わせる
- 本文が変わったページだけ取り出す。構造化データ (schema.org の `Event` の JSON-LD) があれば、それを読む
- JSON-LD のないページは、Vertex AI の Gemini(既定は `gemini-3.5-flash`。考える量は少なめ `thinkingLevel: LOW`)で取り出す。認証は Firestore と同じサービスアカウントで、API キーは要らない。料金は Firebase と同じ Google Cloud の請求に後払いで乗る。2026-12-10 に、前払いのクレジットが要る Claude API から替えた
- `EXTRACT_WITH_AI=false` なら AI を使わず、JSON-LD のないページは読まずに巡回の記録に残す(失敗には数えない)
- 間違ったイベントを出すより、出さない方を選ぶ。消えた・取れない・会期が変わった、のどれかに当たるものは一覧に出さない
- 巡回は GitHub Actions、アプリに配る一覧を作るのは Cloud Functions(毎時の `buildEventFeeds`)、知らせるのも Cloud Functions(木曜 20 時の `sendWeekendEvents`)に分ける。Actions の定期実行は遅れることがあるが、巡回は数日前倒しで進めるので影響が小さい

## 置き場所(Firestore)

どれもアプリからは読めず書けない(`firebase/firestore.rules`。テストは `firebase/tests/firestore.rules.test.ts` の「イベント」)。書くのは `crawler/` が管理者の権限で、読むのは一覧を作る関数と管理画面の関数。アプリが読むのは、関数が出してよい項目だけを写した `eventFeeds/{regionId}`([data-model.md](data-model.md))。

| コレクション | 中身 |
| --- | --- |
| `eventSources/{id}` | 巡回先。`regionId`・`name`・`url`・`spotId`(会場の施設)・`detailLinkSelector`・`autoPublish`・`isActive`・`termsCheckedOn`・`consecutiveFailures`・`lastEventCount`・`lastSuccessAt` |
| `sourcePages/{id}` | 巡回したページ。`url`・`contentHash`(本文のハッシュ)・`httpStatus`・`lastFetchedAt`・`lastChangedAt` |
| `events/{id}` | イベント。`status`(`pending` 確認待ち・`published` 公開・`rejected` 却下)、`title`・`genre`・`startsOn`・`endsOn`・`closedDates`・`priceYen`・`requiresReservation`、会場の `spotId`・`venueName`・`lat`・`lng`・`area`、`cancelledAt`・`lastSeenAt`・`dedupeKey`・`extracted`(取り出した結果と根拠の原文) |
| `spots/{id}` | 施設・店。`curated`(運営が登録した)。巡回先を登録すると、その施設もできる |
| `crawlRuns/{id}` | 巡回の記録(取れたページ・変わったページ・失敗) |

odekake の表の列名(snake_case)は、`crawler/src/db.ts` で Firestore の項目名(camelCase)に置き換える。`review_status` は `status`、会場の位置は `lat`・`lng`。

## 日程

| いつ(日本時間) | 処理 | 目的 |
| --- | --- | --- |
| 毎週木 3:17 | 有効な巡回先をすべて巡回し、変わったページだけ取り出す(`daily`) | 今月から 3 か月のうちに開くイベントを拾う |
| 巡回の日 | 運営が確認待ちのイベントを確かめて公開する | |
| 毎週木 20:00 | 「今週末のイベント」を知らせる(Cloud Functions の `sendWeekendEvents`) | |
| 毎時 30 分 | 公開済みで出してよいものを、都道府県ごとの一覧(`eventFeeds`)に写す(Cloud Functions の `buildEventFeeds`) | 公開・中止を 1 時間のうちにアプリに届ける |

Actions の cron は UTC で書く(`.github/workflows/crawl-events.yml`)。混み合う毎時 0 分は避ける(UTC の水曜 18:17)。

取り直し(`verify-thursday`: 次の週末に開く公開済みのイベントの詳細ページ、`verify-weekend`: 今日・明日に開くもの)は、定期では動かさない(2026-12-10 まで木曜 15:07 と土日 6:07 に動かしていた)。中止を早く拾いたいときは、Actions の「イベントの収集」を手で動かし、コマンドに選ぶ。

**利用料の目安**(2026-12-10 に測った): Gemini は 1 回の取り出しで、入力 3,000〜4,000 トークン、出力 1,000〜2,000 トークン。考える量を少なめにすると、出力(考える途中の分を含む)が 4 分の 1 ほどになり、1 回 0.01 ドルほど。1 回の巡回で取り出すのは、変わったページ 30 ほど(巡回先を 80 件ほどに増やすと 40〜50 ほど)なので、週に 1 回でも、ひと月に 2〜3 ドルほど

## 巡回先

**施設が自分の催しを載せる公式サイト**(美術館・博物館・商業施設・公園・ライブハウスなど)に絞る。イベントの位置は施設の位置を使う(ジオコーディングが要らず、Google の規約にも触れない)。

足す手順:

1. robots.txt で収集が止められていないことを確かめる(利用規約の確認は 2026-12-10 にやめた。読んだときは、管理画面の「規約を確かめた日」に入れておく)
2. `crawler/sources/<地域>.json` に足し、`cd crawler && FIREBASE_PROJECT_ID=odekake-techo npm run seed:sources -- tokyo` で登録する(座標があり、robots.txt が止めておらず、開けて、JavaScript で描かなくても中身が読めるものだけ。施設もいっしょにできる)。登録した巡回先は `isActive = false`
3. 管理画面の巡回先で巡回を始める([consoles.md](consoles.md))
4. 一覧から詳細ページへのリンクをたどるなら、詳細ページへのリンク(`detailLinkSelector`)を入れる

JavaScript で描くサイト(候補の `needs_browser` が `true` のもの。東京の候補では 2 件)は巡回しない。ブラウザで開くと、ページが読み込ませる先(画像・スクリプト・リダイレクトなど)を守るための仕組みが大きくなるため、2026-11-30 にやめた。そうしたサイトは、ほかの入口(運営が直接登録するなど)を考えるまで入れない。

候補は `crawler/sources/tokyo.json` に東京の 63 件(odekake で調べたもの)。2026-12-10 に、座標のなかった 27 件を OpenStreetMap(Nominatim)で調べて足し、登録できた 57 件をすべて有効にした(`terms_note` が「未確認」のものも含む)。見送ったのは、robots.txt で止められている・開けない 5 件と、正しい場所が見つからなかった新宿ロフト。

2026-12-11 に、TBS の施設の 2 件(赤坂サカスの広場の催し `https://www.tbs.co.jp/sacas/`、TBS赤坂ACTシアターの公演 `https://www.tbs.co.jp/act/`)を足した(65 件)。座標は OpenStreetMap の赤坂サカス。ACT シアターは同じ敷地なので近くの点を使う。次のものは足していない:

- TBSチケット(`https://www.tbs.co.jp/event/`): TBS が主催・後援する催しの一覧だが、会場がばらばら(Bunkamura・東京建物 Brillia HALL・大阪など)。巡回先 1 件を施設 1 か所とみなす今の作りでは、会場の位置を正しく付けられない。会場ごとの位置を調べる仕組みを入れるまで見送る
- `sacas.net`: 前の赤坂サカスの公式のドメインだが、2026-12-11 には別のサイト(賭けごと)に飛ばされた。TBS のサイトの中のページを使う

同じ日に、ライブ・観劇の施設を 18 件足した(83 件)。劇場(日生劇場・新橋演舞場・明治座・世田谷パブリックシアター・座・高円寺・国立能楽堂)、コンサートホール(東京文化会館・すみだトリフォニーホール・浜離宮朝日ホール)、アリーナ・ドーム(有明アリーナ・東京ドーム・Kanadevia Hall)、ライブハウス(Zepp Haneda・Zepp DiverCity・Spotify O-WEST・Spotify O-Crest・duo MUSIC EXCHANGE・WWW)。どれも robots.txt が止めておらず、JavaScript なしで公演の日付と名前が読めることを確かめた。座標は OpenStreetMap(O-Crest は O-WEST と同じ建物なので同じ点)。ジャンルは、劇場(もとからあった東京芸術劇場・新国立劇場・国立劇場も)を `stage`(観劇)、赤坂サカスを `festival`(祭り・マルシェ)、ホール・アリーナ・ライブハウスを `music` にした(巡回先のジャンルは、JSON-LD でジャンルが分からないときに使う。Gemini はイベントごとにジャンルを選ぶ)。

調べて見送ったもの:

- 開けない・見つからない: 歌舞伎座・東京建物 Brillia HALL・東京グローブ座・日本青年館ホール・日比谷野音・COTTON CLUB・豊洲PIT・東京キネマ倶楽部・CLUB Que・よしもと∞ホール・神保町よしもと漫才劇場(案内した URL が違うか、証明書の誤り)
- 収集を止めている: サントリーホール(403)
- JavaScript で描くか、公演がページにない: 東急シアターオーブ・PARCO劇場・LINE CUBE SHIBUYA・CLUB QUATTRO・東京オペラシティ コンサートホール・東京ガーデンシアター・鈴本演芸場・浅草演芸ホール・新宿末廣亭・吉祥寺シアター・ルミネtheよしもと・シアターX・Veats Shibuya
- 会場が 1 か所でない: 本多劇場(下北沢の劇場 8 つを 1 ページに載せる)・両国国技館(相撲協会のページで、大阪・名古屋・福岡の場所も載る)
- 座標が見つからない: 紀尾井ホール・LIQUIDROOM・LOFT PLUS ONE

2026-12-13 に、カップル・夫婦・家族で出かける先として、遊園地・子ども向けの施設・大きな公園・街の広場・美術館を 20 件足した(103 件)。

- 遊ぶ・体験する: よみうりランド・東京ジョイポリス(`festival`)、キッザニア東京(`workshop`)
- 子どもと学ぶ: 多摩六都科学館・地下鉄博物館(`art`)
- 公園・自然: 国営昭和記念公園・葛西臨海公園・水元公園・新宿御苑・高尾599ミュージアム(`nature`)
- 街の広場(イルミネーション・マルシェ): 恵比寿ガーデンプレイス・東京ミッドタウン日比谷・MIYASHITA PARK・GREEN SPRINGS(`shopping`)
- 美術館(デート向け): 三菱一号館美術館・東京ステーションギャラリー・SOMPO美術館・上野の森美術館(`art`)
- 祭り・観戦: 神田明神(`festival`。年中行事の一覧)、味の素スタジアム(`sports`)

どれも robots.txt が止めておらず、JavaScript なしで催しの名前と日付が読めることを確かめた。座標は OpenStreetMap(三菱一号館美術館は「三菱一号館」、ジョイポリスはデックス東京ビーチの中の点)。巡回先が 100 件を超えたので、1 回の巡回で取り出すページは 50〜60 ほどになる見込み(ひと月に 3〜4 ドルほど)。

調べて見送ったもの:

- 一覧に催しの会期がない(お知らせの見出しと載せた日だけ。詳細ページのリンクをたどる設定が要る): サンリオピューロランド・丸の内(Marunouchi.com)・夢の島熱帯植物館・コニカミノルタプラネタリアム 満天
- JavaScript で描くか、ページが古いまま: 東京サマーランド・浅草花やしき・東京タワー・SHIBUYA SKY・マクセル アクアパーク品川・麻布台ヒルズ・虎ノ門ヒルズ・パナソニック汐留美術館・東京おもちゃ美術館・明治神宮外苑
- 収集を止めている: 二子玉川ライズ・渋谷ヒカリエ(robots.txt)、大井競馬場・東京国立近代美術館(403)
- 催しの一覧ではない: 日比谷公園(公園のページに催しがない)・コスモプラネタリウム渋谷(毎日の番組表)・明治神宮(行事の日付がほとんどない)
- 向かない: 東京ビッグサイト(商談の展示会が多い)・駒沢オリンピック公園(運動の教室の一覧で、フードフェスなどは載らない)・アートアクアリウム美術館 GINZA(閉館が近い)

## 1 回の巡回でやること

1. **取得**: `fetch` で取る(ブラウザでは描かない)。同じサイトへは 1 秒に 1 回まで、robots.txt に従い、連絡先入りの User-Agent を付ける。リダイレクトは自分でたどり、先ごとに http・https であること、インターネットのアドレスであること(GitHub Actions の内側のサービスなどを読ませない)、robots.txt が止めていないことを確かめる。接続のときの名前引きも、インターネットのアドレスだけを返す(確かめたあとに名前の向き先を替える手口を防ぐ)。詳細ページは、登録した巡回先と同じホストのものだけ
2. **本文のハッシュ**: 本文の文字からハッシュを作って前回と比べる。同じなら取り出しを飛ばし、そのページのイベントの `lastSeenAt` だけ進める
3. **構造化データを先に見る**: schema.org の `Event`(JSON-LD)があれば、AI を使わずに読む
4. **Gemini で取り出す**: 名称・会期・休館日・時間・料金・ジャンル・予約の要否・チケットの URL・中止の告知。決まった形の JSON で返させ、各項目に根拠の原文を添えさせる。`EXTRACT_WITH_AI=false` なら、JSON-LD のないページは「構造化データ (JSON-LD) のイベントがない」と巡回の記録に残して飛ばす(本文のハッシュは進めないので、AI を戻したら次の巡回で取り出す)
5. **確かめる**: 終了日が開始日より前・会期が 1 年を超える・終了日が過ぎた・根拠の原文が本文にない・タイトルが根拠のタイトルの原文にない、のどれかなら保存せず、巡回の記録に残す
6. **保存**: 同じページの同じイベントがあれば書き換える。公開済みのイベントの会期・休館日・タイトル・料金・チケットの URL が変わったら、確認待ちに戻す(運営が `reviewedAt` も変えて直すときは戻さない)。なければ確認待ちで足す(`autoPublish` の巡回先なら公開で足す)。タイトル・会場・会期が同じイベントがほかの巡回先にあれば足さない
7. **巡回先の記録**: 一覧ページが取れたら `lastSuccessAt` を巡回の開始時刻に、`consecutiveFailures` を 0 にする

## 一覧に出してよいイベント

一覧を作る関数(`events/usable.ts` の `usableEvent` と `events/feed.ts` の `buildFeed`)は、次のすべてを満たすものだけを出す。odekake の `proposable_events` と同じ決まり。

- 公開済みで、中止になっていない(`cancelledAt` がない)
- 今月から 3 か月のうちに開く(会期が今日から再来月の末日までにかかる。2026-12-11 に「今日から 14 日」から延ばした)。アプリは、選んだ月の中に休館日でない日があるものだけを出す
- 収集元の巡回が 30 日のうちに成功していて、その巡回で見つかっている(`lastSeenAt >= lastSuccessAt`)。巡回は週に 1 回なので、1 回失敗しても出し続けられるよう 2 回分と少しの 15 日(2026-12-10 に 7 日から 30 日に、2026-12-11 に 15 日にした)
- 運営が直接登録したイベント(収集元なし)は、収集元の条件を問わない

## 運営の確認

管理画面ができるまで(段階 3)は、Firebase コンソールの Firestore で `events` を `status == pending` で絞って確かめる。`extracted` の根拠の原文と、`sourceUrl` の公式ページを見比べ、公開するときは `status` を `published` に、`reviewedAt` に確かめた時刻を入れる。

## 監視

ジョブを失敗にして、GitHub の通知メールで運営に知らせる:

- 巡回先が 3 回続けて失敗した
- 前回は取れていた巡回先が 0 件になった(サイトの構造が変わった疑い)
- 取り直し(手で動かしたとき)で、イベントの中止やページの消失を見つけた

## 置き場所と実行

- コードは `crawler/`(TypeScript を Node 26 でそのまま動かす)。定期実行は `.github/workflows/crawl-events.yml`(本番に書くので main のコードを取り出して動かす)、型とテストは `check.yml` の `crawler` ジョブ
- 手元では `cd crawler && npm ci` のあと `npm run typecheck` と `npm test`。Firestore への書き込みは `cd firebase && npm run test:crawler`(エミュレーター)
- GitHub に入れるもの(リポジトリの変数 `FIREBASE_PROJECT_ID` がなければ、定期実行は何もしない)

| 種類 | 名前 | 中身 |
| --- | --- | --- |
| Secrets | `FIREBASE_SERVICE_ACCOUNT_JSON` | Firestore に書き、Gemini を呼べるサービスアカウント(`deploy-backend.yml` と同じ `github-deploy`。ロール「Agent Platform ユーザー」(`roles/aiplatform.user`)を 2026-12-10 に付けた。分けるなら「Cloud Datastore ユーザー」と「Agent Platform ユーザー」だけのものを作る) |
| Variables | `FIREBASE_PROJECT_ID` | `odekake-techo` |
| Variables | `CRAWLER_CONTACT` | User-Agent に入れる連絡先(サポートのページの URL) |
| Variables | `GEMINI_MODEL` | 取り出しのモデルを変えるときだけ。なければ `gemini-3.5-flash`。版の引退の日は [Vertex AI のモデルの版](https://docs.cloud.google.com/vertex-ai/generative-ai/docs/learn/model-versions)で見る |
| Variables | `EXTRACT_WITH_AI` | `false` なら AI を使わない |

- Google Cloud のプロジェクトで Agent Platform API(`aiplatform.googleapis.com`、もとの Vertex AI API)を有効にしてある(2026-12-10)

## 未確認のこと

- [ ] 実際のサイトでの取り出しの精度(2026-12-10 に東京の 30 件で巡回を始めた)
- [ ] 運営の確認をだれが、どの曜日にするか(いまは月〜水の仮置き)
- [ ] 取り出しのモデルと、1 日あたりの取り出しの回数から見た費用
- [ ] 重なりの候補(別の巡回先の、同じ会場で会期が重なるもの)の確認。odekake の `event_duplicate_candidates` は、管理画面(段階 3)で作り直す
