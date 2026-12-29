# Mixaround

macOS でアプリケーションごとに出力音量を変える（Windows の音量ミキサー相当）アプリ。

## Git 運用ルール（統一）

### ブランチ戦略（リポジトリ共通ルール）
- **`main`**: リリース済みの安定版のみ。
- **`develop`**: 統合ブランチ。すべての作業の統合先（GitFlow）。**develop へ直接コミットしない。**
- **作業ブランチ**: **必ず `develop` から切る**。完了後に `develop` へマージ（PR）する。
  - 命名例: `feature/<概要>`, `fix/<概要>`, `docs/<概要>`, `chore/<概要>`
  - 例: `git checkout develop && git pull && git checkout -b docs/approach-comparison`

### コミットメッセージ（Conventional Commits で統一）
`<type>: <要約>` 形式で書く。type は以下を用いる:

| type | 用途 |
|------|------|
| `feat` | 新機能 |
| `fix` | バグ修正 |
| `docs` | ドキュメントのみの変更 |
| `chore` | ビルド・設定・雑務など（プロダクトコード非変更） |
| `refactor` | 挙動を変えないリファクタリング |
| `test` | テストの追加・修正 |
| `perf` | パフォーマンス改善 |
| `style` | フォーマット等（挙動非変更） |

例:
```
feat: add per-app volume slider to menu bar
docs: deep-dive comparison of virtual-device vs process-tap
chore: set up develop branch and git conventions
```

### 版とタグ（リポジトリ共通ルール）
- 版（X.Y.Z）は審査に出すときだけ上げる。develop → main の PR をマージすると、タグ `vX.Y.Z` が打たれて審査に出る（`auto-release.yml`）。タグは連番・1 回だけ・動かさない。
- **main へのマージと `make tag` は所有者がする。頼まれていないのにしない**（審査に出て、取り消せないため）。
- ビルド番号はいまの時刻から自動で付く。決まりは全リポジトリで同じ中身の `scripts/version.sh`（設定は `scripts/version.conf`）が守る。

## テスト（必須）
- 挙動を変える変更には **必ず自動テストを付ける**。テストは `Tests/MixaroundTests` に置き、`make test`（= `swift test`）で通す。CI（build.yml）でも同じものを走らせる。
- HAL（CoreAudio）や NSWorkspace に触る処理は、判断の部分を純粋な関数・注入可能な構造に分けてテストする（例: `ProcessIdentity` は `process`/`parent` クロージャを差し替えられる、`AudioAppEnumerator.group` は `AudioProcessRecord` の配列を受ける、`ProcessTap.render` は手作りのバッファで呼べる）。
- PR を出す前に `make test` と `make build` の両方を通すこと。

## ドキュメント
- `docs/feasibility-study.md` — 基礎検討（技術フィージビリティ）
- `docs/approach-comparison.md` — 実現方式の詳細比較（方式A vs 方式B）
- `docs/app-store.md` — Mac App Store での配布とリリース手順
- `docs/app-store-listing.md` — App Store の掲載文の原本（名前・サブタイトル・キーワード・説明文。手で入れる）
- `docs/release-flow.md` — リリースフロー（main へのマージで App Store Connect へ自動アップロードして審査へ）
- `marketing/app-store/README.md` — App Store のスクリーンショットとアプリプレビュー（実機で撮ったもの）の撮り方と入れ方
- `marketing/screenshots/README.md` — README の画面画像の版下（デモ動画も同じ部品を使う）
- `marketing/demo/README.md` — OpusMeum に載せるデモ動画（版下で再現した画面を動かしたもの）の作り方と台本の直し方
