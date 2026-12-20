# 画面カタログの撮影 (144 画面)

見本のデータでアプリの画面を ID ごと (A01, H01 ...) に撮る。見た目を作り替えたときの見比べと、ストアのスクリーンショット (`app/ios/fastlane/make_store_screenshots.py`) の素材に使う。CI では動かさない。

| ファイル | 撮る画面 |
| --- | --- |
| `all_test.dart` | 下の全部を 1 回で |
| `a_test.dart` | A (ログイン・ペアリング) と H (ホーム) |
| `p_test.dart` | P (行きたい) |
| `c_test.dart` | C (カレンダー) |
| `m_test.dart` | M (アルバム = 思い出) と R (記録) |
| `ws_test.dart` | W (イベント) と S (設定) |
| `support.dart` | 見本のデータ・偽物・撮る道具 (`Cat`) |

`app/test/support/fakes.dart` と `lib/` の公開部品を使う。撮るために `lib/` は変えない。

## 撮り方 (iOS シミュレーター iPhone 18 Pro。1206x2622)

```
xcrun simctl create "iPhone 18 Pro catalog" "iPhone 18 Pro"   # 作ってあれば不要
xcrun simctl boot <UDID>
cd app
SHOT_DIR=<出力先> flutter drive -d <UDID> \
  --driver=test_driver/integration_test.dart --target=integration_test/catalog/all_test.dart
```

`<出力先>/<ID>.png` が書き出される。一部だけなら `--target=integration_test/catalog/p_test.dart` のように分けて指定するか、`--dart-define=CATALOG_ONLY=H01,P01` で ID を指定する (指定した ID だけを撮る)。
全部で約 11 分 (ビルドは別。初回は SwiftPM の取得でさらに数分から十数分)。

ストアのスクリーンショットは、撮ったフォルダを渡して作る。Python 3 と Pillow、Google Chrome を使う。Chrome の場所が macOS の標準と違う場合は環境変数 `CHROME` に実行ファイルのパスを指定する。

日本語版の素材は掲載順に H01、P01、C01、P16、W01、M26、M11、R01。1206×2622 の撮影画像と紹介サイトの `firebase/hosting/assets/coast.svg` から、1320×2868 の PNG を8枚出力する。差し替えるときは出力先に古いファイルが残っていないかも確認する。

```
python3 app/ios/fastlane/make_store_screenshots.py <出力先>
```

## 作り
- 1 つの ID = 1 つのテスト (独立していて、1 つ失敗しても残りは撮れる)。失敗は `Failure in method: <ID>` で出る。
- 画面の見た目 (色・形・アイコン・部品の種類) を作り替えても動くよう、Key・表示される文字・ツールチップ (編集・削除・次の月) で探す。下のタブは文字 (ホーム・カレンダー・行きたい・アルバム・記録・設定) で、いちばん下にあるものを押す。
- 「いま」は 2026-11-26 (木) 10:00 に固定 (`catalogNow`)。地図は本物の Google マップ (タイルを待つので数秒かかる)。

## 注意
- A06・A07 の招待コードは毎回ランダム (見比べでは無視する)。
- 地図の画面は、通信の具合でタイルの描き方が少し変わる。DEBUG の帯が写る (ストアのスクリーンショットでは消している)。
- M08・M09・M22・M23・M31 (アルバムの思い出の地図・写真の並び) は 2026-12-19 に画面ごとなくした。行った場所の地図は R03 (記録の全画面の地図。2026-12-20)。M10 (写真を大きく見る) は思い出の詳細から開く。
- Key が消えたり文言が変わったりすると、その ID が `Failure in method` になる。そのときはこのフォルダのテストを直す。
