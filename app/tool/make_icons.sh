#!/bin/bash
# アプリのアイコンを、assets/icon/*.svg から作る (iOS の各サイズ・Android のアダプティブアイコン・通知のアイコン)。
# SVG を画像にするのに Chrome (ヘッドレス)、縮めるのに macOS の sips を使う。app/ で動かす:
#
#   tool/make_icons.sh
#
# 図柄を直したら、これを動かして、できた画像もいっしょにコミットする。
set -euo pipefail
cd "$(dirname "$0")/.."
CHROME=${CHROME:-"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"}
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

# render <svg> <px> <out.png>: SVG を px 四方の PNG にする (背景は透明)
render() {
  local html="$WORK/render.html"
  printf '<html><body style="margin:0;background:transparent"><img src="file://%s" width="%s" height="%s" style="display:block"></body></html>' \
    "$PWD/$1" "$2" "$2" > "$html"
  "$CHROME" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 \
    --default-background-color=00000000 --window-size="$2,$2" --screenshot="$3" "file://$html" >/dev/null 2>&1
}

# resize <in.png> <px> <out.png>
resize() { sips -z "$2" "$2" "$1" --out "$3" >/dev/null; }

# iOS: 1024 から各サイズ。App Store は透明の層 (アルファ) のあるアイコンを断るので、JPEG を経て取り除く
IOS=ios/Runner/Assets.xcassets/AppIcon.appiconset
render assets/icon/icon.svg 1024 "$WORK/ios.png"
sips -s format jpeg -s formatOptions 100 "$WORK/ios.png" --out "$WORK/ios.jpg" >/dev/null
sips -s format png "$WORK/ios.jpg" --out "$WORK/ios-opaque.png" >/dev/null
for f in "$IOS"/Icon-App-*.png; do
  name=$(basename "$f" .png)            # Icon-App-20x20@2x
  size=${name#Icon-App-}; size=${size%%x*}
  scale=${name##*@}; scale=${scale%x}
  px=$(python3 -c "print(round($size * $scale))")
  resize "$WORK/ios-opaque.png" "$px" "$f"
done

# Android: 古い端末向けのアイコン (48dp) と、アダプティブアイコンの前景・単色 (108dp)、通知のアイコン (24dp)
RES=android/app/src/main/res
render assets/icon/icon.svg 512 "$WORK/legacy.png"
render assets/icon/foreground.svg 432 "$WORK/fg.png"
render assets/icon/monochrome.svg 432 "$WORK/mono.png"
render assets/icon/notification.svg 96 "$WORK/notify.png"
for pair in mdpi:1 hdpi:1.5 xhdpi:2 xxhdpi:3 xxxhdpi:4; do
  d=${pair%%:*}; s=${pair##*:}
  mkdir -p "$RES/mipmap-$d" "$RES/drawable-$d"
  resize "$WORK/legacy.png" "$(python3 -c "print(round(48 * $s))")" "$RES/mipmap-$d/ic_launcher.png"
  resize "$WORK/fg.png" "$(python3 -c "print(round(108 * $s))")" "$RES/mipmap-$d/ic_launcher_foreground.png"
  resize "$WORK/mono.png" "$(python3 -c "print(round(108 * $s))")" "$RES/mipmap-$d/ic_launcher_monochrome.png"
  resize "$WORK/notify.png" "$(python3 -c "print(round(24 * $s))")" "$RES/drawable-$d/ic_stat_notification.png"
done
echo "アイコンを作りました"
