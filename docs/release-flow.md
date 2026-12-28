# リリースフロー

`develop` を `main` へマージすると、版のタグ（`vX.Y.Z`）、ビルド、署名、
App Store Connect へのアップロード、審査への提出、配信後の GitHub Release まで
自動で進む。App Store 提出そのものの背景（サンドボックス、審査メモ、
失うもの）は `docs/app-store.md` を参照。

---

## 全体像

```
develop で開発
   │  バージョンを上げ、CHANGELOG を整える
   ▼
PR: develop → main ─ auto-release.yml が、出る版を確かめる
   │  Create a merge commit でマージ
   ▼
auto-release.yml ─ v<version> を打つ ─▶ release.yml（main・tag=v<version>）
                                  │
                                  ├─ upload (macOS)
                                  │    版・CHANGELOG・連番を確かめ、
                                  │    make mas で .pkg を作り、
                                  │    App Store Connect へ送る
                                  │
                                  ├─ withdraw (Linux)
                                  │    同じ版が審査中なら取り下げる
                                  │
                                  ├─ screenshots (Linux)
                                  │    製品ページの絵を
                                  │    marketing/app-store の絵に差し替える
                                  │
                                  └─ submit (Linux)
                                       ビルドの処理を待ち、
                                       バージョンを作り、
                                       CHANGELOG をリリースノートに入れ、
                                       審査に提出する
                                  ▼
                              Apple の審査
                                  │  通れば自動で配信開始（AFTER_APPROVAL）
                                  ▼
                            tag-release.yml（3 時間おき）
                               配信中を見つけたら
                               その版のタグに GitHub Release を作る
```

| 誰が | 何を |
|---|---|
| 自動（auto-release.yml） | 出る版の確認（PR）、main へのマージで版のタグを打ち、release.yml を始める |
| 自動（release.yml / upload） | 版・CHANGELOG・連番の確認、ビルド、署名、.pkg 作成、アップロード |
| 自動（release.yml / withdraw） | 同じ版が審査中なら取り下げる（出し直し） |
| 自動（release.yml / screenshots） | 製品ページのスクリーンショットを差し替え |
| 自動（release.yml / submit） | 処理待ち、バージョン作成、リリースノート、**審査への提出** |
| 自動（tag-release.yml） | 配信を検知して GitHub Release を作成 |
| 人 | バージョンを上げる、CHANGELOG を書く、**develop を main へマージする**、リジェクトされたときの対応 |

タグは審査に出した版、GitHub Release は世に出た版。リジェクトされた版は、タグだけがあって
Release の無い版として残る。

### 版とビルド番号の決まり（全リポジトリ共通）

- 版（X.Y.Z）は審査に出すときだけ上げる。1 つの版に付けるタグは 1 つで、打ち直さず、動かさない
- タグは連番。`v1.2.3` の次は `v1.2.4`・`v1.3.0`・`v2.0.0` のどれか
- ビルド番号は、いまの時刻（1970 年からの分）から自動で付く。CI でも手元でも同じ式なので、
  後から作ったほうが必ず大きい。版を上げても番号は戻さない
- 審査に出したら（タグを打ったら）、配信を待たずに develop の版を次へ上げる

この決まりは `scripts/version.sh`（全リポジトリで同じ中身。原本は Tool-AgentConfig の
`templates/version.sh`）が守る。このリポジトリの設定は `scripts/version.conf`。

### 同じ版を出し直す

中身を変えずにビルドだけ出し直すときは、release.yml のその版の実行を
**Re-run all jobs** で走らせ直す。番号は時刻から付くので重ならない。審査中なら
`withdraw` ジョブが提出を取り下げ、新しいビルドで絵の差し替えと提出をやり直す。
中身を変えるときは、版を上げて新しいタグで出す（下の「リジェクトされたら」）。

### 二重に出さないための歯止め

- 版が上がっていないマージでは、タグを打たず、release.yml も始めない。リリース後に
  ドキュメント修正だけを main へ入れても、二重アップロードは起きない。
- 連番でないタグ、版や CHANGELOG と合わないタグ、main の履歴に無いコミットのタグは、
  auto-release.yml でも release.yml の最初でも止まる。
