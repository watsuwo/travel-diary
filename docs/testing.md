# テストの分け方

テストは層に分ける。層ごとに「何を確かめるか」「本物と偽物のどちらを使うか」「いつ動くか」を決めておき、テストを足すときはこの表で置き場所を選ぶ。どの変更にどのテストを求めるかは `pr-review` スキルの 2.7。

```mermaid
flowchart TB
  subgraph PR["PR ごと (check)"]
    U["ユニット<br/>app/test・偽物"]
    FB["Firebase のユニット<br/>ルール・Functions・週末の案"]
    CR["収集のユニット<br/>crawler/test"]
    AD["管理画面<br/>admin/test・型・ビルド"]
  end
  subgraph Main["main 向けの PR・かみ合わせが変わった PR・手動 (e2e)"]
    IT["結合<br/>本物の SDK とエミュレーター"]
    SM["E2E (スモーク)<br/>端末で一周"]
  end
  Tour["画面ツアー<br/>手動だけ"]
  U --> IT
  FB --> IT
  IT --> SM
```

上ほど速くて数が多く、下ほど本物に近くて数が少ない。同じことを 2 つの層で確かめない(下の「どの層に書くか」)。

| 層 | 場所 | 確かめること | Firebase | 動かし方 | CI |
| --- | --- | --- | --- | --- | --- |
| ユニット | `app/test/` | ロジック (日付・提案・記念日)、保存データの形、状態の変わり方、画面の操作と表示 | 偽物 | `flutter test` | PR ごと (`check / check`) |
| Firebase のユニット | `firebase/tests/`・`firebase/functions/src/**/*.test.ts`・`firebase/functions/src/suggestion/*.emulator.ts`・`firebase/functions/src/consoles/*.emulator.ts` | セキュリティルールの許す・拒む (ペアでない人・ログインしていない人を含む)、Cloud Functions の判定 | ルールはエミュレーター、Functions は判定だけ (週末の案と管理画面の関数は、Firestore を読み書きするのでエミュレーター) | `cd firebase && npm test`、`cd firebase/functions && npm test`、`cd firebase && npm run test:suggestion` | PR ごと (`check / backend`) |
| 結合 | `app/integration_test/firebase_emulator_test.dart` | アプリの Firebase の部分を本物の SDK でエミュレーターにつないだときに、ルール・joinPair・サーバーの時刻・Storage とかみ合い、相手の変更が届くこと。通知の Functions が、まとめる・夜は朝まで取っておく、をすること(実際の送信はエミュレーターにないので、Functions が書く文書を見る) | 本物 (Local Emulator Suite) | 下の「結合テストの動かし方」 | main 向けの PR、かみ合わせが変わった dev 向けの PR、手動 (`e2e`) |
| 収集のユニット | `crawler/test/*.test.ts`・`crawler/test/*.emulator.ts` | 取り出し・確かめ・天気の読み方・駅の CSV。Firestore への書き込み (確認待ちで足す・会期が変わったら確認待ちに戻す・重なりを足さない) と毎日の巡回 | 取り出しは偽物、書き込みはエミュレーター | `cd crawler && npm test`、`cd firebase && npm run test:crawler` | PR ごと (`check / crawler`) |
| 管理画面 | `admin/test/*.test.ts` | 日付の書き方・休館日の入力・リンクを http・https に絞ること。型 (関数の返す形) とビルド。画面の動きは手元のエミュレーターで確かめる ([consoles.md](consoles.md) の「手元で動かす」) | 使わない | `cd admin && npm run typecheck && npm test && npm run build` | PR ごと (`check / admin`) |
| E2E (スモーク) | `app/integration_test/smoke_test.dart` | 端末の上で、起動から主な画面を一周して落ちないこと | 偽物 | `flutter drive` (ファイルの先頭のコメント) | 結合と同じ (`e2e`)。Issue から作る PR は `implement.yml` |
| 画面ツアー | `app/integration_test/screen_tour_test.dart` | 見本のデータで主な画面を開いて撮る (見た目の確認用。地図は本物) | 偽物 | `flutter drive` (ファイルの先頭のコメント) | 手動。CI では動かさない |
| 画面カタログ | `app/integration_test/catalog/` | 見本のデータで 136 画面を ID ごとに撮る (見た目を作り替えたときの見比べと、ストアのスクリーンショットの素材) | 偽物 | `flutter drive` (フォルダの `README.md`) | 手動。CI では動かさない |

