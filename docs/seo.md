# 公開サイトのSEOと運用

対象は https://ode-kake.com/ 。ソースは `firebase/hosting/`。2026-12-09に検索意図に合わせた題名・使い方ガイド・構造化データ・技術監査を追加した。2026-12-11に、アプリに入ったイベント (都道府県のイベントを行きたい場所に入れる) のガイドとホームの案内を追加した。順位を保証する施策ではなく、読者の疑問に答える内容と検索エンジンが読める配信を維持する。

## 検索意図とページの役割

検索語は検索結果を確認して選んだ仮説。検索ボリュームや順位の実測値ではない。Search Consoleの実績で優先度を見直す。

| 読者の目的・検索語の候補 | ページ | 答えること |
| --- | --- | --- |
| お出かけ手帳、お出かけ アプリ、カップル 行きたい場所 共有、予定 写真 共有 アプリ | `/` | 誰のためのアプリか、場所→予定→思い出の流れ、対応端末と入手先 |
| カップル 行きたい場所 共有 方法、旅行先 保存 共有 | `/guides/saved-places.html` | 共有メニューからの保存、整理、予定化、予約は別に必要なこと |
| カップル カレンダー 個人の予定 共有範囲 | `/guides/shared-calendar.html` | 共有する日付と共有しない予定内容、候補日の限界 |
| お出かけ 写真 整理 共有、カップル 思い出 記録 | `/guides/date-memories.html` | 写真の選択、日付印、場所からの振り返り、解除時の書き出し範囲 |
| 東京 今週末 イベント カップル、週末 デート 行き先 決め方 | `/guides/weekend-events.html` | 都道府県の選び方 (いまは東京都だけ)、開催月 (3 か月先まで) とジャンルで絞る一覧、行きたいへの保存、会期のうちに行く日を決めること、開催情報は公式ページで確かめること |

「東京 今週末 イベント」のような大きな検索語ではイベントのまとめサイトが強い。イベントそのものの一覧ページは作らず、「ふたりで見つけて予定にする」使い方の切り口で答える。ほかの都道府県を開いても、都道府県名だけを替えたページは作らない。

ガイドは実装に即した手順・制約を記述する。地域名や検索語だけを変えたページ、自動生成記事の量産、架空の比較・評価・体験談は追加しない。新しい記事は実際に問い合わせが多い疑問から検討する。

## 技術設定

- 全公開ページに固有のtitle・description・自己参照canonical。本文にもアプリの用途を説明する。
- `/index.html` は301で `https://ode-kake.com/` へ。Firebaseの既定ドメインからもcanonicalは独自ドメインを指す。
- `robots.txt` と `sitemap.xml` は公開。サイトマップは正規URLだけを列挙する。更新日時を自動で書き換えて鮮度を偽装しない。
- ホームにWebSite・WebPage・MobileApplication、ガイドにWebPage・BreadcrumbListのJSON-LD。内容と一致する事実だけを書く。未検証の価格やレビュー・星を足さない。アプリのリッチリザルト表示要件は満たしたと主張しない。
- 実画面はWebP、画像のwidth/heightとaltを設定。本文はJavaScriptなしで取得でき、外部フォント・解析タグを使わない。画像等の単体予算は300KB未満。
- 既存のCSPを維持する。構造化データは実行用のJavaScriptではない。
- 共有したときの画像 (`og:image`、`assets/social.png`、1200×630) は、トップと同じ見出しと海辺のふたりの絵。原稿は `firebase/tools/social.html` で、絵や文言を直したら `firebase/tools/make_social.sh` で作り直す(2026-12-11。前はアプリの画面の写真で、もうない表示が写っていた)。
- 存在しないURLは404を返す。全URLをホームへ書き換えるSPA設定はしない。

## 計測と定期確認

Search ConsoleのURLプレフィックスプロパティ `https://ode-kake.com/` は2026-12-09に所有権の自動確認を完了した。サイトマップは同日に送信し、Googleで「正常に処理されました」・検出されたページ数6を確認した。これは6ページのインデックス登録完了を意味しない。最初の画面は検索・インデックス・指標ともデータ処理中で、順位や流入の基準値はまだない。

| 頻度 | 実行すること | 結果 |
| --- | --- | --- |
| 変更ごと | `python3 scripts/audit_site_seo.py` | ソースの見出し・metadata・canonical・JSON-LD・画像と内部リンク・サイトマップを検査 |
| 公開後 | `python3 scripts/audit_site_seo.py --live` | 上記に加えて公開HTTP応答、noindex/CSP、301、404を確認 |
| 毎週月曜09:30 JST | Codexの「お出かけ手帳のSEO点検」（この会話に紐づく有効な定期タスク） | 公開サイトを点検し、日本語で報告。問題があれば妥当性を判断し修正PRを準備 |
| 毎月最初の週次点検 | Search Consoleの直近28日と前28日を比較 | 検索語・ページ別の表示回数、クリック、CTR、平均掲載順位、インデックス登録、Core Web Vitalsを確認 |
| アプリの更新時 | ストアとガイドの内容を照合 | 掲載名・対応端末・操作手順・共有範囲の変更を反映 |

`.github/workflows/site-seo.yml` でもPR検査と週次の公開検査を定義している。GitHubのscheduleはdefault branch（main）に入ってから有効。mainへ入る前の定期運用は上記Codexタスクが担当する。Actionsの結果はSummaryと90日保存のartifactに残る。失敗時はGitHubの通知設定に従う。ユーザー名・認証情報・Search Consoleの非公開データを公開ログやPRに転載しない。

Core Web Vitalsの合格や検索順位はHTTP監査では分からない。アクセス権やデータがない場合は「未計測」と明記する。ブラウザを使う定期点検は、実行時に端末とログイン状態が利用できることが前提。使えなかった場合はその制限を報告する。

改善の判断は、表示されるがCTRが低いページは題名と説明、検索意図がずれているページは本文、未登録ページはクロールと重複、表示が遅いページは実測の原因に絞る。一度に多くを変えず、数週間単位で効果を見る。リンクは実在する紹介先やアプリの公式掲載ページから自然に案内し、購入しない。

公開は `cd firebase && firebase deploy --only hosting --project odekake-techo`。公開サイトのソースをmainにも含めないと、後のバックエンドのデプロイで旧ページに戻るため、ホームページPR #184を次回リリースに含める。

## 参考にした公式資料

- [Google SEOスターターガイド](https://developers.google.com/search/docs/fundamentals/seo-starter-guide)
- [正規URLの指定](https://developers.google.com/search/docs/crawling-indexing/consolidate-duplicate-urls)
- [アプリの構造化データとリッチリザルト要件](https://developers.google.com/search/docs/appearance/structured-data/software-app)
- [Search Consoleの使い方](https://developers.google.com/search/docs/monitor-debug/search-console-start)
