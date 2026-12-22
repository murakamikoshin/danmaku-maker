/**
 * 弾幕パック5(1.7.0)の8パターン。針と光線。
 * アプリの DanmakuCore/Sources/DanmakuCore/Pack5Patterns.swift と同じ計算(式を変えたら、両方を直して照合データを作り直す)。
 */
import { BEAM_SCRIPT } from "./adpatterns.js";
import { holdBullet, type BossBullet } from "./bossscripts.js";
import { NEEDLE_LOOK } from "./pack3.js";
import { type Emitter } from "./validate.js";

const W = 360;

export const PACK5_PATTERNS = ["needleRing", "needleRain", "needleChase", "needleSpiral", "wideBeam", "twinBeam", "spinBeam", "fanBeam"] as const;
export const isPack5Pattern = (t: string): boolean => (PACK5_PATTERNS as readonly string[]).includes(t);

const beam = (x: number, y: number, a: number, color: number, sweep = 0, fireTime = 0): BossBullet =>
  ({ x, y, vx: Math.cos(a), vy: Math.sin(a), color, turn: sweep, homeLeft: fireTime, accel: 0, maxSpeed: 0, bounces: 1, script: BEAM_SCRIPT, age: 0 });

/** パック5の弾の出し方(アプリの Emit.emitPack5 と同じ) */
export function emitPack5(m: Emitter, k: number, cx: number, cy: number, px: number, py: number, rng: () => number, out: BossBullet[], maxBullets: number) {
  const sp = m.v * 60;
  const n = Math.max(1, m.c);
  const deg = Math.PI / 180;
  const off = (m.a ?? 0) * deg;
  const push = (b: BossBullet) => { if (out.length < maxBullets) out.push(b); };
  const needle = (x: number, y: number, a: number, speed: number, script = 0) => {
    for (let s = 0; s < 3; s++) {
      push({ x: x - Math.cos(a) * 6 * s, y: y - Math.sin(a) * 6 * s, vx: Math.cos(a) * speed, vy: Math.sin(a) * speed, color: m.k, turn: 0, homeLeft: 0, accel: 0, maxSpeed: 0, bounces: 0, script, age: 0, look: NEEDLE_LOOK });
    }
  };
  const fan = (base: number, j: number) => base + (n > 1 ? (j / (n - 1) - 0.5) * m.r * deg : 0);
  switch (m.t) {
    case "needleRing":
      for (let j = 0; j < n; j++) needle(cx, cy, (j * 2 * Math.PI) / n + k * m.r * deg + off, sp);
      break;
    case "needleRain":
      for (let j = 0; j < n; j++) {
        const x = 12 + rng() * (W - 24);
        for (let s = 0; s < 3; s++) push(holdBullet(x, 14 - 6 * s, 0.6, sp * 1.4, Math.PI / 2, false, NEEDLE_LOOK, m.k));
      }
      break;
    case "needleChase": {
      const b = Math.atan2(py - cy, px - cx) + off;
      for (let j = 0; j < n; j++) needle(cx, cy, fan(b, j), sp, 1);
      break;
    }
    case "needleSpiral":
      for (let j = 0; j < n; j++) {
        const a = (j * 2 * Math.PI) / n + off;
        needle(cx, cy, a + k * m.r * deg, sp);
        needle(cx, cy, a - k * m.r * deg, sp);
      }
      break;
    case "wideBeam": {
      const b = Math.atan2(py - cy, px - cx) + off;
      for (let j = 0; j < n; j++) { const q = beam(cx, cy, fan(b, j), m.k, 0, 0.9); q.radius = 30; push(q); }
      break;
    }
    case "twinBeam": {
      const a = Math.atan2(py - cy, px - cx) + off;
      for (let j = 0; j < n; j++) {
        const d = (j - (n - 1) / 2) * 44;
        push(beam(cx - Math.sin(a) * d, cy + Math.cos(a) * d, a, m.k, 0, 0.7));
      }
      break;
    }
    case "spinBeam": {
      const fire = 2.4;
      const sweep = Math.max(20, Math.abs(m.r)) * 1.5 * deg * (k % 2 === 0 ? 1 : -1);
      for (let j = 0; j < n; j++) push(beam(cx, cy, (j * 2 * Math.PI) / n + Math.PI / 2 + Math.PI / n + off, m.k, sweep / fire, fire));
      break;
    }
    case "fanBeam": {
      const b = Math.atan2(py - cy, px - cx) + off;
      for (let j = 0; j < n; j++) {
        const q = beam(cx, cy, fan(b, k % 2 === 0 ? j : n - 1 - j), m.k, 0, 0.35) as BossBullet & { bc?: number };
        q.bc = 1 + 0.15 * j;
        push(q);
      }
      break;
    }
  }
}