## CI で流すもの

dev 向けの PR では、変わった場所に関わるチェックだけを流す (`check.yml` の `changes`、決め方は `.github/scripts/changed-areas.sh`)。main 向けの PR・リリース・デプロイの前では、全部を流す。迷うものは流す側に倒す。

| 変わった場所 | 流すもの |
| --- | --- |
| `app/` | アプリ (`check / check`) |
| `firebase/` | Firebase (`check / backend`) |
| `crawler/`、`firebase/` のルール・索引・エミュレーターの設定 | 収集 (`check / crawler`) |
| `admin/`、`firebase/functions/src/consoles/` (管理画面の関数の返す形) | 管理画面 (`check / admin`) |
| `app/lib/data/`・`app/lib/domain/models.dart`・`app/pubspec.*`・`app/integration_test/firebase_emulator_test.dart`・`firebase/*.rules`・`firebase/functions/` | 上に加えて、結合テストとスモーク (`e2e`、22 分ほど) |
| `.github/` | 全部 |
| 文書だけ (`docs/` など) | どれも流さない |

結合テストを dev 向けの PR でも流すのは、偽物では分からない食い違いを、リリースの前でなく、変えた PR で見つけるため (2026-12-03 に、関数が見るバケットと結合テストのバケットの違いを、変えた PR の中で見つけた)。自動マージ (`merge-if-approved.sh`) は、流したチェックがすべて成功し、どれを流すかを決める `check / changes` が成功していることを求める。

## 見直し (2026-12-03)

テストのやり方を、時間と見つかる不具合の両方から見直した。

- 層の分け方はこのままでよい。ユニットは 433 件で、CI では 2 分ほど (いちばん長いのはウィジェットテストで、1 件 0.3〜4 秒)。同じことを 2 つの層で確かめていない
- 何を出すかの判断 (ホームに出すもの・場所の行った日など) は `lib/domain` にあるので、条件の組み合わせはドメインのユニットテスト (`home_view_test.dart`・`planning_test.dart`) で確かめる。ウィジェットテストは、押すと表示が変わる・画面がつながる、を確かめる側に寄せ、条件の組み合わせを画面で全部たどらない
- 変えたこと: dev 向けの PR は変わった場所のチェックだけを流す。アプリと Firebase のかみ合わせが変わった PR では、結合テストも流す (上の「CI で流すもの」)

## 偽物 (テストダブル) とは

テストのときだけ、本物の部品の代わりに差し込む同じ形の作り物。ユニットテストは端末もネットワークも使わないので、すべて偽物にする。主なものは `app/test/support/fakes.dart` にある。

| 本物 | 偽物 |
| --- | --- |
| 保存先 (端末・Firestore) | `MemoryAppRepository` (メモリに持つだけ) |
| Firestore (`FirestoreAppRepository` のユニットテストだけ) | `FakeFirebaseFirestore` (パッケージ `fake_cloud_firestore`) |
| 端末カレンダー・顔認証・地図・共有シート・写真の選択 | `FakeCalendarSource`・`FakeAuthenticator`・`FakeMapView` など |
| 時計 | 2024-05-01 (水) 10:00 に固定 (`fixedToday`) |

偽物は本物の動きを全部は真似ない。たとえば `fake_cloud_firestore` は、セキュリティルールを効かせず、`hasPendingWrites` (書き込みがまだサーバーに届いていない) がいつも `false`。そのため「Firebase とかみ合うか」はユニットテストでは確かめず、結合テストに置く。
実際に、`users/{uid}` の購読に `includeMetadataChanges` がなく、ペアを作ったあと相手の変更が届かない不具合は、偽物では通り、結合テストで見つかった (2026-11-26)。

## どの層に書くか

