# ブランチとリリースの運用(CI/CD・Claude による自動化)

「お出かけ」を iOS / Android のストアへ、小さな更新を続けて出すための運用を定める。バックエンド(Firebase)の変更も同じ流れで `main` に入れて出す。人が判断する場面を **4つ**(`dev` 向けの PR の Approve、リリース PR のマージ、実機での確認、本番への昇格)に絞り、実装・テスト・レビューは CI と Claude に任せる。

```
Issue を書く ─▶ @claude とコメント ─▶ 🤖 実装・テスト・エミュレーターで確認 ─▶ 🤖 PR ─▶ ⚙️🤖 チェック・レビュー ─▶ 🧑 Approve ─▶ dev
```

## 1. ブランチ

```
claude/issue-* ─┐
feature/*      ─┼─PR (CI・Claude のレビューが通り、人が Approve したらマージ)─▶ dev
fix/*          ─┘
dev ──▶ release/vX.Y.Z ─PR (エミュレーターでも確かめ、人がマージ)─▶ main ──▶ ストアへテスト配信
                                           │
                                           └─(自動)─▶ dev に戻す
hotfix/* ─PR (人がマージ)─▶ main
```

| ブランチ | 役割 | 入れ方 |
| --- | --- | --- |
| `main` | ストアに出したもの。**ここに入る = リリース**(Firebase のルール・Functions は、入った時点で本番にデプロイされる) | `release/*`・`hotfix/*` の PR を人がマージする。直接 push しない |
| `dev` | 次のリリースに入れる変更をためる。GitHub の既定のブランチ | `claude/issue-*`・`feature/*`・`fix/*` の PR を、人が Approve するとマージされる。直接 push しない |
| `claude/issue-<番号>` | Issue から Claude が実装したもの | `implement.yml` が `dev` から切り、Claude が `dev` に PR を出す |
| `feature/*` / `fix/*` | 機能の追加 / 不具合の修正(人が手元で作る) | `dev` から切り、`dev` に PR を出す |
| `release/vX.Y.Z` | バージョン名とストアの文面を更新する | `/release` が `dev` から切り、`main` に PR を出す |
| `hotfix/X.Y.Z` | 出ているバージョンの緊急の修正 | `main` から切り、`main` に PR を出す(第7章) |