- 同じバージョンが App Store Connect で既に配信中なら、submit ジョブは
  「バージョンを上げてください」と言って止まる。
- tag-release.yml は、Release の無いタグが無ければ即座に終わる。

---

## 一度だけの準備

### 1. Apple 側で作るもの

`docs/app-store.md` の「Apple 側で用意するもの」のとおり。CI で使うのはこの 3 つ。

| もの | 用途 |
|---|---|
| **Apple Distribution** 証明書 | .app の署名 |
| **3rd Party Mac Developer Installer** 証明書 | .pkg の署名 |
| プロビジョニングプロファイル（Mac App Store 用） | .app に埋め込む |

証明書はキーチェーンアクセスで**秘密鍵ごと** .p12 に書き出す（証明書を右クリック →
書き出す → .p12、パスワードを付ける）。

### 2. App Store Connect API キーを作る

App Store Connect → **ユーザとアクセス** → **統合**（Integrations）→
**App Store Connect API** → チームキー → **+**。

- ロールは **App Manager**。アップロードだけなら Developer でも足りるが、
  審査への提出とバージョンの作成には App Manager が要る
- 作成すると **Issuer ID** と **キー ID** が表示され、**.p8 ファイルは一度しか
  ダウンロードできない**。安全な場所に保管する

### 3. Environment（`release`）の Secrets に入れる

リポジトリ Secrets ではなく **Environment Secrets** に置く。App Store へ提出できる
鍵なので、読める範囲を main を通ったコードだけに絞るため。

1. Settings → **Environments** → New environment → 名前は `release`
2. **Deployment branches and tags** を `Selected branches and tags` にし、ブランチの `main`
   だけを許可する。これで他のブランチからは鍵が解決されず、workflow_dispatch でも
   走らせられない。タグは作業ブランチのコミットにも打てるので、足さない
3. Settings → Rules → Rulesets → **New tag ruleset**（Target tags は `v*`、Enforcement status は
   Active）で **Restrict updates**・**Restrict deletions**・**Block force pushes** をオンにし、
   Bypass list は**空**にする。**Restrict creations** はオンにしない（auto-release.yml がタグを打てなくなる）
4. **Environment secrets** → Add secret で下の表を登録する

**Required reviewers は付けないこと。** `tag-release.yml` は 3 時間おきの cron で
動き、その大半は「Release の無いタグは無い」で即座に終わる。承認を必須にすると、その
すべてが承認待ちで止まる。

| Secret 名 | 中身 |
|---|---|
| `MAS_CERT_P12` | Apple Distribution の .p12 を base64 にしたもの |
| `MAS_INSTALLER_CERT_P12` | Installer 証明書の .p12 を base64 にしたもの |
| `CERT_P12_PASSWORD` | 上の 2 つの .p12 に付けたパスワード（共通にしておく） |
| `MAS_IDENTITY` | `Apple Distribution: <名前> (<TEAMID>)` |
| `MAS_INSTALLER_IDENTITY` | `3rd Party Mac Developer Installer: <名前> (<TEAMID>)` |
| `PROVISION_PROFILE_B64` | .provisionprofile を base64 にしたもの |
| `ASC_API_KEY_ID` | API キーのキー ID（例 `2X9R4HXF34`） |
| `ASC_API_ISSUER_ID` | Issuer ID（UUID 形式） |
| `ASC_API_KEY_P8` | .p8 ファイルの中身そのまま（テキスト） |

base64 化はローカルで:

```bash
base64 -i distribution.p12 | pbcopy         # Secret に貼り付け
base64 -i Mixaround.provisionprofile | pbcopy
```

### 4. 振る舞いを変えたいとき（Variables、任意）

こちらは秘密ではないので、**リポジトリの** Variables に置く
（Settings → Secrets and variables → Actions → Variables タブ）。既定のままで
よければ何もしなくてよい。

`ASC_AUTO_SUBMIT` は submit ジョブの job-level `if` で読んでおり、そこは
Environment が解決される前に評価される。Environment 側に置くと効かないため、
リポジトリ Variables のままにしておく。

