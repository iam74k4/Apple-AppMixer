<img src="docs/images/icon.png" width="96" alt="">

# Mixaround

**アプリごとに音量を変える、macOS のメニューバー常駐ミキサー。**

![platform: macOS 14.4+](https://img.shields.io/badge/platform-macOS%2014.4%2B-222226?style=flat-square&logo=apple&logoColor=white)
![language: Swift](https://img.shields.io/badge/language-Swift-F05138?style=flat-square&logo=swift&logoColor=white)
![license: All Rights Reserved](https://img.shields.io/badge/license-All%20Rights%20Reserved-555555?style=flat-square)

![Mixaround のミキサー画面。マスター音量と、アプリごとの音量スライダー・レベルメーター・出力先が並ぶ](docs/images/screen.png)

## 機能

- アプリ別の音量・ミュート、ライブレベルメーター
- アプリ別の左右バランス（メーター上の区切りのつまみをドラッグ）
- 通知音・効果音などアプリに属さない音は「システム音」の 1 行にまとめて調整
- 出力デバイスごとに音量を記憶（デバイスを挿し替えると自動切り替え）
- アプリごとに出力先を振り分け（音楽はスピーカー、通話はヘッドフォンなど）
- 通話中は自動でメディア音量を下げる自動ダッキング
- マスター音量・全体ミュート、ログイン時に自動起動

## 動作要件

- macOS 14.4 以降
- 初回起動時に「システム音声録音」の許可が必要
  （システム設定 → プライバシーとセキュリティ → システム音声録音。マイクの許可ではありません）

## インストール

[Mac App Store](https://apps.apple.com/jp/app/id6804171608) から入れる。

## 価格

無料（1.2.1 から）。

## プライバシー

外部への情報送信はない。詳しくは [`PRIVACY.md`](PRIVACY.md)。

## 既知の制約

- 一部の出力デバイス（HDMI・AVアンプなど）では音量調整を行いません
- 増幅（100%超）はできません
- Mixaround を終了すると、音量を変えたアプリは元の音量に戻ります

## 開発

Xcode 15.3 以降（macOS 14.4 SDK）が必要。

```bash
git clone https://github.com/iam74k4/Apple-Mixaround.git
cd Apple-Mixaround
make run     # ビルドして起動
make test    # 自動テスト
```

## ドキュメント

| 文書 | 中身 |
|---|---|
| [docs/release-flow.md](docs/release-flow.md) | 版の上げ方と、App Store への出し方 |
| [docs/app-store.md](docs/app-store.md) | App Store での配布の準備と審査 |
| [docs/app-store-listing.md](docs/app-store-listing.md) | App Store の掲載文 |
| [docs/approach-comparison.md](docs/approach-comparison.md) | 方式の比較 |
| [docs/feasibility-study.md](docs/feasibility-study.md) | 実現性の調査 |
| [CHANGELOG.md](CHANGELOG.md) | 変更の記録 |

## ライセンス

Copyright © 2026 iam74k4. All Rights Reserved. 詳細は [`LICENSE`](LICENSE)。