- Firebase がなくても決まること (計算・並べ替え・文言・エラーコードの置き換え) → ユニット
- 画面で押して、表示が変わること → ユニット (ウィジェットテスト)。保存先は `MemoryAppRepository`
- ルールで許すか拒むか、1 つずつの条件 → Firebase のユニット (`firebase/tests/`)。わざと悪い書き込みをする人 (EVE) もここ
- アプリが書く形がルールに通るか、相手に届くか、joinPair・サーバーの時刻・Storage が絡むこと → 結合
- 端末の上で画面を通して落ちないか → E2E

同じことを 2 つの層で確かめない。結合テストで確かめることは、偽物の Firestore で書き直さない (二重に直すことになり、偽物の側は本物と食い違っても通ってしまう)。

## 他の人のデータが見えないこと

ふたりのデータが、ほかの人 (ペアでない人・別のペアに入っている人・ログインしていない人) に見えないことは、2 つの層で確かめる。

| 層 | テスト | 確かめること |
| --- | --- | --- |
| Firebase のユニット | `firebase/tests/firestore.rules.test.ts` の「他の人のデータは見えない」、`storage.rules.test.ts` | ペアの下のどの置き場所も、1 件ずつ読む・一覧・ペアをまたぐ検索 (collectionGroup)・書く・消すが拒まれる。ペアの一覧・ほかの人の users も読めない。users の pairId を書き換えても入り込めない。写真の読む・一覧・消す・上書きも拒まれる |
| 結合 | `app/integration_test/firebase_emulator_test.dart` の「別のペアの人のアプリには…」 | 本物のアプリの組み立てで、別のペアの人の画面にこちらのデータが流れない。その人が本物の SDK で直接読もうとしても、サーバーが拒む |

- ペアの下に新しい置き場所 (コレクション) を足したら、両方のテストの一覧 (`COLLECTIONS`・`for (final c in [...])`) に足す
- 拒まれることを確かめるテストは、確かめ方を間違えていても通ってしまう。そのため次の 2 つを守る
  - ルールを変えたら、わざと穴を開けて (例: `allow read: if signedIn();`) テストが落ちることを一度確かめる
  - 同じテストの中で、ペアの人には読めること (`assertSucceeds`) も確かめ、ルールが全部を拒んでいるせいで通っているのではないことを示す

## 結合テストの動かし方

端末 (iOS シミュレーター・Android エミュレーター) を起動しておき、`firebase/` で動かす。エミュレーターの起動・Functions のビルド・テスト・後片付けまでを 1 つでやる。

```sh
cd firebase
npm ci && npm --prefix functions ci   # はじめてのときだけ
DEVICE=<デバイス ID> npm run test:app  # デバイス ID は flutter devices で見る
```

- エミュレーターは Java 25 が要る (21 以上なら動く。版は [versions.md](versions.md))。プロジェクトは `demo-odekake` (`demo-` で始まるので、本物のプロジェクトには触れない)
- 端末 2 台の代わりに、名前の違う Firebase アプリを 2 つ (さき・けんた) 立て、それぞれ匿名でログインする (アプリの 00 ログインは Apple・Google だが、エミュレーターでは匿名で代わりにする)。テストごとにエミュレーターのデータを消す
- 書き込みがルールで拒まれると `writeErrors` に入り、テストの終わりに落ちる。アプリが書く形がルールに合っていることも、ここで確かめている
- iOS の `firebase_storage` は、エミュレーターにつないだかをバケットごとにしか覚えないので、テストではアプリごとにバケットを変えている (本番は 1 つのアプリなので起きない)

### アプリを手でエミュレーターにつなぐ

本番のデータに触れずに、ペアリングや同期を手で試せる。

```sh
cd firebase && npm run emulators                      # 起動したままにする
cd app && flutter run --dart-define=USE_FIREBASE=true --dart-define=USE_FIREBASE_EMULATOR=true
```

シミュレーターを 2 台立ててそれぞれで動かすと、ふたりで使う流れを試せる。

## 公開紹介サイト

`scripts/audit_site_seo.py` はPython標準ライブラリだけで実行できる。ソースの検査は引数なし、公開後のHTTP検査は `--live`。PRと週次検査は `site-seo.yml`、対象・制限・月次のSearch Console確認は [seo.md](seo.md) を参照。アプリやFirebaseの結合テストとは独立して実行する。
