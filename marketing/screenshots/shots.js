// 版下に出すアプリ・デバイスの名前と、README の画面画像の状態。
//
// 画面の状態は、アプリが実際にその状況で出す表示に合わせること。
//   - 一覧の並びは「再生中 → 名前順 → システム音は最後」
//     （AudioAppEnumerator.group と同じ）
//   - 音量が 100% 未満・ミュート・出力先の振り分け・バランスがある行は、
//     ミュートボタン・出力先ボタン・バランスのつまみが常に見える
//     （AppRowView.showsControls）
//   - メーターは音量を掛けた後のレベル（ProcessTap の displayPeak）。
//     30% の行は 100% の行より短く、ミュート中は伸びない
//   - バランスはメーターの上の区切りのつまみ。中央なら灰色、動かすと青
//   - ダッキング中も表示する音量は利用者が決めた値のまま。行に橙の印が付く
//
// { ja, en } の形の値は言語ごとに切り替わる。アプリ名とデバイス名は macOS が
// 返す名前なので、その言語の Mac で実際に出る名前にする（英語の Mac では
// 「ミュージック」ではなく「Music」）。Mixaround 自身の文言は app.js の UI。

const APP = {
  chrome: { name: "Google Chrome", icon: "chrome" },
  facetime: { name: "FaceTime", icon: "facetime" },
  music: { name: { ja: "ミュージック", en: "Music" }, icon: "music" },
  // どのアプリにも属さない音（通知音・効果音）をまとめた行。
  system: { name: { ja: "システム音", en: "System Sounds" }, icon: "system" },
};

const DEVICE = {
  speaker: { ja: "MacBook Air のスピーカー", en: "MacBook Air Speakers" },
  airpods: "AirPods Pro",
  usb: "USB Audio Device",
};

// README の画面画像（docs/images/screen.png）
window.README_POPOVER = {
  device: DEVICE.speaker,
  master: 0.62,
  rows: [
    { ...APP.chrome, volume: 0.3, level: 0.21 },
    { ...APP.music, volume: 0.8, level: 0.56 },
    { ...APP.system, volume: 1.0, muted: true, level: 0 },
  ],
};
