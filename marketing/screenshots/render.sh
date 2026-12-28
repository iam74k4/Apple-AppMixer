#!/bin/bash
# README の画面画像（docs/images/screen.png。1600×1000）を書き出す。
#
#   marketing/screenshots/render.sh
#
# 必要なもの: Google Chrome、Swift（Xcode の Command Line Tools）、
#             アイコンを借りるアプリ（shots.js で使うもの）
set -euo pipefail

cd "$(dirname "$0")"
ROOT="$(cd ../.. && pwd)"
CHROME="${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}"

if [ ! -x "$CHROME" ]; then
  echo "error: Google Chrome が見つかりません（CHROME=<実行ファイル> で指定できます）" >&2
  exit 1
fi

# 部品（SF Symbols・アプリのアイコン・版）。デモ動画（../demo/render.sh）と同じもの。
./assets.sh

"$CHROME" --headless=new --disable-gpu --hide-scrollbars \
  --force-device-scale-factor=2 --window-size=800,500 \
  --virtual-time-budget=4000 --default-background-color=222226ff \
  --screenshot="$ROOT/docs/images/screen.png" \
  "file://$PWD/index.html?lang=ja" >/dev/null 2>&1
echo "docs/images/screen.png"
