# イベントの収集(週末の案の材料)

週末の案に使うイベントを、施設の公式サイトから定期的に集める仕組み。odekake(別のリポジトリ)の `crawler/` と `docs/features/event-collection.md` を、書き込み先を Supabase から Firestore に替えて持ち込んだ(2026-11-29、段階 2)。何を・なぜは [PRODUCT.md](PRODUCT.md) の「週末の案」、案の作り方は `firebase/functions/src/suggestion/`。

## 方針

- 木曜 20 時の案から逆算して日程を組む。案の時点で、今週末のイベントは運営の確認と直前の取り直しを終えている
- 本文が変わったページだけ AI で取り出す。変化がない日は AI の費用がかからない
- 間違ったイベントを出すより、出さない方を選ぶ。消えた・取れない・会期が変わった、のどれかに当たるものは案に使わない
- 巡回は GitHub Actions、案を作るのは Cloud Functions(木曜 20 時の `sendWeekendSuggestions`)に分ける。Actions の定期実行は遅れることがあるが、巡回は数日前倒しで進めるので影響が小さい

## 置き場所(Firestore)

どれもアプリからは読めず書けない(`firebase/firestore.rules`。テストは `firebase/tests/firestore.rules.test.ts` の「週末の案」)。書くのは `crawler/` が管理者の権限で、読むのは案を作る関数。

| コレクション | 中身 |
| --- | --- |
| `eventSources/{id}` | 巡回先。`regionId`・`name`・`url`・`spotId`(会場の施設)・`detailLinkSelector`・`autoPublish`・`isActive`・`termsCheckedOn`・`consecutiveFailures`・`lastEventCount`・`lastSuccessAt` |
| `sourcePages/{id}` | 巡回したページ。`url`・`contentHash`(本文のハッシュ)・`httpStatus`・`lastFetchedAt`・`lastChangedAt` |
| `events/{id}` | イベント。`status`(`pending` 確認待ち・`published` 公開・`rejected` 却下)、`title`・`genre`・`startsOn`・`endsOn`・`closedDates`・`priceYen`・`requiresReservation`、会場の `spotId`・`venueName`・`lat`・`lng`・`area`、`cancelledAt`・`lastSeenAt`・`dedupeKey`・`extracted`(取り出した結果と根拠の原文) |
| `spots/{id}` | 施設・店。`curated`(運営が登録した)。巡回先を登録すると、その施設もできる |
| `stations/{id}` | 駅。アプリの設定で選ぶ(ログインした人は読める) |
| `weather/{regionId}_{日付}` | その日の天気と降水確率(気象庁の予報) |
| `crawlRuns/{id}` | 巡回の記録(取れたページ・変わったページ・失敗) |

odekake の表の列名(snake_case)は、`crawler/src/db.ts` で Firestore の項目名(camelCase)に置き換える。`review_status` は `status`、会場の位置は `lat`・`lng`。

## 1 週間の日程

| いつ(日本時間) | 処理 | 目的 |
| --- | --- | --- |
| 毎日 3:17 | 有効な巡回先をすべて巡回し、変わったページだけ取り出す(`daily`) | 新しいイベントを早く拾う |
| 月〜水 | 運営が確認待ちのイベントを確かめて公開する | |
| 木 15:07 | 次の週末に開いている公開済みのイベントの詳細ページだけ取り直す(`verify-thursday`)。その週末の天気も取る | 中止・会期の変更を案の直前に拾う |
| 木 20:00 | 案を作って通知する(Cloud Functions) | |
| 土日 6:07 | その日の、ペアが決めた週末の案に入っているイベントを取り直す(`verify-weekend`) | 中止なら運営に知らせる |

Actions の cron は UTC で書く(`.github/workflows/crawl-events.yml`)。混み合う毎時 0 分は避ける。

## 巡回先

**施設が自分の催しを載せる公式サイト**(美術館・博物館・商業施設・公園・ライブハウスなど)に絞る。イベントの位置は施設の位置を使う(ジオコーディングが要らず、Google の規約にも触れない)。

