# travel-diary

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
- テストは、ユニット (偽物、`flutter test`) と結合 (Firebase Local Emulator Suite、`cd firebase && DEVICE=<ID> npm run test:app`) に分ける。分け方と置き場所は `docs/testing.md`。

## UI / UX

画面の設計・レビューには次のスキルを使う。プラグインは `.claude/settings.json` でプロジェクトに入れてある。

- `mobile-design` (`.claude/skills/`): タッチ・アクセシビリティ・ナビゲーション・オフラインの観点。画面を足す・直すときにまず使う。
- `ui-ux-pro-max` プラグイン (https://github.com/nextlevelbuilder/ui-ux-pro-max-skill): 色・文字・UX のガイドラインをローカルのデータから引く (Python 3 で動く。通信はしない)。
  手で入れるなら `claude plugin marketplace add nextlevelbuilder/ui-ux-pro-max-skill` と `claude plugin install ui-ux-pro-max@ui-ux-pro-max-skill --scope project`。
  Flutter の実装の注意は `--stack flutter`、UX の観点は `--domain ux` で引く。
- `frontend-design` プラグイン (公式の `claude-plugins-official`): 見た目の方針の立て方。もとはウェブ向けなので、考え方だけを使う。

見た目の決まり (色・フォント・トーン) は `docs/DESIGN.md` が正。スキルが勧めるスタイルや配色が DESIGN.md と食い違うときは DESIGN.md に従う。
banner-design・slides など、ui-ux-pro-max に同梱されているウェブ・販促向けのスキルはこのアプリでは使わない。
