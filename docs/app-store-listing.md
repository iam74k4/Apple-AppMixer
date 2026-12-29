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

## アプリプレビュー

`marketing/app-store/<ja|en>/preview.mp4` を、版のページに手で入れる（日本語・英語（アメリカ）・英語（カナダ））。詳しくは `marketing/app-store/README.md`。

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

## 変更点（1.2.1）

App Store Connect の画面で版を作ると、「このバージョンの最新情報」に前の版の文が入った状態になる。
CI は空の欄にしか入れないので、画面で作ったときは全ロケールを手で書き換える（文は `CHANGELOG.md`・`CHANGELOG.en.md` と同じ）。

## URL

| | |
|---|---|
| サポート URL | https://astlog.dev/apps/item/appmixer/support （opusmeum.dev へ転送される） |
| マーケティング URL | https://github.com/iam74k4/Apple-Mixaround |
| プライバシーポリシー URL | https://github.com/iam74k4/Apple-Mixaround/blob/develop/PRIVACY.md |

## 審査メモ（1.2.1）

4,000 字まで。1 節は版ごとに書き換える。2 節は、実機で確かめた版と OS に合わせる。

```text
Mixaround is a menu bar utility that sets a different volume for each running application - the macOS equivalent of the Windows "Volume Mixer".

1. WHAT CHANGED IN 1.2.1
Renamed from AppMixer to Mixaround (same bundle ID). Added the StoreKit review prompt.

2. DEVICES AND OS TESTED
MacBook Air (Mac16,12), Apple M4, macOS 26.5.2 (build 25F84).
Minimum supported OS is macOS 14.4, because the Core Audio Process Tap API this app depends on was introduced in 14.4.

3. FUNCTION AND TARGET AUDIENCE
Problem: macOS cannot set volume per application. Turning a video down turns everything down, and a notification can blare during a meeting.
Solution: Mixaround lists every application currently producing audio and gives each an independent volume slider and mute button.
Features: per-app volume and mute; real-time level meter per app; volume remembered per output device (same app can be 30% on earbuds, 70% on speakers, switching restores automatically); per-app output routing; automatic ducking when a meeting app starts using the microphone; master volume and global mute that follow the F11/F12 keys; system output switching; launch at login.
Audience: general Mac users who hear more than one audio source at a time - video meeting participants, people listening to music while browsing, anyone bothered by loud notifications. No age-restricted or sensitive content. Rated 4+.

4. SETUP AND ACCESS
No account, no login, no demo credentials, no in-app purchases.
1) Launch Mixaround. It is a menu bar resident app (LSUIElement); no Dock window appears, only a menu bar icon.
2) On first launch macOS requests "System Audio Recording" permission. Approve it. To grant manually: System Settings > Privacy & Security > System Audio Recording > enable Mixaround.
   NOTE: this is NOT microphone access. The app never touches the microphone; the purple recording indicator never appears.
3) Play audio in two or more apps (for example Safari and Music).
4) Click the menu bar icon. Each app producing audio is listed with a live level meter.
5) Drag an app's slider - only that app's volume changes.
6) Use the selector on a row to route that app to a different output device.
If the panel says no applications are playing, nothing is producing audio yet; start playback and the list fills immediately.

5. EXTERNAL SERVICES
NONE. No data providers, authentication, payment processors, AI services, analytics, advertising, or crash reporting. No third-party SDKs; the Swift package has zero external dependencies. The app implements no network communication at all - URLSession and every other networking API are entirely absent from the source.
It uses only Apple frameworks: Core Audio (Process Tap API: AudioHardwareCreateProcessTap, AudioHardwareCreateAggregateDevice), AppKit, SwiftUI, StoreKit, Combine, Accelerate, ServiceManagement, Foundation, os.
Why other applications' audio is routed: applying a different volume per app requires that app's audio to pass through Mixaround so gain can be applied before it reaches the output device. This uses Apple's public Process Tap API exclusively. No kernel extension and no virtual audio driver is installed. Audio is never recorded, never written to disk, never transmitted; it exists only in memory to apply gain and draw the meters, then is discarded.
App Sandbox is enabled; the only entitlement is com.apple.security.app-sandbox. (device.audio-input is deliberately excluded - it covers microphone access and does not apply to Process Tap.)

6. REGIONAL DIFFERENCES
None. No region-specific content, no gating, no server-side configuration. The UI is localized in Japanese and English and follows the system language; functionality is identical.

7. REGULATED INDUSTRY / THIRD-PARTY MATERIAL
Not applicable. No regulated industry, no third-party protected material. Application names and icons in the mixer list are read at runtime from the user's own installed apps by the OS; no third-party content is bundled or distributed.
```