足す手順:

1. 利用規約と robots.txt で収集が禁止されていないことを確かめる
2. `crawler/sources/<地域>.json` に足し、`cd crawler && FIREBASE_PROJECT_ID=odekake-techo npm run seed:sources -- tokyo` で登録する(座標があり、robots.txt が止めておらず、開けて、JavaScript で描かなくても中身が読めるものだけ。施設もいっしょにできる)。登録した巡回先は `isActive = false`
3. 管理画面の巡回先で、規約を確かめた日を入れてから巡回を始める([consoles.md](consoles.md))
4. 一覧から詳細ページへのリンクをたどるなら、詳細ページへのリンク(`detailLinkSelector`)を入れる

JavaScript で描くサイト(候補の `needs_browser` が `true` のもの。東京の候補では 2 件)は巡回しない。ブラウザで開くと、ページが読み込ませる先(画像・スクリプト・リダイレクトなど)を守るための仕組みが大きくなるため、2026-11-30 にやめた。そうしたサイトは、ほかの入口(運営が直接登録するなど)を考えるまで入れない。

候補は `crawler/sources/tokyo.json` に東京の 63 件(odekake で調べたもの)。`terms_note` が「未確認」のものは、規約を読むまで有効にしない。

## 1 回の巡回でやること

1. **取得**: `fetch` で取る(ブラウザでは描かない)。同じサイトへは 1 秒に 1 回まで、robots.txt に従い、連絡先入りの User-Agent を付ける。リダイレクトは自分でたどり、先ごとに http・https であること、インターネットのアドレスであること(GitHub Actions の内側のサービスなどを読ませない)、robots.txt が止めていないことを確かめる。接続のときの名前引きも、インターネットのアドレスだけを返す(確かめたあとに名前の向き先を替える手口を防ぐ)。詳細ページは、登録した巡回先と同じホストのものだけ
2. **本文のハッシュ**: 本文の文字からハッシュを作って前回と比べる。同じなら取り出しを飛ばし、そのページのイベントの `lastSeenAt` だけ進める
3. **構造化データを先に見る**: schema.org の `Event`(JSON-LD)があれば、AI を使わずに読む
4. **Claude で取り出す**: 名称・会期・休館日・時間・料金・好きな過ごし方・予約の要否・チケットの URL・中止の告知。各項目に根拠の原文を添えさせる
5. **確かめる**: 終了日が開始日より前・会期が 1 年を超える・終了日が過ぎた・根拠の原文が本文にない・タイトルが根拠のタイトルの原文にない、のどれかなら保存せず、巡回の記録に残す
6. **保存**: 同じページの同じイベントがあれば書き換える。公開済みのイベントの会期・休館日・タイトル・料金・チケットの URL が変わったら、確認待ちに戻す(運営が `reviewedAt` も変えて直すときは戻さない)。なければ確認待ちで足す(`autoPublish` の巡回先なら公開で足す)。タイトル・会場・会期が同じイベントがほかの巡回先にあれば足さない
7. **巡回先の記録**: 一覧ページが取れたら `lastSuccessAt` を巡回の開始時刻に、`consecutiveFailures` を 0 にする

## 案に使ってよいイベント

案を作る関数(`generate.ts` の `usableEvent`)は、次のすべてを満たすものだけを使う。odekake の `proposable_events` と同じ決まり。

- 公開済みで、中止になっていない(`cancelledAt` がない)
- その週末が会期の中で、休館日ではない
- 収集元の巡回が 7 日のうちに成功していて、その巡回で見つかっている(`lastSeenAt >= lastSuccessAt`)
- 運営が直接登録したイベント(収集元なし)は、収集元の条件を問わない

## 運営の確認

管理画面ができるまで(段階 3)は、Firebase コンソールの Firestore で `events` を `status == pending` で絞って確かめる。`extracted` の根拠の原文と、`sourceUrl` の公式ページを見比べ、公開するときは `status` を `published` に、`reviewedAt` に確かめた時刻を入れる。