| 項目 | 決定 |
| --- | --- |
| `dev` へのマージ | squash(PR 1つ = コミット 1つ)。マージ後にブランチを消す |
| `main` へのマージ | **Create a merge commit**。squash にすると `dev` と履歴がずれる |
| `main` から `dev` へ | `main` に入ったら `sync-dev.yml` が自動で `dev` にマージする。衝突したら手で直す |
| ブランチの保護 | 非公開リポジトリの無料プランでは使えない。`main` / `dev` に直接 push しないことは約束で守る。`dev` へのマージは、Approve を確かめてワークフロー(`pr.yml`・`merge.yml`)が行う |
| 未完成の機能 | `dev` に入れてよいが、ユーザーに見せない(画面への入口を出さない、機能は設定値で無効にする)。リリースを止めないため |
| タグ | `vX.Y.Z`。テスト配信に成功したときに CI が付ける |
| ビルド番号 | CI が `release.yml の実行番号 + 100` を付ける。iOS と Android で同じ番号。`pubspec.yaml` の `+` の後ろは手元のビルド用で、ストアには使わない |
| ストアの公開 | iOS は段階的リリース(7日かけて全員へ。問題があれば止められる)。Android は最初から全員に公開する(止められないので、問題があれば修正版を出す) |
| Firebase の変更 | `main` に入ると `deploy-backend.yml` がすぐ本番にデプロイする。ストアのアプリは古い版も使われ続けるので、**ルール・データの形・Functions は、出ている版のアプリが壊れないように互換を保って変える**(項目を足すのはよい。消す・名前を変えるのは、古い版が使われなくなってから)。**ただし、ストアに一般公開する前 (2026-12-02 現在) は、使っている人がテスト配信の人だけなので、互換を保たなくてよい**。データの形を変えるときは、本番のデータを消して、新しい版を配るのと同じタイミングで `main` に入れる (2026-12-02 の #134 がそう) |

### `dev` へのマージ

`dev` 向けの PR は、次がすべてそろうと squash でマージされる(条件は `.github/scripts/merge-if-approved.sh`)。Approve とチェックのどちらが先に終わってもよい。

- `pr.yml` の `check`(アプリの analyze・単体テストと、Firebase の Functions・セキュリティルールのテスト)・`review`(Claude のレビュー)が成功している。`review` は `CLAUDE_CODE_OAUTH_TOKEN` が登録されていないとスキップになり、そのときは `check` と人の Approve だけで進む。`e2e`(Android エミュレーターでのスモークテスト)は `dev` 向けの PR では動かさない。Issue から作った PR は `implement.yml` で Claude がエミュレーターで確かめている。人が手元で作った `feature/*` / `fix/*` の PR は、作者が手元の端末で確かめる。エミュレーターで確かめたいときは、Actions → `pr` → Run workflow でそのブランチを選んで動かす
- **人(OWNER / MEMBER / COLLABORATOR)が、いまの先頭のコミットを Approve している**。Approve のあとに push されたら(Claude が指摘を直したときなど)、Approve し直す
- 下書き(draft)ではなく、`hold` / `needs-fix` のラベルが付いていない

Approve するときに見るもの: Claude のレビューの所見(最後のコメント)、PR の本文の「完了条件」「エミュレーターで確かめたこと」「確かめられなかったこと」、撮った画面(本文のリンク先の Artifacts)。コードを細かく読む必要はない。

| 場面 | どうなるか |
| --- | --- |
| `needs-fix` が付いた | Claude のレビューが直すべき問題を見つけた。`pr.yml` の `fix` で Claude が指摘を 1 つずつ確かめ、妥当なものを直して push する。再レビューで問題がなければ外れるので、そのあと Approve する。妥当でないと判断した指摘には、スレッドに理由が返る(`needs-fix` は付いたまま)。読んで納得すればラベルを外して Approve、直すなら `@claude 指摘を直して` とコメントする |
| 自動修正が止まった | 続けての自動修正は 2 回まで(人が push すると数え直す)。それでも `[要修正]` が残れば止まってコメントする。`@claude` で頼むか手で直す |
| ラベルを外した | 自動では再実行されない。Approve し直す(すでに Approve していても、もう一度 Approve すればよい) |
| 自分で作った PR | GitHub の決まりで、作者は自分の PR を Approve できない。チェックがすべて通ったのを見て、PR の画面で **Squash and merge** を押す |
| Issue から作った PR が下書き | Claude がエミュレーターでの確認や完了条件を満たせなかった、または PR を作らずに終わった(ワークフローが代わりに作る)。本文の先頭に理由がある。直してほしいことを `@claude` でコメントするか、閉じる |

### バージョン名の上げ方

| 変更 | 上げる桁 | 例 |
| --- | --- | --- |
| 不具合の修正、調整、文言の修正 | パッチ | 1.2.0 → 1.2.1 |
| 機能・画面・設定の追加など、できることが増える | マイナー | 1.2.0 → 1.3.0 |
| 保存データ・Firebase のデータの互換がなくなる、アプリの根本が変わる | メジャー | 1.2.0 → 2.0.0 |

Claude が `/release` のときに前回のタグからのコミットを読んで決め、PR に理由を書く。人は PR で直せる。

## 2. ワークフロー

| ワークフロー | きっかけ | 内容 |
| --- | --- | --- |
| `check.yml` | `pr.yml`・`release.yml`・`deploy-backend.yml` から呼ぶ | `check`: 整形のずれの確認(`dart format`。生成物の `lib/l10n/app_localizations*.dart` は除く)、`flutter analyze`、`flutter test`。`backend`: Cloud Functions のビルドとテスト、Firestore・Storage のセキュリティルールのテスト(エミュレーター) |
| `implement.yml` | Issue のコメントの `@claude` | Android エミュレーターを起動し、Claude が Issue を実装・テストし、エミュレーターで確かめて `dev` 向けの PR を作る(`.claude/skills/implement-issue/SKILL.md`)。撮った画面は実行の Artifacts に残る |
| `pr.yml` | PR の作成・更新(手動実行も可) | チェック、Claude のレビュー。エミュレーターでのスモークテスト(`e2e`、`integration_test/smoke_test.dart`)は `main` 向けの PR と手動実行だけで動かす。`dev` 向けで `needs-fix` が付けば、Claude が指摘を確かめて妥当なものを直す(`fix`)。`dev` 向けで、すべて通って人が Approve 済みなら squash でマージする |
| `merge.yml` | `dev` 向けの PR の Approve | `pr.yml` の `check`・`review` が通っていれば squash でマージする |
| `claude.yml` | PR のコメントの `@claude` | Claude が依頼に応える(レビューの指摘の修正など)。Flutter を入れてあり、Claude が `flutter analyze` / `flutter test` を回してから PR のブランチに push できる。同じ PR への依頼は 1 つずつ動き、上限は 60 分 |
| `release.yml` | `main` への push(手動実行も可) | バージョン名のタグがまだなければ、チェックのあと両 OS をビルドしてテスト配信し、タグと GitHub Release を作る |
| `sync-dev.yml` | `main` への push | `main` を `dev` にマージする |
| `deploy-backend.yml` | `main` への push(`firebase/` が変わったとき。手動実行も可) | チェックのあと、Firestore・Storage のセキュリティルールとインデックス、Cloud Functions を本番の Firebase にデプロイする。変数 `FIREBASE_PROJECT_ID` がなければ何もしない |
| `promote.yml` | 手動実行 | テスト配信中のビルドを本番に出す(iOS は審査に提出、Android は全員に公開) |

`release.yml` と `promote.yml` は、リポジトリの変数 `IOS_RELEASE` / `ANDROID_RELEASE` が `true` の OS だけを動かす(`promote.yml` で `both` を選ぶと、`true` でない OS は飛ばす)。準備ができていない OS は `true` にしない(第8章)。

## 3. リリースサイクルごとにやること

**担当**: 🤖 Claude / ⚙️ CI / 🧑 人

| # | いつ | 担当 | やること |
| --- | --- | --- | --- |
| 1 | 開発中(随時) | 🧑 | Issue をテンプレートで書き、`@claude` とコメントする |
| 1' | 〃 | 🤖 | `implement.yml`: Claude が実装・テストし、Android エミュレーターで確かめて `dev` に PR を出す(人が手元で `feature/*` を作って PR を出してもよい) |
| 2 | 〃 | ⚙️🤖 | `pr.yml`: チェック(アプリと Firebase)、Claude のレビュー(エミュレーターでのスモークテストは `dev` 向けでは動かさない) |
| 2' | 〃 | 🧑 | レビューの所見と PR の本文を見て Approve する(**人の判断**: 変更ごと)。`dev` にマージされる |
| 3 | 出したい変更がたまったら(目安: 2週間に1回、または不具合の修正後すぐ) | 🧑 | Claude Code で `/release` を実行する(定期実行にもできる、第6章) |
| 4 | 〃 | 🤖 | 前回のタグからの変更を集め、バージョン名を決める。`dev` から `release/vX.Y.Z` を切り、`app/pubspec.yaml` の `version` を上げる |
| 5 | 〃 | 🤖 | ストアの「このバージョンの新機能」を日本語・英語で書く(第5章のファイル) |
| 6 | 〃 | 🤖 | 掲載文(App Store は `app/ios/fastlane/metadata/`)・スクリーンショット・ドキュメント・プライバシーの申告の更新が要るか調べ、要るものは直す。ストア側で人がやる作業があれば、PR のチェックリストに挙げる |
| 7 | 〃 | 🤖 | `main` に向けたリリース PR を作る。チェック・エミュレーターでのスモークテスト(`e2e`)・Claude のレビューが付く |
| 8 | リリース PR | 🧑 | 新機能の文面とバージョン名を確認して、**Create a merge commit** でマージする(**人の判断 1**) |
| 9 | マージ直後 | ⚙️ | `release.yml`: Android を Play の内部テストに、iOS を TestFlight に上げ、`vX.Y.Z` のタグと GitHub Release を作る。`deploy-backend.yml`: Firebase の変更があれば本番にデプロイする。`sync-dev.yml`: `main` を `dev` に戻す |
| 10 | 配信後(30分ほど) | 🧑 | 実機で第8章の確認をする(**人の判断 2**)。だめなら `fix/*` で直し、手順 3 からパッチでやり直す |
| 11 | 確認後 | 🧑 | Actions → `promote` を実行する(**人の判断 3**)。出すタグ・ビルド番号は実行の Summary に出る。GitHub Release の本文からビルド番号が読めなければ、ストアに何も送らずに止まるので、`build_number` を入力して実行し直す。iOS は、前の版が審査待ち・審査中のとき、または同じ版名がすでに App Store Connect にあるときも、何も送らずに止まる(審査中の版の番号を書き換えないため)。審査が終わるのを待つか取り下げてから、または新しいタグで実行し直す |
| 12 | 〃 | ⚙️ | iOS: 新機能の文面を入れて審査に提出する(承認されたら自動で段階的リリース)。Android: 本番トラックに昇格し、全員に公開する |
| 13 | 審査で却下されたら | 🤖🧑 | App Store Connect の却下理由を Claude に貼る。Claude が原因を調べ、修正の PR か返信の下書きを作る |

人の作業は、変更ごとに **Issue を書く・Approve**、リリース1回あたり **PR のマージ・実機確認・ボタン1回**。

## 4. ストアの公開状況とタグ

`main` に入ってもストアに出たとは限らない。どこまで進んだかは次で見る。

| 段階 | 見る場所 |
| --- | --- |
| テスト配信した | GitHub の Releases(`vX.Y.Z`。本文にビルド番号と配信先) |
| 審査中・公開中 | App Store Connect / Play Console |

`main` に、バージョン名を上げずにドキュメントだけの変更が入っても、`release.yml` はタグがあるので何もしない。

## 5. ストアの文面の置き場所

| ファイル | 内容 | 上限 |
| --- | --- | --- |
| `app/ios/fastlane/metadata/ja/release_notes.txt` | App Store「このバージョンの新機能」(日本語) | 4000字 |
| `app/android/fastlane/metadata/android/ja-JP/changelogs/default.txt` | Google Play「リリースノート」(日本語) | 500字 |
| `app/android/fastlane/metadata/android/en-US/changelogs/default.txt` | 同(英語) | 500字 |

App Store は日本語(`ja`)だけで載せる。英語の名前「Odekake」は App Store でほかのアプリに使われていて登録できなかったので、2026-12-07 に `app/ios/fastlane/metadata/en-US/` を消した。アプリの中の英語の表示(端末の言語が英語のとき)とホーム画面の名前 Odekake はそのまま。英語で載せ直すときは、ほかと重ならない名前(例: 「Odekake: Date Plans for Two」)にして `en-US/` を足す。Google Play は名前が重なっても登録できるので、英語の掲載を残す。

| `app/ios/fastlane/metadata/<言語>/subtitle.txt` | App Store のサブタイトル | 30字 |
| `app/ios/fastlane/metadata/<言語>/description.txt` | App Store の説明文 | 4000字 |
| `app/ios/fastlane/metadata/<言語>/keywords.txt` | [App Store のキーワード](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/)(半角のカンマ区切り) | 100バイト |
| `app/ios/fastlane/metadata/<言語>/privacy_url.txt`・`support_url.txt` | プライバシーポリシーとサポートの URL(下の Hosting のページ) | |
| `app/android/fastlane/metadata/android/<言語>/title.txt`・`short_description.txt`・`full_description.txt` | Google Play の名前・簡単な説明・詳しい説明 | 30字・80字・4000字 |

| `app/ios/fastlane/metadata/<言語>/promotional_text.txt` | App Store のプロモーション用テキスト(審査なしで変えられる) | 170字 |
| `app/ios/fastlane/metadata/copyright.txt`・`primary_category.txt`・`secondary_category.txt` | App Store の著作権・カテゴリ(`LIFESTYLE`・`TRAVEL`) | |
| `app/ios/fastlane/metadata/review_information/notes.txt` | App Store の審査へのメモ(英語。最初に Apple・Google でログインすることと、ペアの試し方) | 4000字 |
| `app/ios/fastlane/age_rating.json` | App Store の年齢制限の質問の答え | |
| `app/ios/fastlane/app_privacy_details.json` | App Store の「App のプライバシー」(集めるデータと使い道) | |
| `app/ios/fastlane/screenshots/<言語>/` | App Store のスクリーンショット(フォルダがあるときだけ送り、ストアのものと入れ替える)。いまは `ja` の 8 枚(1320×2868、6.9 インチ)。Webの海辺の絵と見出しをアプリ画面の外に配置し、`app/ios/fastlane/make_store_screenshots.py` で作る。`en-US` はない(英語の画面は撮っていない。ストア側で `ja` を使うか、英語の画面を撮って足す)。アプリは iPhone だけに対応する(`TARGETED_DEVICE_FAMILY = 1`。2026-12-07)ので、iPad のスクリーンショットは要らない。画面は縦長のスマホ向けに作っていて、iPad 向けに作り直す予定はないため。一度 iPad に対応して公開すると外せないので、出す前に決めた | |
| `app/android/fastlane/metadata/android/<言語>/images/` | Google Play のアイコン・フィーチャー グラフィック・スクリーンショット(フォルダがあるときだけ送る) | |

App Store の掲載の情報は、上のファイルが正で、`promote` で新機能の文面と一緒に送る(`app/ios/fastlane/Fastfile` の `store_info`)。審査に出さずに送るだけなら、`cd app/ios && bundle exec fastlane metadata version:<バージョン名>`。

- 審査の連絡先(名前・電話・メール)は個人の情報なので、リポジトリに置かずにシークレット `ASC_REVIEW_FIRST_NAME`・`ASC_REVIEW_LAST_NAME`・`ASC_REVIEW_PHONE`・`ASC_REVIEW_EMAIL` から入れる。登録していなければ送らない(App Store Connect にすでに入っているものが使われる)。
- 「App のプライバシー」は App Store Connect API で送れないので、手元で `cd app/ios && FASTLANE_USER=<Apple ID> bundle exec fastlane privacy` を実行する(パスワードと 2 ファクタ認証を聞かれる)。扱う情報を変えたときだけでよい。App Store Connect の画面(アプリのプライバシー)で手で入れてもよいが、そのときはこのファイルも同じ内容に直す。最初の公開は 2026-12-07 に画面で行った(このファイルの 9 種類。呼び名を「名前」、最寄り駅を「おおよその場所」として申告している)。
- 輸出の規制(暗号)は、`Info.plist` の `ITSAppUsesNonExemptEncryption`(`false`。HTTPS などの標準の暗号だけ)で答えている。
- 位置情報の使用目的の文言(`Info.plist` の `NSLocationWhenInUseUsageDescription`)は、アプリが現在地を使わなくても入れておく。地図の部品(Google Maps SDK)が位置情報の API を参照しているので、無いと App Store Connect の検証が ITMS-90683 の警告を出す。画面には出ない。
- 値段(無料)と配信する国は、App Store Connect で最初に 1 回だけ手で決める(fastlane の値段の設定は、いまの API では使えない)。

Google Play の名前・簡単な説明・詳しい説明は `promote` で本番に昇格するときに送る(`app/android/fastlane/Fastfile` の `listing`)。最初のリリースは手で作るので、そのときは Play Console に手で入力する。連絡先・プライバシーポリシーの URL・データ セーフティ・コンテンツのレーティングは API で送れないので、Play Console で手で入れる。

プライバシーポリシーとサポートのページは `firebase/hosting/` にあり、`deploy-backend.yml` が Firebase Hosting に出す。ストアに載せる URL は独自ドメインの `https://ode-kake.com/`。ドメインは Google Cloud(Cloud Domains)で取り、Cloud DNS の A・TXT のレコードで Hosting につないだ(2026-11-29)。もとの `https://odekake-techo.web.app/` も同じページを開くので、先に出した版の掲載は切れない。アプリの扱う情報やペア・アカウントの削除の決まりを変えたら、`privacy.html` と、App Store の「App のプライバシー」・Play の「データ セーフティ」も直す。

## 6. Claude による自動化

| 場面 | 仕組み | 内容 |
| --- | --- | --- |
| Issue の実装 | `implement.yml`(Issue に `@claude` とコメント)+ `.claude/skills/implement-issue/SKILL.md` | 実装・単体テスト・Android エミュレーターでの確認(スモークテストと、完了条件を確かめる `integration_test/<確かめる内容>_test.dart`、撮った画面を Claude が見る)をして、`dev` 向けの PR を作る。「先に聞いてほしい」項目が残っていれば、実装せずに Issue で質問する。手元でも `/implement-issue <番号>` で同じことができる |
| PR のレビュー | `pr.yml`(`anthropics/claude-code-action`)+ `.claude/skills/pr-review/SKILL.md` | 不具合・テストの漏れ・設計書との食い違い・完了条件を満たしているかを見る。直すべき問題があれば `needs-fix` を付けて、マージを止める。観点と重さの基準はスキルに書く。手元でも `/pr-review <番号>` で同じレビューができる |
| 指摘の自動修正 | `pr.yml` の `fix` + `.claude/skills/pr-fix/SKILL.md` | `needs-fix` が付いたら、`[要修正]` の指摘を 1 つずつ確かめる(コードを追う・落ちるテストを書く)。妥当なものだけ直してコミットし、ワークフローが `flutter analyze` / `flutter test` を通してから Claude の GitHub アプリのトークンで push する(再レビューが動く)。妥当でない・人の判断が要る指摘は、スレッドに理由を返して人に回す。続けて 2 回まで。`main` 向けの PR では動かない。手元でも `/pr-fix <番号>` で同じことができる |
| PR での依頼 | `claude.yml`(PR に `@claude` を付けてコメント) | 指摘の修正、テストの実行など。Claude は `flutter analyze` / `flutter test` を回して確かめてから PR のブランチに push する(`@claude flutter test を回して` で結果だけを返させることもできる)。許すコマンドは `pr.yml` の `fix` に合わせ、ラベルの付け外し・マージはしない。エミュレーターはないので、画面での確認はできない。動いている間に同じ PR で `@claude` と書くと、終わるまで待つ(待てるのは 1 つで、さらに書くと前の待ちが取り消される) |
| リリース準備 | `.claude/skills/release/SKILL.md`(`/release`) | 第3章の手順 4〜7。Claude Code(ターミナル・Web・アプリ)で実行する |
| リリース準備の定期実行 | Claude Code のルーティン(claude.ai/code の Routines) | 例: 隔週の月曜に `/release` を実行する。前回のタグから出す価値のある変更がなければ何もしない |
| 審査の却下・CI の失敗 | Claude Code で依頼 | 却下理由やログを渡すと、原因を調べて修正の PR を作る |

リリース準備を GitHub Actions ではなく Claude Code で動かすのは、Actions の `GITHUB_TOKEN` で作った PR では CI が動かないため。Claude Code ならユーザーとして PR を作るので、CI と Claude のレビューがそのまま動く。`implement.yml` は Actions の中で動くが、PR を `GITHUB_TOKEN` ではなく Claude の GitHub アプリのトークンで作る(作者は `claude[bot]`)ので、CI が動く。作者が自分でないので、Approve もできる。

Claude の GitHub アプリには、ワークフローのファイル(`.github/workflows/`)を書き換える権限がない([claude-code-action の FAQ](https://github.com/anthropics/claude-code-action/blob/main/docs/faq.md) の「Why won't Claude update workflow files when I ask it to?」。このリポジトリで実際に push を試してはいない)。`implement.yml`・`pr.yml` の `fix`・`claude.yml` の push はどれもこのアプリのトークンなので、ワークフローを変えるコミットは push できない。そのため、CI で動くファイル(`.github/workflows/`・`.github/actions/`・`.github/scripts/`)を変える Issue に `@claude` と書くと、Claude は実装せずに「人が直す」と Issue にコメントして終わり、`fix` もそれらへの指摘を人に回す(`.claude/skills/implement-issue/SKILL.md` 1 章、`.claude/skills/pr-fix/SKILL.md`)。人が直すか、手元の Claude Code(ユーザーの権限で push する)で `/implement-issue <番号>` を使う。

## 7. ホットフィックス

`dev` に、まだ出せない変更が入っているときに使う。`dev` がそのまま出せるなら、`fix/*` → `dev` → `/release`(パッチ)の通常の流れでよい。

1. `git switch -c hotfix/1.2.1 origin/main`
2. 修正し、`app/pubspec.yaml` のバージョン名をパッチで上げ、ストアの文面(第5章)を書く。`main` に PR を出す。
3. 人がマージする。その後は通常と同じ(`release.yml` → 実機確認 → `promote`)。
4. `sync-dev.yml` が修正を `dev` に戻す。衝突したら、手で `main` を `dev` にマージする。

## 8. 実機での確認(テスト配信のあと)

TestFlight / Play の内部テストから入れて、次を確かめる(10分ほど)。

- 起動する。ログインしたまま、前のバージョンの行きたい場所・予定・思い出が残っている(上書きインストール)
- ふたりの端末(または 2 つのアカウント)で、片方が保存した行きたい場所・予定・写真が、もう片方に届く
- 今回変えた機能を使う
- 誕生日を登録するとカレンダーとホームに出る。相手の端末にも届く
- 共有シート(Instagram・Google マップなどから保存)、写真の選択、端末カレンダーの読み取り、通知が動く
- ペアでないアカウントから、ペアのデータが見えない

## 9. 最初にやる設定(1回だけ)

### 9.1 GitHub

1. `main` から `dev` を作り、Settings → General → Default branch を `dev` にする。PR の向き先と、`@claude` の作業の起点が `dev` になる。
   - いまの `main` は README だけなので、最初の CI/CD の PR は `dev` に向けて出し、人が **Squash and merge** する(この時点ではまだ `merge.yml` の自動マージが `dev` にないため)。
2. Settings → General → Pull Requests で「Allow merge commits」と「Allow squash merging」を有効にしておく(既定のまま)。
3. ラベル `hold` と `needs-fix` を作る。
4. Claude の GitHub アプリ(https://github.com/apps/claude)をこのリポジトリに入れる。手元の Claude Code で `/install-github-app` を実行してもよい。
5. タグは最初のリリース(`v1.0.0`)で `release.yml` が付けるので、手で打たなくてよい。`/release` は前回のタグがなければ最初のリリースとして扱う。
6. Settings → Secrets and variables → Actions に、次のシークレットを登録する。

| シークレット | 中身 | 作り方 |
| --- | --- | --- |
| `CLAUDE_CODE_OAUTH_TOKEN` | Claude のトークン | 手元で `claude setup-token`。API キーを使う場合は `ANTHROPIC_API_KEY` にして、ワークフローの引数を `anthropic_api_key` に変える |
| `ASC_KEY_ID` / `ASC_ISSUER_ID` / `ASC_KEY_P8_BASE64` | App Store Connect API キー | App Store Connect → ユーザとアクセス → 統合 → App Store Connect API で「App Manager」のキーを作る。`.p8` は `base64 -i AuthKey_XXXX.p8` |
| `MATCH_GIT_URL` / `MATCH_PASSWORD` / `MATCH_GIT_BASIC_AUTHORIZATION` | iOS の証明書の保管先(fastlane match) | 9.2 |
| `ANDROID_KEYSTORE_BASE64` / `ANDROID_KEYSTORE_PASSWORD` / `ANDROID_KEY_ALIAS` / `ANDROID_KEY_PASSWORD` | Android のアップロード鍵 | 9.3 |
| `PLAY_SERVICE_ACCOUNT_JSON` | Google Play Developer API のサービスアカウント | 9.3 |
| `FIREBASE_SERVICE_ACCOUNT_JSON` | Firebase にデプロイするサービスアカウント | 9.4 |

7. 同じ画面の Variables に、準備ができた OS から `IOS_RELEASE` / `ANDROID_RELEASE` を `true` で登録する。登録するまで `release.yml` はその OS をビルドしない。Firebase の準備ができたら `FIREBASE_PROJECT_ID` を登録する(9.4)。登録するまで `deploy-backend.yml` は何もしない。
8. Settings → Actions → General → Workflow permissions は「Read repository contents and packages permissions」(読み取りのみ)にしてよい。どのワークフローも先頭で `GITHUB_TOKEN` を `contents: read` にし、書き込みが要るジョブ(`pr.yml` の `review` / `fix` / `merge`、`merge.yml`、`release.yml` の `publish`、`sync-dev.yml`、`implement.yml`、`claude.yml`。`deploy-backend.yml` は GitHub への書き込みをしない)だけがジョブの `permissions` で広げているので、この設定に左右されない。ワークフローを足すときも、先頭に `permissions: contents: read` を書き、要るジョブだけで広げる。

### 9.2 iOS の署名(fastlane match)

CI のマシンには Xcode のアカウントがないので、配布用の証明書とプロファイルを暗号化して別の非公開リポジトリに置き、CI はそこから読む。

1. 証明書の保管先にする非公開リポジトリを用意する(match はアプリごとにプロファイルを分けて入れる)。
2. 先に Apple Developer で App ID `com.watsuwo.odekake` と、共有シートの拡張の App ID `com.watsuwo.odekake.ShareExtension` を作り、App Store Connect でアプリを作る。Mac のリポジトリ直下で `bundle install && cd app/ios && bundle exec fastlane match appstore --app_identifier com.watsuwo.odekake,com.watsuwo.odekake.ShareExtension` を実行する(fastlane の `Gemfile` はリポジトリ直下にある)。リポジトリの URL と、暗号化のパスワード(= `MATCH_PASSWORD`)を聞かれる。Ruby は Homebrew などで 3.3 を入れる(macOS 標準の 2.6 では fastlane が動かない)。
3. `MATCH_GIT_BASIC_AUTHORIZATION` は、保管先のリポジトリを読める fine-grained トークンを使って `echo -n "watsuwo:<トークン>" | base64` で作る。
4. 手元で Xcode からアーカイブする場合は、これまでどおり自動署名のままでよい(CI だけビルド時に手動署名に切り替える)。

iOS のビルドに使う Xcode(= iOS の SDK。ほかの版は [versions.md](versions.md))は、`release.yml` の `ios` ジョブの `runs-on` で決まる(fastlane や Xcode のプロジェクトでは指定していない)。App Store Connect は、2027 年 4 月以降、iOS 27 SDK 以降(Xcode 27 以降)でビルドしたものしか受け付けない(ITMS-90725。期限までは警告だけで、アップロードはできる)。`macos-26` のイメージは Xcode 26.x までなので、Xcode 27 が入る `xcode-27` のイメージ(2026-10-15 から GA)を使う。次の Xcode のメジャー版が出たときも、同じように、そのイメージのラベルへ上げる([actions/runner-images](https://github.com/actions/runner-images) の `images/macos/` で確かめる)。

### 9.3 Android

1. このアプリ用のアップロード鍵を作る: `keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload`。鍵はリポジトリに入れず、なくさない場所に保管する。`base64 -i upload-keystore.jks` を `ANDROID_KEYSTORE_BASE64` に、パスワードとエイリアス(`upload`)を残りの3つに入れる。手元でリリースビルドするときは `app/android/key.properties`(git に入れない)に同じ値を書く。
2. **最初の1回は手で上げる**: 手元で `flutter build appbundle` した AAB を、Play Console の内部テストに手でアップロードして公開する(API ではアプリの最初のリリースを作れない。下書きのままのアプリには、API から下書きのリリースしか作れない)。
3. Google Cloud でサービスアカウントを作って JSON の鍵を作り、Play Console → ユーザーと権限 で招待して、このアプリのリリースの権限を与える。JSON をそのまま `PLAY_SERVICE_ACCOUNT_JSON` に入れる。
4. ここまで済んだら、変数 `ANDROID_RELEASE` を `true` にする。
5. **個人のデベロッパー アカウントの場合**、本番に出す前に「クローズド テストを12人以上で14日以上」続ける必要がある。そのあいだ `promote.yml` は `platform = ios` で実行する。条件を満たして本番へのアクセスが認められたら、`both` で使える。

### 9.4 Firebase

1. Firebase のプロジェクトを作り、**Blaze プラン**にする(Cloud Storage for Firebase と Cloud Functions に要る。無料枠は Blaze でも使える)。Google Cloud の「予算とアラート」で、月の予算(例: 500円)の通知を必ず設定する。
2. Authentication で「Google」「Apple」を有効にする(済み)。「匿名」は使わないので無効にする(docs/security.md)。アプリは最初の画面(00 ログイン)で Apple・Google のアカウントでログインする(`app/lib/data/firebase_account_service.dart`。docs/DESIGN.md「00 ログイン」)。入れ直したときも、同じアカウントでログインすれば前のデータに戻る。Firestore と Storage を作る(リージョンは `asia-northeast1`)。
   - Google: iOS は `Info.plist` の `GIDClientID` と URL スキーム(`GoogleService-Info.plist` の `CLIENT_ID`・`REVERSED_CLIENT_ID`)、Android は Firebase のアプリに署名の SHA-1 を登録したうえで、ウェブのクライアント ID(`googleServerClientId`)を使う。手元のデバッグ用の鍵の SHA-1 は登録済み。**アップロード鍵と Play のアプリ署名鍵の SHA-1 も、Firebase のプロジェクトの設定 → Android アプリに足し**、`flutterfire configure` で `google-services.json` を取り直す(足さないと、ストアの版で Google のログインが失敗する)。
   - Apple: iOS だけ(Firebase の `AppleAuthProvider` で標準のログイン)。`Runner.entitlements` に Sign in with Apple を入れてある。Apple Developer の App ID `com.watsuwo.odekake` で「Sign In with Apple」を有効にする(Xcode の自動署名なら、実機に入れるときに有効になる。match のプロファイルは作り直す)。Android で Apple のログインを出すには、Apple の Services ID と鍵を Firebase に入れる要がある(まだ)。
3. アプリをつなぐ: 手元で `dart pub global activate flutterfire_cli` → `cd app && flutterfire configure --project <プロジェクト ID> --platforms android,ios`。できた `android/app/google-services.json`・`ios/Runner/GoogleService-Info.plist` と、書き換えられた Android の Gradle のファイル・Xcode のプロジェクトをコミットする(これらは秘密ではない。守りはセキュリティルールで行う)。
   - アプリはネイティブの設定ファイル(上の 2 つ)からプロジェクトを読む(`app/lib/data/firebase_setup.dart` の `Firebase.initializeApp()`)。同時にできる `lib/firebase_options.dart` は使わないので、コミットしなくてよい(Web に出すときは `firebaseOverrides(docs, options: DefaultFirebaseOptions.currentPlatform)` と渡す)。
   - アプリが Firebase を使うのは、`--dart-define=USE_FIREBASE=true` を付けてビルドしたときだけ。付けなければ、これまでどおり端末の中(`SharedPreferences`)に保存する。手元で試すときは `flutter run --dart-define=USE_FIREBASE=true`。設定ファイルがないまま付けると、起動のときに `Firebase.initializeApp()` が失敗する。
   - ストアに出すビルドは、`release.yml` の `flutter build appbundle` と `flutter build ios` に `--dart-define=USE_FIREBASE=true` を付けて Firebase につないでいる。**端末の中に保存したデータは Firestore に移さない**(移す処理はない)ので、端末保存の版はストアに出さない。
4. デプロイ用のサービスアカウントを作る: Google Cloud → IAM と管理 → サービスアカウントで作り、ロール「Firebase 管理者」「Cloud Functions 管理者」「サービス アカウント ユーザー」「Cloud Build サービス アカウント」「Artifact Registry 管理者」を与え、JSON の鍵を作って `FIREBASE_SERVICE_ACCOUNT_JSON` に入れる。
5. 変数 `FIREBASE_PROJECT_ID` にプロジェクト ID を登録する。次に `main` に `firebase/` の変更が入ったとき(または Actions → `deploy-backend` → Run workflow)にデプロイされる。
6. 手元で試すときは、`cd firebase && npm ci && npm test`(Java 25 が要る。版は [versions.md](versions.md))。Functions だけなら `cd firebase/functions && npm ci && npm test`。
7. 招待コードでの参加は Cloud Functions の `joinPair`(`asia-northeast1`、呼び出し可能な関数)で行う。5. のデプロイで一緒に出る。アプリは関数を呼ぶので、Functions のデプロイが済むまで参加はできない(エラーの文が出る)。

### 9.5 地図(Google Maps)

1. Google Cloud で「Maps SDK for Android」「Maps SDK for iOS」を有効にし、それぞれに API キーを作る(済み。プロジェクト `odekake-techo` の「認証情報」)。
   - iOS のキーは Maps SDK for iOS だけに使え、バンドル ID `com.watsuwo.odekake` からだけ使えるように制限している。`app/ios/Runner/AppDelegate.swift` の `GMSServices.provideAPIKey` に入れる。
   - Android のキーは Maps SDK for Android だけに使えるように制限している。`app/android/app/src/main/AndroidManifest.xml` の `com.google.android.geo.API_KEY` に入れる。アプリでの制限(パッケージ名と署名の SHA-1)は、アップロード鍵と Play のアプリ署名鍵の SHA-1 がそろってから、デバッグ用の鍵の分と合わせて足す(足す前に足りない鍵で作ったビルドは地図が出なくなる)。
   - どちらのキーもアプリに入るので秘密ではない(守りは上の制限で行う)。モバイルの SDK で地図を出すのは無料。
2. 場所の検索(Places API)と住所からの位置の検索(Geocoding API)は従量課金なので使わない。位置は共有元の URL(Google マップの URL・ページに書かれた緯度経度)から Cloud Functions の `fetchPlacePreview` で読み取るか、場所の画面の「地図で位置を決める」で地図を押して決める。地図の画面の検索は、端末の住所検索(iOS の CLGeocoder・Android の Geocoder。`geocoding` パッケージ)を使う。無料で、キーも要らない。

### 9.6 費用の目安

非公開リポジトリでは、GitHub Actions の macOS のマシンは Linux の10倍の時間として数える(無料枠は月2000分)。iOS のビルドは1回15〜20分なので、無料枠でテスト配信できるのは月10回ほど。iOS のビルドは `main` に入れたとき(リリース)だけで、PR では動かさない。PR のチェック(Firebase のエミュレーターでのテストを含め数分)と Claude のレビューは Linux で動く。Firebase へのデプロイも Linux で動く。

エミュレーターも Linux で動かす(iOS シミュレータは macOS が要るので使わない)。目安は、`main` 向けの PR 1つの `e2e` が17分ほど(`dev` 向けの PR では動かさない)、Issue 1つの `implement.yml` が30〜60分(Claude の作業の長さによる)。非公開リポジトリの Linux のマシンは 2 コア・8GB なので、`e2e` の大半は準備にかかる(キャッシュなしの目安: Gradle のビルド 8 分、SDK のイメージと NDK の用意 4 分、ディスクの片付け 1 分、エミュレーターの起動 1 分、スモークテスト 2 分)。Gradle と SDK のキャッシュは、成功した実行のあとにできる。PR のキャッシュはその PR の中でしか使えず、PR をまたいで使えるのは `dev` で作ったもの(`implement.yml` の実行)だけ。Issue から PR まで1件あたり Linux で1時間前後なので、他の CI と合わせて月20〜30件ほどが無料枠に収まる。

## 10. 後回しにしたこと

| 項目 | 内容 |
| --- | --- |
| スクリーンショットの自動化 | `integration_test/` で撮った画面を fastlane の `screenshots/`(Android は `metadata/android/<言語>/images/`)に置く。置けば `promote` で送られる。macOS の時間がかかるので、画面が変わったときだけ手動で実行するワークフローにする |
| Android の段階的公開 | いまは最初から全員に出す。利用者が増えたら、`promote` で一部(例: 20%)に出し、クラッシュ率を見て割合を上げる形に戻す。クラッシュの収集(Crashlytics など)を入れてから |
| 開発用の Firebase | いまは本番のプロジェクト 1 つだけ。利用者が増えたら、開発用のプロジェクトを作り、`dev` に入ったら開発用にデプロイし、アプリのデバッグビルドは開発用につなぐ |
| ブランチの保護 | GitHub Pro にするか公開リポジトリにすれば、`main` / `dev` を「PR 必須・Approve 必須・`check` / `review` 必須(`main` は `e2e` も)」にできる。そのときは `merge-if-approved.sh` を GitHub の auto-merge に置き換えられる |
| 招待コードの総当たり対策 | `joinPair` は回数の制限をしていない(コードは 31 種類の文字で 6 桁)。利用者が増えたら App Check を入れ、コードに期限を付ける |
| 写真の上げ直し | Firebase につないだ版で、写真を Storage に上げられなかったとき(圏外が長いなど)、上げ直さない。自分の端末には残るが、相手には見えない。上げ直しの待ち行列を作る |
| iOS シミュレータでの確認 | Issue の実装の確認は Android エミュレーターだけ。iOS だけの処理(共有シート拡張・Apple ログイン)は実機確認(第8章)で見る。macOS のマシンの時間に余裕ができたら、`implement.yml` に iOS シミュレータを足す |
