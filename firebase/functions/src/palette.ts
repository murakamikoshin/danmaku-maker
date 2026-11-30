export const PALETTE = ["#ff6b9d", "#5ce1e6", "#ffd166", "#b28dff", "#7cf29c", "#2a1838", "#ffffff", "#ff4d4d", "#4d7cff"];

/** テーマごとの弾の色と背景色(アプリの Skin と同じ値)。6つ目は 1.4.3 からの黒っぽい暗い色、7つ目は 1.5.1 からの真っ白、8つ目と9つ目は 1.5.2 からのテーマの6色目・7色目 */
export const THEME_PALETTES: Record<string, { bullets: string[]; background: string }> = {
  sakura: { bullets: ["#ff8fb8", "#ffc4dd", "#ff5c8a", "#ffb38a", "#f2e6ff", "#3d1028", "#ffffff", "#c86bff", "#ff3d3d"], background: "#1a0a14" },
  ocean: { bullets: ["#3dd6d0", "#5aa9ff", "#9fe8ff", "#2f6fe0", "#7cf2c8", "#0b2238", "#ffffff", "#b28dff", "#ff8f7a"], background: "#04101f" },
  aurora: { bullets: ["#7cf29c", "#b28dff", "#5ce1e6", "#e8ff7a", "#ff8ae2", "#10261c", "#ffffff", "#ff5c5c", "#ffb347"], background: "#07120f" },
  gold: { bullets: ["#ffd54a", "#ffb300", "#fff0a0", "#ff8f00", "#ffe082", "#2e2208", "#ffffff", "#e0583a", "#a8782a"], background: "#1a1405" },
  neon: { bullets: ["#ff2e93", "#00f0ff", "#b6ff00", "#ff9e00", "#9d4dff", "#1a0a2e", "#ffffff", "#ff3131", "#2e5bff"], background: "#06001a" },
  rainbow: { bullets: ["#ff5c5c", "#ffb347", "#fff06a", "#6ce08a", "#6aa8ff", "#1c1c2c", "#ffffff", "#4b5cff", "#b56bff"], background: "#0b0b1e" },
  xmas: { bullets: ["#e83a3a", "#3fc46b", "#ffd54a", "#f4f8ff", "#8fd8ff", "#2a0c12", "#ffffff", "#ff9ec4", "#b07bff"], background: "#08141c" },
};