## 天気

木曜の取り直しのときに、気象庁の天気予報(`https://www.jma.go.jp/bosai/forecast/data/forecast/130000.json`)から、地域の土日の天気と降水確率を取る(`crawler/src/weather.ts`)。odekake の Open-Meteo は商用で使えないので替えた。気象庁のホームページのコンテンツは出典を書けば使えるので、12 週末の案に「天気: 気象庁」と出す。取れなくても、案は天気なしで作る。

## 駅

`crawler/stations/<地域>.csv`(`id,name,kana,lat,lng`)を `npm run import:stations -- tokyo` で `stations` に書く。読みはひらがな(アプリは名前と読みの頭で探す)。

**いまの CSV は、国土数値情報の「鉄道データ」(令和 4 年・N02)から、東京 23 区とそのまわりの 447 駅を取ったもの。** 位置は、同じ名前の駅(複数の路線)の線の中ほどの平均で、駅の中心にはぴったり合わない(週末の案の「駅のまわり」の距離には足りる)。

- 出どころ: 国土交通省「国土数値情報(鉄道データ)」。利用約款に従い、出典を書けば商用でも使える。アプリの「週末の案」の画面のいちばん下に「駅: 国土交通省 国土数値情報」と出している(天気の出典の下。2026-12-03 に、日付と題のあいだから下に移した)
- 読みは元のデータにないので、駅名から付けた(手で付けたので、取り込む前に気づいた違いは直す)。ID は読みのローマ字。最初の 6 駅だけは、元の ID(`kiyosumi-shirakawa` など)のまま
- 範囲: 東京 23 区と、三鷹・吉祥寺・京王線・小田急線の近くまで。神奈川・埼玉・千葉の駅と、都電・モノレールなどの小さな停留所は入れていない。足すときは同じ形の行を CSV に足す

## 監視

ジョブを失敗にして、GitHub の通知メールで運営に知らせる:

- 巡回先が 3 回続けて失敗した
- 前回は取れていた巡回先が 0 件になった(サイトの構造が変わった疑い)
- 木曜と当日の取り直しで、イベントの中止やページの消失を見つけた

## 置き場所と実行

- コードは `crawler/`(TypeScript を Node 26 でそのまま動かす)。定期実行は `.github/workflows/crawl-events.yml`(本番に書くので main のコードを取り出して動かす)、型とテストは `check.yml` の `crawler` ジョブ
- 手元では `cd crawler && npm ci` のあと `npm run typecheck` と `npm test`。Firestore への書き込みは `cd firebase && npm run test:crawler`(エミュレーター)
- GitHub に入れるもの(リポジトリの変数 `FIREBASE_PROJECT_ID` がなければ、定期実行は何もしない)

| 種類 | 名前 | 中身 |
| --- | --- | --- |
| Secrets | `FIREBASE_SERVICE_ACCOUNT_JSON` | Firestore に書けるサービスアカウント(`deploy-backend.yml` と同じもの。分けるなら「Cloud Datastore ユーザー」だけのものを作る) |
| Secrets | `ANTHROPIC_API_KEY` | Claude API のキー |
| Variables | `FIREBASE_PROJECT_ID` | `odekake-techo` |
| Variables | `CRAWLER_CONTACT` | User-Agent に入れる連絡先(サポートのページの URL) |
| Variables | `CLAUDE_MODEL` | 取り出しのモデルを変えるときだけ。なければ `claude-opus-5-5` |

## 未確認のこと

- [ ] 駅の読みの確認(上の「駅」)
- [ ] 最初に有効にする巡回先(規約の確認と、実際のサイトでの取り出しの精度の確認がまだ)
- [ ] 運営の確認をだれが、どの曜日にするか(いまは月〜水の仮置き)
- [ ] 取り出しのモデルと、1 日あたりの取り出しの回数から見た費用
- [ ] 重なりの候補(別の巡回先の、同じ会場で会期が重なるもの)の確認。odekake の `event_duplicate_candidates` は、管理画面(段階 3)で作り直す
