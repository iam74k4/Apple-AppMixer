# README の画面画像の版下

`docs/images/screen.png` を書き出す版下。デモ動画（`marketing/demo/`）も、ここの部品とポップオーバーを使う。

```bash
marketing/screenshots/render.sh
```

App Store のスクリーンショットは、ここでは作らない。実機で撮ったものが `marketing/app-store/` にある。

## 背景

地は墨の無地 `#222226`。README の画像は全リポジトリで同じ地にそろえている。デモ動画が敷く、メニューバー付きの
背景は `scripts/make-backdrop.swift` が描く（`marketing/demo/README.md`）。

## 画面はアプリと同じ見た目で組んでいる

アプリの画面を HTML で再現している。見た目も数値も実際のアプリに合わせ、実際に存在しない機能や表示は載せない。

- レイアウトの値は `ContentView` / `AppRowView` の padding・フォントサイズをそのまま
  写している。つまみ 18×14pt、トラック 4pt は macOS 26 の実機から測った。行の高さは
  65.5pt（メーターとバランスのつまみの箱が 10pt）
- 状態の決まり（並び順、コントロールが見える条件、メーターの長さ、ダッキング中の表示）
  は `shots.js` の先頭に書いた。状態を足すときは、アプリが実際にそう表示するかを確かめる
- Mixaround 自身の文言は `bundle/<言語>.lproj/Localizable.strings` と同じもの（`app.js` の `UI`）、
  アプリ名とデバイス名は macOS が返す名前

アプリ側のレイアウトや文言を変えたら、`app.js` / `styles.css` も合わせて直し、README の画像とデモ動画を作り直す。

## ファイル

| ファイル | 役割 |
|---|---|
| `shots.js` | アプリ・デバイスの名前と、README の画面の状態 |
| `app.js` | 状態からポップオーバーを組み立てる |
| `styles.css` | 見た目 |
| `index.html` | 版下 |
| `export_assets.swift` | SF Symbols とアプリアイコン（「システム音」の機種アイコンを含む）を PNG に書き出す |
| `assets.sh` | 部品（上の PNG と、フッターに出す版）を `build/` に作る |
| `render.sh` | 部品を作り、Chrome のヘッドレスで `docs/images/screen.png` を書き出す |

`build/` は生成物のため Git に入れない。他社アプリのアイコンは、この Mac にインストールされているものから毎回取り出す。

必要なもの: Google Chrome、Swift（Xcode の Command Line Tools）、`shots.js` で
アイコンを使っているアプリ（Google Chrome・FaceTime・ミュージック）。
