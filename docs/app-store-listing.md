# App Store の掲載文

App Store Connect に貼り付ける文の原本。CI が入れるのは「このバージョンでの変更点」（`CHANGELOG.md`・
`CHANGELOG.en.md`）とスクリーンショットだけで、ここにあるものは手で入れる。

名前とサブタイトルは、編集できる版があるときにしか変えられない。**次の版を App Store Connect で先に作り、
ここの文を入れてから、`develop` を `main` へマージする。** 先にマージすると、前の名前のまま審査に出る。

英語の文は、英語のロケール（en-US・en-CA など）すべてに入れる。

## 名前・サブタイトル・キーワード

| | 日本語 | 英語 | 上限 |
|---|---|---|---|
| 名前 | Mixaround: アプリ別の音量ミキサー | Mixaround: App Volume Mixer | 30 字 |
| サブタイトル | アプリごとに音量と出力先を調整 | Per-app sound, output & mute | 30 字 |

キーワード（100 字まで。名前とサブタイトルにある語は入れない）

日本語:

```text
ボリューム,個別,ミュート,消音,スピーカー,ヘッドホン,イヤホン,サウンド,オーディオ,通話,会議,バランス,左右,メニューバー,通知音,システム音,切り替え,mixer,volume
```

英語:

```text
audio,speaker,headphone,balance,ducking,route,device,meeting,call,menubar,quiet,level,music,switcher
```

## 価格

無料。1.2.1 の配信が始まる日に合わせて、App Store Connect の「価格および配信状況」で変える
（価格は版と別に反映される）。名前・スクリーンショット・説明文に価格は書かない。

## 説明文（日本語）

```text
Mac の音量を、アプリごとに変えるメニューバーアプリです。

■ 音量とミュート
再生中のアプリが一覧に並びます。ブラウザは 30%、音楽は 80% のように、別々の音量にできます。通知音や効果音は「システム音」の 1 行にまとまっています。

■ 出力先
音楽はスピーカー、通話はヘッドフォン、のようにアプリごとに出力先を選べます。

■ 左右のバランス
アプリごとに、左右どちらかの音を絞れます。

■ デバイスごとの記憶
イヤホンのときは 30%、スピーカーのときは 70%、のように出力デバイスごとに音量を覚え、つなぎ替えると切り替わります。

■ 通話中の自動調整
設定でオンにすると、通話が始まったときにほかのアプリの音量を下げ、終わると戻します。

■ レベルメーター
どのアプリが音を出しているかを、アプリごとのメーターで見られます。

■ 動作要件
・macOS 14.4 以降
・「システム音声録音」の許可（システム設定 → プライバシーとセキュリティ）。マイクの許可ではありません。

■ できないこと
・100% を超える増幅
・HDMI や AV アンプなど、一部の出力デバイスでの音量調整
・Mixaround を終了すると、各アプリは元の音量に戻ります。

■ プライバシー
音声は音量を変えるために Mac のメモリ上で処理し、録音・保存・送信をしません。解析ツールも広告も入っていません。

AppMixer から名前が変わりました。
```

## 説明文（英語）

```text
A menu bar app that sets the volume of each app on your Mac.

■ Volume and mute
Apps that are playing appear in a list. Keep your browser at 30% and your music at 80%. Alerts and sound effects share one row, System Sounds.

■ Output
Choose an output for each app: music to the speakers, calls to the headphones.

■ Left/right balance
Turn down either side, app by app.

■ Remembered per device
Volumes are stored for each output device, such as 30% on earbuds and 70% on speakers, and switch when you change devices.

■ Calls
Turn it on in Settings to lower other apps when a call starts and restore them when it ends.

■ Level meters
A meter beside each app shows which one is making sound.

■ Requirements
・macOS 14.4 or later
・System Audio Recording permission (System Settings › Privacy & Security). This is not microphone access.

■ Limits
・No amplification above 100%
・No volume control on some output devices, such as HDMI and AV receivers
・Apps return to their original volume when you quit Mixaround.

■ Privacy
Audio is processed in memory on your Mac to change its volume. It is never recorded, stored, or sent. There are no analytics or ads.

Mixaround was previously named AppMixer.
```

## URL

| | |
|---|---|
| サポート URL | https://github.com/iam74k4/Apple-Mixaround/issues |
| プライバシーポリシー URL | https://github.com/iam74k4/Apple-Mixaround/blob/develop/PRIVACY.md |

## 審査メモ（1.2.1）

すでに書いてある説明（音声を使う理由と、許可のしかた）の頭に足す。

```text
The app has been renamed from AppMixer to Mixaround. The bundle ID and functionality are unchanged.
```
