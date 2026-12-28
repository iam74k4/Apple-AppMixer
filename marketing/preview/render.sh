#!/bin/bash
# App Store のアプリプレビューを撮る。
#
#   marketing/preview/render.sh          日本語と英語
#   marketing/preview/render.sh ja       日本語だけ
#
# 出力: marketing/preview/build/mixaround-preview-<言語>.mp4
#       （1920×1080・30fps・H.264・無音のステレオ。App Store Connect の決まりの形）
# 必要なもの: Swift（Xcode の Command Line Tools）、2 倍の画面、ターミナルへの画面収録の許可、
#             アイコンを借りるアプリ（Google Chrome・FaceTime・ミュージック）
set -euo pipefail

cd "$(dirname "$0")"
ROOT="$(cd ../.. && pwd)"
APP="build/Preview.app"

mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

# アプリのソースをそのまま使う。外すのは、入口と、StandIns.swift で差し替える 3 つだけ。
sources=()
for file in "$ROOT"/Sources/Mixaround/*.swift; do
  case "$(basename "$file")" in
    MixaroundApp.swift | PanelVisibility.swift | WindowHeightSync.swift) ;;
    AppRowView.swift)
      sed 's/\.onHover {/.scriptedHover {/' "$file" > build/AppRowView.swift
      [ "$(grep -c '\.scriptedHover {' build/AppRowView.swift)" = 1 ] || { echo "error: AppRowView.swift の onHover が 1 つではありません" >&2; exit 1; }
      sources+=(build/AppRowView.swift) ;;
    *) sources+=("$file") ;;
  esac
done
swiftc -O -swift-version 5 -target "$(uname -m)-apple-macos15.0" -module-name Mixaround \
  "${sources[@]}" StandIns.swift Script.swift main.swift -o "$APP/Contents/MacOS/preview"

# 版と訳はアプリと同じものを読む。ID は分けて、アプリの設定と許可に触れないようにする。
cp "$ROOT/bundle/Info.plist" "$APP/Contents/Info.plist"
plutil -replace CFBundleIdentifier -string dev.opusmeum.mixaround-preview "$APP/Contents/Info.plist"
plutil -replace CFBundleExecutable -string preview "$APP/Contents/Info.plist"
cp -R "$ROOT"/bundle/*.lproj "$APP/Contents/Resources/"

for lang in ${1:-ja en}; do
  clock=()
  [ "$lang" = en ] && clock=(--clock "Sat Nov 7 9:41 AM")
  swift "$ROOT/scripts/make-backdrop.swift" "build/backdrop-$lang.png" 2880 1800 \
    --status-symbol slider.vertical.3 --status-selected ${clock[@]+"${clock[@]}"}
  "$APP/Contents/MacOS/preview" "$PWD/build/backdrop-$lang.png" "$PWD/build/mixaround-preview-$lang.mp4" \
    -AppleLanguages "($lang)"
  echo "preview -> $PWD/build/mixaround-preview-$lang.mp4"
done
