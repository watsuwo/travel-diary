# 使うソフトウェアの版

アプリ・バックエンド・CI で使うソフトウェアの版と、その決め方。版を変えたら、この表も同じ PR で直す。

## 決め方(2026-12-02)

- **LTS があるもの(Node.js・Java)は、最新の LTS** を使う。ただし、動かす先(配備先)が GA で対応している版までにする
- **LTS がないもの(Flutter・Ruby・Gradle など)は、最新の安定版** を使う
- LTS でないリリース(Node の奇数版など)は使わない
- 版は、1 つのものを 1 か所で決め、ほかはそこから読む。CI の `setup-*` に書く版と、ここの表がそろっていること
- 上げ方は下の「版の上げ方」。メジャー版を上げるときは、手元でビルド・型・テストを通してから PR にする

## 一覧

| ソフトウェア | 版 | 決めている場所 | 備考 |
| --- | --- | --- | --- |
| Node.js(収集・管理画面・手元) | **26**(LTS「Lithium」。2026-10-28 から。保守は 2029-04-30 まで) | `crawler/package.json` の `engines.node`、`check.yml`(`crawler`・`admin`)・`crawl-events.yml` の `setup-node` | `crawler/` は TypeScript を Node でそのまま動かす |
| Node.js(Cloud Functions) | **24**(LTS。保守は 2028-04-30 まで) | `firebase/functions/package.json` の `engines.node`(これが本番の実行環境を決める)。`deploy-backend.yml`・`check.yml` の `backend`・`pr.yml` の e2e・`claude.yml` の `setup-node` も合わせる | Cloud Functions で Node 26 はまだ beta(firebase-tools の `nodejs26`)なので、GA の最新の 24 にしている。26 が GA になったら 26 に上げる |
| Java(JDK) | **25**(LTS。Temurin。2030-09 まで) | `check.yml`・`pr.yml`・`release.yml`・`.github/actions/android-emulator/action.yml` の `setup-java` | Firebase のエミュレーターと Gradle を動かす。エミュレーターは 21 以上が要る |
| Android アプリの Java の言語水準 | 17 | `app/android/app/build.gradle.kts`(`sourceCompatibility`・`targetCompatibility`・`jvmTarget`) | アプリのバイトコードの水準で、JDK の版とは別。Flutter のひな形と同じ。上げる理由がなければ変えない |
| Flutter | **3.50.1**(stable。Dart 3.14) | `app/pubspec.yaml` の `environment.flutter`。CI は `flutter-version-file` でここを読む | 上げるのはここだけ(`pubspec.lock` は `flutter pub get` で更新する) |
| Ruby | **4.0**(LTS はなく、最新の安定版) | `release.yml`・`promote.yml` の `ruby-version` | fastlane 用。4.0 で fastlane の読み込みを確かめてある |
| fastlane | 2.242(`~> 2.242`) | `Gemfile`・`Gemfile.lock` | |
| Gradle | 9.9.3 | `app/android/gradle/wrapper/gradle-wrapper.properties` | |
| Android Gradle Plugin | 9.5.3 | `app/android/settings.gradle.kts` | |
| Kotlin | 2.4.21 | `app/android/settings.gradle.kts` | |
| Google サービスの Gradle プラグイン | 4.6.0 | `app/android/settings.gradle.kts` | |
| Android の SDK(compile・min・target) | Flutter の既定 | `app/android/app/build.gradle.kts` の `flutter.compileSdkVersion`・`minSdkVersion`・`targetSdkVersion` | Flutter の版を上げると、これも変わる |
| Xcode(iOS の SDK) | **27** | `release.yml` の `ios` ジョブの `runs-on: xcode-27` | App Store は 2027-04 から iOS 27 SDK 以降が必須(ITMS-90725)。[release-flow.md](release-flow.md) の 9.2 |
| iOS の最低対応 | 15.0 | `app/ios/Runner.xcodeproj/project.pbxproj` の `IPHONEOS_DEPLOYMENT_TARGET` | |
| CI のマシン | `ubuntu-latest`(現在 Ubuntu 26.04 LTS) | 各ワークフローの `runs-on` | iOS のビルドだけ `xcode-27` |
| firebase-tools | 15.37.0 | `firebase/package.json`(版を固定する。CI も手元もこれを使う) | |
| TypeScript | 7.0.2 | `firebase/`・`firebase/functions/`・`crawler/`・`admin/` の `package.json` | 4 つともそろえる |
| `@types/node` | 実行する Node に合わせる(`firebase/`・`crawler/`・`admin/` は 26、`firebase/functions/` は 24) | 各 `package.json` | |
| Vite・React(管理画面) | 8.4・19 | `admin/package.json` | |
| GitHub Actions | `actions/checkout` 7・`setup-node` 7・`setup-java` 6・`cache` 6・`upload-artifact` 7・`subosito/flutter-action` 2・`ruby/setup-ruby` 1・`anthropics/claude-code-action` 1 | `.github/workflows/`・`.github/actions/` | 認証情報に触れる `google-github-actions/auth`(3.0.0)は、タグでなくコミットに固定する |

アプリや Functions のライブラリ(`pubspec.yaml`・`package.json` の `dependencies`)は、この表に入れない。それぞれのファイルが正。

## 版の上げ方

1. 公式で最新を確かめる。Node は <https://nodejs.org/en/about/releases/>、Java は <https://adoptium.net/>、そのほかは [endoflife.date](https://endoflife.date/)。Cloud Functions の対応は、`firebase-tools` の `lib/deploy/functions/runtimes/supported/types.js`(`nodejs26` の `status` が `GA` になったか)
2. 上の表の「決めている場所」を直す。同じ版を書いた箇所は `git grep` で探す(コメント・文書にも書いてある)
3. 手元で、次を通す。エミュレーターを使うものは、手元のエミュレーターとぶつかるので CI に任せてよい
   - アプリ: `cd app && flutter analyze && flutter test`。Android の道具を上げたときは `flutter build apk --debug`(JDK は表の版)
   - Node: `cd firebase && npm run typecheck`、`cd firebase/functions && npm test`、`cd crawler && npm run typecheck && npm test`、`cd admin && npm run build && npm test`
   - fastlane: 作業用の場所に `Gemfile` と `Gemfile.lock` を写し、`bundle install` のあと `bundle exec fastlane lanes` を `app/ios`・`app/android` で動かして、`Fastfile` が読めることを確かめる
4. PR を出す。CI(`check.yml`)が通ること。`release.yml`・`promote.yml` は PR では動かないので、次のリリースの前に `release.yml` を手動で `dry_run` で動かして、ビルドと署名が通ることを確かめる
5. LTS が切り替わる時期(Node は毎年 10 月)に、この表を見直す。Cloud Functions の対応が追いついたら、Functions の Node も上げる
