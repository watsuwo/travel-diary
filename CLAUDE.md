# travel-diary

## 設計の文書

文書の一覧は `docs/README.md`。全体の構成は `docs/architecture.md`、データの形とだれが読み書きできるかは `docs/data-model.md`、関数の一覧と状態の移り変わりは `docs/functions.md`。
コレクション・項目・ルール・関数を変えたら、同じ PR でこれらの図と表も直す。図は Mermaid で書く。
使うソフトウェアの版 (Node・Java・Flutter・Ruby・Xcode など) と決め方は `docs/versions.md`。版を変えたら、同じ PR でその表も直す。

## Flutter / Dart

公式ガイド (https://docs.flutter.dev/ai/get-started) の設定。`dart-flutter` プラグイン (Dart and Flutter MCP サーバーとスキル) は
`claude plugin marketplace add flutter/agent-plugins` と `claude plugin install dart-flutter@dart-flutter` で入れる。

### Proactive Flutter Hot Reload (flutter/agent-plugins の rules/flutter-hot-reload.md)

`app/lib/` 以下の `.dart` を編集したら、次のとおりにする。

1. 飛ばす場合: `lib/` の外 (`test/**`、`integration_test/**` など) の編集と、コメント・docstring・空白だけの変更では、hot reload / hot restart をしない。
2. 実行中のアプリは、Dart MCP サーバーの `dtd` ツール (または `list_running_apps` / `vm_service`) で探してつなぐ。
3. UI の widget (StatefulWidget の `build` を含む) や単純なメソッドの変更は、`hot_reload` ツールをすぐ実行する。
   基本のロジック・状態の初期化 (`initState` など)・グローバル/static な状態・`main()` を変えたときは `hot_restart` を実行する。

## Firebase

公式ガイド (https://firebase.google.com/docs/ai-assistance/agent-skills) の設定。`firebase` プラグイン (Firebase MCP サーバーとスキル) は
`claude plugin marketplace add firebase/agent-skills` と `claude plugin install firebase@firebase` で入れる。

- `firebase.json` はリポジトリ直下ではなく `firebase/` にある。MCP は起動したディレクトリを見るので、使う前に `set_project_directory` で `firebase/` を指す。
- プロジェクト ID は `odekake-techo`。`.firebaserc` はないので、CLI では `--project odekake-techo` を付ける。
- セキュリティの前提 (アプリを通さずサーバーを直接呼ばれる App-to-Backend 攻撃) と、どこで何を守っているかは `docs/security.md`。ルールや関数を変えたら、そこの一覧とテストも直す。
- 脆弱性の確認には、Anthropic 公式のプラグインを使う (`.claude/settings.json` でプロジェクトに入れてある)。
  - `claude-security`: コード全体や、ブランチの変更を、エージェントが調べて確かめる (`/claude-security`)。使う量が多いので、決まったときには流さず、頼まれたときだけ流す (リリースの前にも流さない)。
  - `security-guidance`: 編集のたびに、インジェクション・XSS・SSRF・秘密の値の書き込みなどを警告する。
  - Firestore・Storage のルールは `firebase:firebase-security-rules-auditor` スキルでも見る。
- テストは、ユニット (偽物、`flutter test`) と結合 (Firebase Local Emulator Suite、`cd firebase && DEVICE=<ID> npm run test:app`) に分ける。分け方と置き場所は `docs/testing.md`。

## UI / UX

画面の設計・レビューには次のスキルを使う。プラグインは `.claude/settings.json` でプロジェクトに入れてある。

- `mobile-design` (`.claude/skills/`): タッチ・アクセシビリティ・ナビゲーション・オフラインの観点。画面を足す・直すときにまず使う。
- `ui-ux-pro-max` プラグイン (https://github.com/nextlevelbuilder/ui-ux-pro-max-skill): 色・文字・UX のガイドラインをローカルのデータから引く (Python 3 で動く。通信はしない)。
  手で入れるなら `claude plugin marketplace add nextlevelbuilder/ui-ux-pro-max-skill` と `claude plugin install ui-ux-pro-max@ui-ux-pro-max-skill --scope project`。
  Flutter の実装の注意は `--stack flutter`、UX の観点は `--domain ux` で引く。
- `ui-writing` プラグイン (https://github.com/pokutuna/claude-plugins の `ui-text` スキル): 日本語の UI 文言 (ボタン・見出し・説明・エラー・通知) を書く・直すときの決まり。文言 (`app/lib/l10n/app_ja.arb`・通知の文面・Info.plist の許可の説明) を足したり変えたりするときに読む。
  使う言葉は `docs/glossary.md` (用語集) に合わせ、新しい言葉はそこに足す。
  このアプリでは、ボタンはサ変動詞の語幹 (「削除」「追加」)、見出しとラベルは名詞、説明と 2 文以上の文は句点まで、1 文の完了の知らせは句点なし、相手の呼び名に「さん」を付けない、変数と日本語のあいだに空白を入れない。
- `frontend-design` プラグイン (公式の `claude-plugins-official`): 見た目の方針の立て方。もとはウェブ向けなので、考え方だけを使う。

見た目の決まり (色・フォント・トーン) は `docs/DESIGN.md` が正。スキルが勧めるスタイルや配色が DESIGN.md と食い違うときは DESIGN.md に従う。
banner-design・slides など、ui-ux-pro-max に同梱されているウェブ・販促向けのスキルはこのアプリでは使わない。
