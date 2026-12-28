// アプリのポップオーバーを HTML で組み立てる。README の画面画像とデモ動画（../demo）が使う。
// ポップオーバーの構造は ContentView / AppRowView をそのまま写している。
// アプリ側のレイアウトや文言を変えたら、ここも合わせること。
// デモ動画の版下（../demo/video.html）も、ここのポップオーバーをそのまま使う（末尾の ?mode=video）。

(() => {
  const params = new URLSearchParams(location.search);
  const lang = params.get("lang") === "en" ? "en" : "ja";
  const version = (window.META && window.META.version) || "1.0";

  document.documentElement.lang = lang;

  /** { ja, en } の値をいまの言語で取り出す。それ以外はそのまま。 */
  const t = (v) => (v && typeof v === "object" && ("ja" in v || "en" in v) ? v[lang] : v);

  // Mixaround 自身の文言。bundle/<言語>.lproj/Localizable.strings と同じにする。
  const UI = {
    ja: {
      all: "すべて",
      search: "アプリを検索",
      showAll: "全アプリ",
      muted: "ミュート",
      defaultOutput: "既定の出力",
      settings: "設定",
      quit: "終了",
      ducking: (name) => `${name} のため音量を下げています`,
      duckToggle: "通話中は自動で音量を下げる",
      duckLevel: "下げる音量",
      duckMic: "マイクの使用も引き金にする",
      login: "ログイン時に起動",
    },
    en: {
      all: "All",
      search: "Search apps",
      showAll: "Show all",
      muted: "Muted",
      defaultOutput: "Default Output",
      settings: "Settings",
      quit: "Quit",
      ducking: (name) => `${name} — other apps lowered`,
      duckToggle: "Lower other apps during calls",
      duckLevel: "Lower to",
      duckMic: "Also when the mic is in use",
      login: "Launch at login",
    },
  }[lang];

  // ─── 小さな道具 ───────────────────────────────────────────

  function h(tag, attrs, ...children) {
    const el = document.createElement(tag);
    for (const [key, value] of Object.entries(attrs || {})) {
      if (value == null || value === false) continue;
      if (key === "style") {
        for (const [prop, v] of Object.entries(value)) {
          if (prop.startsWith("--")) el.style.setProperty(prop, v);
          else el.style[prop] = v;
        }
      } else if (key === "text") el.textContent = value;
      else if (key === "html") el.innerHTML = value;
      else el.setAttribute(key, value);
    }
    for (const child of children.flat(Infinity)) {
      if (child == null || child === false) continue;
      el.append(child instanceof Node ? child : document.createTextNode(child));
    }
    return el;
  }

  /** SF Symbol を文字の大きさ（pt）で置く。色は currentColor。 */
  function sym(name, size, style) {
    const info = window.SYMBOLS[name];
    if (!info) throw new Error(`SF Symbol が書き出されていません: ${name}`);
    return h("span", {
      class: "sym",
      style: {
        width: `${info.w * size}px`,
        height: `${info.h * size}px`,
        webkitMaskImage: `url(${info.src})`,
        maskImage: `url(${info.src})`,
        ...style,
      },
    });
  }

  const icon = (key) => h("img", { src: `build/assets/icons/${key}.png`, alt: "" });
  const divider = (cls) => h("div", { class: `divider ${cls || ""}` });
  const pct = (v) => `${Math.round(v * 100)}%`;

  // ─── ポップオーバー ───────────────────────────────────────

  function slider(value, { disabled = false } = {}) {
    // つまみはトラックの内側を動く。塗りはつまみの中心まで。
    const knobLeft = `calc((100% - 18px) * ${value})`;
    return h("div", { class: `slider ${disabled ? "disabled" : ""}` },
      h("div", { class: "track" }),
      h("div", { class: "fill", style: { width: `calc(${knobLeft} + 9px)` } }),
      h("div", { class: "knob", style: { left: knobLeft } }),
    );
  }

  function checkbox(on) {
    return h("span", { class: `checkbox ${on ? "on" : ""}` }, on ? sym("checkmark", 8.5) : null);
  }

  /** レベルメーターと、その上に乗る左右バランスの区切りのつまみ（AppRowView.meterBar）。 */
  function meter(level, balance, showsKnob) {
    const color = level < 0.7 ? "var(--green)" : level < 0.9 ? "var(--yellow)" : "var(--red)";
    const b = Math.max(-1, Math.min(1, balance || 0));
    return h("div", { class: "meterbox" },
      h("div", { class: "meter" },
        h("div", { class: "level", style: { width: `${Math.min(1, Math.max(0, level)) * 100}%`, background: color } }),
      ),
      h("div", { class: `knob ${b === 0 ? "" : "off"} ${showsKnob ? "" : "hidden"}`, style: { left: `${((b + 1) / 2) * 100}%` } }),
    );
  }

  function menu(items, checked) {
    // AppRowView.outputMenu と同じ並び: 既定の出力 / 区切り / デバイス名順
    return h("div", { class: "menu" },
      h("div", { class: "mi" }, h("span", { class: "tick" }), UI.defaultOutput),
      h("div", { class: "sep" }),
      items.map((item) => {
        const name = t(item);
        const on = name === t(checked);
        return h("div", { class: `mi ${on ? "hl" : ""}` },
          h("span", { class: "tick" }, on ? sym("checkmark", 11) : null),
          name,
        );
      }),
    );
  }

  function row(r) {
    const showsControls = r.hover || r.muted || r.output || r.volume < 0.999 || !!r.balance;

    const output = showsControls
      ? h("span", { class: `hstack output ${r.output ? "routed" : ""}` },
          sym(r.output ? "hifispeaker.fill" : "hifispeaker", 10),
          r.output ? h("span", { text: t(r.output) }) : null,
        )
      : null;

    if (r.menu && output) {
      // 出力先ボタンの真下に開く。
      output.style.position = "relative";
      output.append(menu(r.menu, r.output));
    }

    const titleline = h("div", { class: "hstack titleline" },
      h("span", { class: "name", text: t(r.name) }),
      r.ducked ? h("span", { class: "badge" }, sym("arrow.down.right.circle.fill", 9.5)) : null,
      h("span", { class: "spacer", style: { minWidth: "6px" } }),
      output,
      h("span", { class: `pct vol ${r.muted ? "muted" : ""}`, text: r.muted ? UI.muted : pct(r.volume) }),
    );

    const controlline = h("div", { class: "hstack controlline" },
      h("span", { class: `mute ${r.muted ? "on" : ""} ${showsControls ? "" : "hidden"}` },
        sym(r.muted ? "speaker.slash.fill" : "speaker.wave.2.fill", 12),
      ),
      h("div", { class: "stack" },
        slider(r.volume, { disabled: r.muted }),
        meter(r.level, r.balance, showsControls),
      ),
    );

    return h("div", { class: "row" },
      h("div", { class: "hstack body" },
        h("div", { class: "icon" }, icon(r.icon)),
        h("div", { class: "col" }, titleline, controlline),
      ),
      divider("rowdivider"),
    );
  }

  function popover(p, z) {
    const header = h("div", { class: "hstack header" },
      h("span", { style: { color: "var(--accent)", display: "flex" } }, sym("slider.vertical.3", 13)),
      h("span", { class: "title", text: "Mixaround" }),
      h("span", { class: "spacer" }),
      h("span", { class: "hstack device" },
        sym("hifispeaker", 12),
        h("span", { class: "name", text: t(p.device) }),
        sym("chevron.down", 8),
      ),
    );

    const master = h("div", { class: "hstack master" },
      h("span", { class: "speaker" }, sym("speaker.wave.3.fill", 12.5)),
      h("span", { class: "label", text: UI.all }),
      slider(p.master),
      h("span", { class: "pct", style: { width: "38px" }, text: pct(p.master) }),
    );

    const search = h("div", { class: "hstack search" },
      h("span", { style: { color: "var(--secondary)", display: "flex" } }, sym("magnifyingglass", 10)),
      h("span", { class: "placeholder", text: UI.search }),
      h("span", { class: "hstack check" }, checkbox(false), UI.showAll),
    );

    const list = h("div", { class: "list" }, p.rows.map(row));

    const banner = p.banner
      ? h("div", { class: "hstack banner" },
          sym("waveform.badge.mic", 10.5),
          h("span", { text: UI.ducking(t(p.banner)) }),
        )
      : null;

    const s = p.settings;
    const settings = s
      ? h("div", { class: "settings" },
          h("div", { class: "group" },
            h("span", { class: "hstack check big" }, checkbox(s.ducking), UI.duckToggle),
            h("div", { class: "hstack level" },
              h("span", { text: UI.duckLevel }),
              slider(s.level),
              h("span", { class: "pct", text: pct(s.level) }),
            ),
            h("span", { class: "hstack check small" }, checkbox(s.mic), UI.duckMic),
          ),
          h("div", { class: "group" },
            h("span", { class: "hstack check big" }, checkbox(s.login), UI.login),
          ),
        )
      : null;

    const footer = h("div", { class: "hstack footer" },
      h("span", { class: "hstack settings-button" },
        sym(s ? "chevron.down" : "gearshape", s ? 8 : 10.5),
        UI.settings,
      ),
      h("span", { class: "spacer" }),
      h("span", { class: "pct", text: `v${version}` }),
      h("span", { class: "spacer" }),
      h("span", { text: UI.quit }),
    );

    return h("div", { class: "popover", style: { "--z": z } },
      header, master, search, divider(), list, banner,
      settings ? [divider(), settings] : null,
      divider(), footer,
    );
  }

  const canvas = document.getElementById("canvas");

  /** README の画面画像（800×500）。全リポジトリ共通の地に、ポップオーバーだけを置く。 */
  function layoutReadme() {
    document.body.style.background = "#222226";
    const pop = popover(window.README_POPOVER, 1.35);
    pop.style.position = "absolute";
    canvas.append(pop);
    const { width, height } = pop.getBoundingClientRect();
    pop.style.left = `${(800 - width) / 2 / 1.35}px`;
    pop.style.top = `${(500 - height) / 2 / 1.35}px`;
  }

  if (params.get("mode") === "video") {
    // デモ動画の版下（../demo/video.html）には、配置をせず部品だけを渡す。
    // ポップオーバーをここと別に組むと、アプリの画面を変えたときに片方だけ古くなる。
    window.AM = { popover, sym, h, t };
  } else {
    // 画像とフォントの読み込みは、render.sh が Chrome に渡す --virtual-time-budget で待つ。
    layoutReadme();
  }
})();
