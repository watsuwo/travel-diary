# 設計の文書の一覧

どの文書に何が書いてあるか。まず [architecture.md](architecture.md) で全体をつかみ、知りたいところの文書に進む。

## 文書のつながり

```mermaid
flowchart TB
  PRODUCT["PRODUCT.md<br/>何を・だれに・なぜ"]
  DESIGN["DESIGN.md<br/>見た目・画面・通知"]
  glossary["glossary.md<br/>用語集"]
  arch["architecture.md<br/>全体の構成・主な流れ"]
  data["data-model.md<br/>データの設計"]
  fn["functions.md<br/>関数の一覧・状態の移り変わり"]
  sec["security.md<br/>守り"]
  ev["event-collection.md<br/>イベントの収集"]
  con["consoles.md<br/>運営の管理画面"]
  test["testing.md<br/>テストの分け方"]
  rel["release-flow.md<br/>ブランチ・リリース・CI"]
  ver["versions.md<br/>使うソフトウェアの版"]

  PRODUCT --> DESIGN
  PRODUCT --> arch
  DESIGN --> glossary
  arch --> data
  arch --> fn
  arch --> ev
  ev --> con
  con --> sec
  data --> sec
  fn --> sec
  ev --> sec
  sec --> test
  test --> rel
  rel --> ver
```

## 一覧

| 文書 | 中身 | 読むとき |
| --- | --- | --- |
| [PRODUCT.md](PRODUCT.md) | コンセプト・ペルソナ・機能・イベント・システム構成を選んだわけ・収益・プライバシー・ロードマップ | 機能を足す・やめるとき |
| [seo.md](seo.md) | 紹介サイトの検索意図・技術SEO・Search Console・定期監査 | 公開ページを更新するとき・検索流入を確認するとき |
| [DESIGN.md](DESIGN.md) | 色・フォント・形、画面の構成と遷移、各画面の決まり、通知の一覧 | 画面や文言を作る・直すとき |
| [glossary.md](glossary.md) | アプリの文言で使う言葉 | 文言を足す・変えるとき |
| [architecture.md](architecture.md) | システム構成の図、主な流れ(ペアになる・保存・イベント・収集)、ディレクトリ、ワークフロー | はじめて読むとき・部品の関係を知りたいとき |
| [data-model.md](data-model.md) | Firestore のコレクションの図と項目、だれが読み書きできるか、索引、Storage、データの寿命 | データの項目やルールを変えるとき |
| [functions.md](functions.md) | Cloud Functions の一覧(入力・返り値・回数の上限)、ペア・イベントの状態の移り変わり | 関数を足す・直すとき |
| [security.md](security.md) | 想定する攻撃と、ルール・関数・アプリ・収集のどこで何を守っているか、コンソールでの設定 | ルールや関数を変えるとき(変えたら一覧も直す) |
| [odekake-history.md](odekake-history.md) | イベント(はじめは週末の案)のもとになった odekake を取り込んだ経緯、持ち込んだもの・持ち込まなかったもの | イベントの収集と管理画面の決めたわけを知りたいとき |
| [event-collection.md](event-collection.md) | イベントの収集の日程・巡回先の足し方・取り出し・運営の確認・一覧に出す決まり | 収集を直す・巡回先を足すとき |
| [consoles.md](consoles.md) | 運営の管理画面の画面・仕組みの図・関数 `adminConsole` の中身・運営の足し方・手元での動かし方 | 管理画面を直す・運営を足すとき |
| [testing.md](testing.md) | テストの層と置き場所、偽物の使い方、結合テストの動かし方 | テストを足すとき |
| [release-flow.md](release-flow.md) | ブランチ・PR・リリース・ストアの掲載、Claude による自動化 | PR を出す・リリースするとき |
| [versions.md](versions.md) | Node・Java・Flutter・Ruby・Xcode などの版と、その決め方・上げ方 | 版を上げる・環境を作るとき |

## 書き方

- 正はコード。文書は見取り図と決めたわけを書く。コードを変えたら、関わる文書も同じ PR で直す
- 図は Mermaid で書く(GitHub がそのまま描く)。画面のラフは DESIGN.md の文字の図と、デザインキャンバスにある
- 日付は「2026-11-30」の形。決めたことには決めた日を添える

紹介サイトの構成と文言を変更するときは、[公式サイトの参考調査と再設計](website-design-review.md)も参照する。
