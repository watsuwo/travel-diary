#!/usr/bin/env bash
# PR で変わったファイルから、流すチェックを決めて GITHUB_OUTPUT に書く (check.yml の changes)。
#   ONLY_CHANGED=true  のときだけ絞る (dev 向けの PR)。それ以外 (main 向け・リリース・デプロイ) は全部 true
#   BASE               比べるもとのコミット (PR の向き先)
#   FILES              変わったファイルの一覧 (改行区切り)。渡せば BASE との比較の代わりに使う (merge-if-approved.sh)
# 絞り方は docs/testing.md の「CI で流すもの」。迷うものは流す側に倒す。
set -euo pipefail

out() { echo "$1=$2" | tee -a "${GITHUB_OUTPUT:-/dev/stdout}"; }

if [ "${ONLY_CHANGED:-false}" != true ] || { [ -z "${BASE:-}" ] && [ -z "${FILES:-}" ]; }; then
  for a in app backend crawler admin integration; do out "$a" true; done
  exit 0
fi

# 名前を変えた・移したファイルは、もとの場所も見る (--no-renames で、消したもとの場所と足した先の両方が出る)
files=${FILES:-$(git diff --name-only --no-renames "$BASE"...HEAD)}
echo "変わったファイル:"
echo "$files" | sed 's/^/  /'

has() { grep -qE "$1" <<<"$files" && echo true || echo false; }

# ワークフローやスクリプトが変わったら、全部を流して確かめる
if [ "$(has '^\.github/')" = true ]; then
  for a in app backend crawler admin integration; do out "$a" true; done
  exit 0
fi

out app "$(has '^app/')"
out backend "$(has '^firebase/')"
# crawler の書き込みのテストは firebase/ のエミュレーターとルールを使う
out crawler "$(has '^crawler/|^firebase/(package(-lock)?\.json|firebase\.json|firestore\.(rules|indexes\.json))$')"
# 管理画面の型は、関数 adminConsole の返す形 (firebase/functions/src/consoles/) と合わせている
out admin "$(has '^admin/|^firebase/functions/src/consoles/')"
# アプリと Firebase のかみ合わせ (アプリの保存・購読・写真、ルール、関数、結合テスト自体) が変わったら、結合テストも流す
out integration "$(has '^app/lib/data/|^app/lib/domain/models\.dart$|^app/integration_test/firebase_emulator_test\.dart$|^app/pubspec\.(yaml|lock)$|^firebase/(firestore|storage)\.rules$|^firebase/functions/')"
