#!/bin/bash
# 紹介サイトの共有用の画像 hosting/assets/social.png を tools/social.html から作る。firebase/ で動かす:
#
#   tools/make_social.sh
#
# 絵 (hosting/assets/coast.svg・icon.svg) や文言を直したら、これを動かして、できた画像もいっしょにコミットする。
set -euo pipefail
cd "$(dirname "$0")/.."
CHROME=${CHROME:-"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"}
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
"$CHROME" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 \
  --allow-file-access-from-files --window-size=1200,630 \
  --screenshot="$WORK/social.png" "file://$PWD/tools/social.html" >/dev/null 2>&1
# 透明の層を除いて、色の数が多い絵でも小さく収まる PNG にする
sips -s format png "$WORK/social.png" --out hosting/assets/social.png >/dev/null
echo "共有用の画像を作りました"