| 変数名 | 既定 | 効果 |
|---|---|---|
| `ASC_AUTO_SUBMIT` | （未設定 = 提出する） | `false` にすると、アップロードだけして審査に出さない |
| `ASC_RELEASE_TYPE` | `AFTER_APPROVAL` | `MANUAL` にすると、審査を通っても自分で配信開始を押すまで公開されない |

`ASC_RELEASE_TYPE=MANUAL` にした場合、審査通過後に App Store Connect で
「このバージョンをリリース」を押すまで配信は始まらない。tag-release.yml は
配信が始まるまで GitHub Release を作らないので、押し忘れると Release もできない。

### 5. App Store Connect（Web）でしかできない初回設定

- アプリレコードの作成、価格設定、App Privacy の回答
- スクリーンショットと説明文
- 契約・税金・口座情報

ここが済んでいないと、submit ジョブはバージョンを作れずに止まる。

設定できたら、main へマージする前に Actions タブ → release → **Run workflow**（main・`mode=upload`）で
疎通確認ができる。アップロードだけで、審査には出ない。

---

## 毎回のリリース手順

人がやるのは 4 つ。

1. **develop で仕上げる**
   - `bundle/Info.plist` の `CFBundleShortVersionString` を上げる
     （ビルド番号は Makefile が時刻から付けるので触らない）
   - `CHANGELOG.md` の「未リリース」を新しいバージョン見出しに移し、日付を入れる。
     **この節がそのまま App Store のリリースノートと GitHub Release の本文になる**
   - 英語のページのリリースノートは、`CHANGELOG.en.md` に同じバージョンの節を
     英語で書く。CI は英語のロケール（en-US・en-CA など）にこの節を、それ以外には
     `CHANGELOG.md` の節を入れる。英語の節が無くても日本語では代用しない
     （英語のページに日本語が出るため）。build.yml が節の有無を確かめて止める。
     App Store Connect で先に書いておいたロケールは上書きしない
   - `make run-sandboxed` でサンドボックス動作を確認する（`docs/app-store.md` 参照）
2. **掲載文を変えるなら、先に App Store Connect で次の版を作って入れる。** 名前・サブタイトル・
   キーワード・説明文は CI が触らない。版が無いままマージすると、前の掲載文のまま審査に出る。
   画面で作った版には前の版の変更点が入っているので、「このバージョンの最新情報」も全ロケールで書き換える。
   文は `docs/app-store-listing.md`。アプリプレビュー（動画）も CI が触らないので、ここで入れる（`marketing/app-store/README.md`）
3. **PR: develop → main を作り、「Create a merge commit」でマージする。** 版のタグが打たれ、審査に出る。
   出る版は、PR の `version` のチェックに表示される
4. **develop の版と CHANGELOG の見出しを次へ上げる**（配信を待たない）

あとは待つ。審査に通れば配信が始まり、3 時間以内に tag-release.yml が
GitHub Release を作る。

### リジェクトされたら

自動では何も起きない（`DEVELOPER_REJECTED` などの状態で止まる。タグは残り、GitHub Release は
作られない）。

- **アプリを直す必要があるとき:** パッチバージョンを上げて出し直す（`v1.3.0` が
  通らなければ `v1.3.1`）。前のタグは動かさない。submit ジョブが、リジェクトされた版の番号を
  書き換えて使い回す。審査中のまま出し直したいときは、先に App Store Connect で取り下げる
- **App Store Connect で直接返答して解決したとき:** 版もタグも変えない。配信が始まれば
  tag-release.yml が GitHub Release を作るので、こちらで何かする必要はない

---

## 中身

### `scripts/asc.py`

App Store Connect API を叩く小さな道具。3 つの操作だけを持つ。

| 操作 | 何をするか |
|---|---|
| `wait-build` | アップロードしたビルドの処理（`processingState`）が `VALID` になるのを待つ |
| `submit` | バージョンを作り、ビルドを紐づけ、リリースノートを入れ、審査に出す |
| `state` | いまそのバージョンがどう扱われているかを表示する（`--require-live` で判定にも使う） |

認証は API キーから作る ES256 の JWT。依存は PyJWT だけで、HTTP は標準ライブラリ。
fastlane を持ち込むと metadata ディレクトリ一式をリポジトリで管理することになるため、
必要な部分だけを自前で持っている。

審査への提出は 3 手に分かれている（入れ物を作る → バージョンを入れる →
`submitted=true` にする）。最後の一手を忘れると「作ったのに出ていない」状態になるので、
手で API を叩くときは注意する。

### `scripts/version.sh`

版を読む・確かめる、タグを打つ、ビルド番号を出す道具。`make version`・`make check-version`・
`make check-tag`・`make tag`、build.yml、auto-release.yml、release.yml が、すべてこれを通る。
`make tag` は、develop を通さずに main へ入れた直しを出すときに使う（main の先頭にタグを打つと、審査に出る）。

### `scripts/changelog-section.sh`

`CHANGELOG.md` から `## [X.Y.Z]` の節だけを取り出す。App Store のリリースノートと
GitHub Release の本文の両方がこれを使う。二か所で別々に書くと食い違うため。
2 つ目の引数にファイルを渡すと、そのファイルから取り出す（英語のページ用の
`CHANGELOG.en.md`）。

### cron の注意

`tag-release.yml` の `schedule` は、**このリポジトリの既定ブランチ（`develop`）**で動く。
Environment `release` は main だけを許すので、develop では main の実行を始めるだけにしてある（`relay` ジョブ）。
配信を見るのは main にあるファイルなので、直したら、main に入るまで反映されない。

また GitHub は、60 日間まったく動きの無いリポジトリで scheduled workflow を
自動的に止める。長く触っていない状態でリリースしたときは、Actions タブで
有効になっているかを確認する（止まっていても、tag-release は手動実行できる）。

---

## この先やれること

| やれること | 手段 |
|---|---|
| 審査結果を Slack / メールに流す | `scripts/asc.py state` を cron で回して通知する |
| 審査状態の変化を待たずに拾う | App Store Connect の Webhook（公開 URL の受け口が要る） |
| スクリーンショットや説明文もリポジトリで管理する | fastlane `deliver` に寄せる |
| 段階的リリース（Phased Release） | `appStoreVersionPhasedReleases` を叩く |

Webhook を使えば 3 時間おきの巡回は要らなくなるが、受け口となる公開の HTTPS
エンドポイントが必要で、GitHub の `repository_dispatch` は認証ヘッダを求めるため
そのままでは繋がらない。中継を 1 つ立てるだけの価値が出るのは、リリース頻度が
上がってから。

### altool が使えなくなったら

`altool` は非推奨扱いが続いており、いずれ Xcode から消える可能性がある。
乗り換え先（どちらも同じ API キーで動く）:

- **fastlane**（GitHub の macOS ランナーに同梱）:

  ```bash
  fastlane deliver --pkg "dist/Mixaround-<version>.pkg" --platform osx \
    --skip_screenshots --skip_metadata \
    --api_key_path asc_key.json
  ```

- **App Store Connect の Build Upload API**（REST）を直接呼ぶ

差し替えるのは release.yml の「App Store Connect へアップロード」ステップだけで、
submit 以降はそのまま使える。

---

## 関連ファイル

- `.github/workflows/auto-release.yml` — main へのマージで版のタグを打ち、release.yml を始める（全リポジトリで同じ中身）
- `.github/workflows/release.yml` — 版のタグの中身をアップロードし、審査に出す
- `.github/workflows/tag-release.yml` — 配信を検知して GitHub Release を作る
- `.github/workflows/build.yml` — 通常のビルド確認 CI（PR だけ。マージの後の push では走らない）
- `scripts/asc.py` — App Store Connect API を叩く道具
- `scripts/version.sh` / `scripts/version.conf` — 版・タグ・ビルド番号の道具と、このリポジトリの設定
- `scripts/changelog-section.sh` — CHANGELOG から該当バージョンの節を取り出す
- `Makefile` — `make mas` が提出物を作る本体
- `docs/app-store.md` — App Store 提出の背景と審査まわり
