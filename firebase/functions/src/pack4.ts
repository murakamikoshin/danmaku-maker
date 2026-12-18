/**
 * 弾幕パック4(1.6.0)の11パターン。弾の出し方と、専用の弾の動き(印 = script 50〜55)。
 * アプリの DanmakuCore/Sources/DanmakuCore/Pack4Patterns.swift と同じ計算(式を変えたら、両方を直して照合データを作り直す)。
 */
import { BEAM_SCRIPT } from "./adpatterns.js";
import { holdBullet, type BossBullet } from "./bossscripts.js";
import { type Emitter } from "./validate.js";

const W = 360, H = 540;

export const PACK4_PATTERNS = ["zoneRain", "encircle", "slideLaser", "uprising", "pinball", "wrapShot", "trailDrop", "stepShot", "pendulum", "constellation", "proximity"] as const;
export const isPack4Pattern = (t: string): boolean => (PACK4_PATTERNS as readonly string[]).includes(t);
/** 位置を使わないパック4のパターン(アプリの Emitter.positionless に入っているもの) */
export const PACK4_POSITIONLESS = ["zoneRain", "encircle", "slideLaser", "uprising", "constellation"] as const;
/** 向きを回せないパック4のパターン(アプリの Emitter.canRotate で除くもの) */
export const PACK4_NO_ROTATE = ["zoneRain", "slideLaser", "uprising", "constellation"] as const;

export const MARK_SCRIPT = 50, PINBALL_SCRIPT = 51, WRAP_SCRIPT = 52, STEP_SCRIPT = 53, PENDULUM_SCRIPT = 54, PROXIMITY_SCRIPT = 55;
const PROXIMITY_COUNT = 6, PROXIMITY_SPEED = 0.55;

const bullet = (x: number, y: number, vx: number, vy: number, color: number, script = 0): BossBullet =>
  ({ x, y, vx, vy, color, turn: 0, homeLeft: 0, accel: 0, maxSpeed: 0, bounces: 0, script, age: 0 });
/** チャージビーム(アプリの Bullet.beam と同じ) */
const beam = (x: number, y: number, a: number, color: number, sweep = 0, fireTime = 0): BossBullet =>
  ({ x, y, vx: Math.cos(a), vy: Math.sin(a), color, turn: sweep, homeLeft: fireTime, accel: 0, maxSpeed: 0, bounces: 1, script: BEAM_SCRIPT, age: 0 });

/** パック4の弾の出し方(アプリの Emit.emitPack4 と同じ) */
export function emitPack4(m: Emitter, k: number, cx: number, cy: number, px: number, py: number, rng: () => number, out: BossBullet[], maxBullets: number) {
  const sp = m.v * 60;
  const n = Math.max(1, m.c);
  const deg = Math.PI / 180;
  const off = (m.a ?? 0) * deg;
  const push = (b: BossBullet) => { if (out.length < maxBullets) out.push(b); };
  const fan = (base: number, j: number) => base + (n > 1 ? (j / (n - 1) - 0.5) * m.r * deg : 0);
  const mark = (x: number, y: number, size: number, circle: boolean, time: number): BossBullet => {
    const b = bullet(x, y, 0, 0, m.k, MARK_SCRIPT);
    b.fuse = time; b.u1 = size; b.u3 = circle ? 1 : 0;
    return b;
  };
  switch (m.t) {
    case "zoneRain": {
      const half = Math.min(90, Math.max(20, Math.abs(m.r))) / 2 + 10;
      const x0 = Math.min(W - half, Math.max(half, px));
      push(mark(x0, H / 2, half, false, 1.3));
      for (let j = 0; j < n; j++) {
        const x = x0 + (rng() * 2 - 1) * half;
        const delay = 0.9 + rng() * 0.35;
        const speed = sp * (0.9 + rng() * 0.3);
        push(holdBullet(x, -6, delay, speed, Math.PI / 2, false, 0, m.k));
      }
      break;
    }
    case "encircle": {
      const R = 110;
      push(mark(px, py, R, true, 0.8));
      for (let j = 0; j < n; j++) {
        const a = (j * 2 * Math.PI) / n + k * 0.4 + off;
        const x = px + Math.cos(a) * R, y = py + Math.sin(a) * R;
        if (x < -10 || x > W + 10 || y < -10 || y > H + 10) continue;
        push(holdBullet(x, y, 0.8, sp * 0.8, a + Math.PI, false, 0, m.k));
      }
      break;
    }
    case "slideLaser": {
      const fromLeft = k % 2 === 0;
      const speed = sp * 0.9 * (fromLeft ? 1 : -1);
      for (let j = 0; j < n; j++) {
        const x = fromLeft ? 8 + j * 36 : W - 8 - j * 36;
        const q = beam(x, -10, Math.PI / 2, m.k, 0, 2.2);
        q.gravity = speed;
        push(q);
      }
      break;
    }
    case "uprising":
      for (let j = 0; j < n; j++) {
        const x = 12 + rng() * (W - 24);
        const a = -Math.PI / 2 + (rng() - 0.5) * 0.4;
        push(bullet(x, H + 6, Math.cos(a) * sp * 0.6, Math.sin(a) * sp * 0.6, m.k));
      }
      break;
    case "pinball": {
      const b = Math.atan2(py - cy, px - cx) + off;
      for (let j = 0; j < n; j++) {
        const a = fan(b, j);
        const q = bullet(cx, cy, Math.cos(a) * sp, Math.sin(a) * sp, m.k, PINBALL_SCRIPT);
        q.u0 = 3;
        push(q);
      }
      break;
    }
    case "wrapShot":
      for (let j = 0; j < n; j++) {
        const a = (j * 2 * Math.PI) / n + k * m.r * deg + off;
        const q = bullet(cx, cy, Math.cos(a) * sp, Math.sin(a) * sp, m.k, WRAP_SCRIPT);
        q.u0 = 1;
        push(q);
      }
      break;
    case "trailDrop": {
      const b = Math.atan2(py - cy, px - cx) + off;
      for (let j = 0; j < n; j++) {
        const a = fan(b, j);
        const vx = Math.cos(a) * sp, vy = Math.sin(a) * sp;
        push(bullet(cx, cy, vx, vy, m.k));
        for (let s = 1; s <= 12; s++) {
          const t = s * 0.25;
          const x = cx + vx * t, y = cy + vy * t;
          if (x < -8 || x > W + 8 || y < -8 || y > H + 8) break;
          push(holdBullet(x, y, t, 0, a, false, 0, m.k, 1.2));
        }
      }
      break;
    }
    case "stepShot":
      for (let j = 0; j < n; j++) {
        const a = (j * 2 * Math.PI) / n + k * m.r * deg + off;
        const q = bullet(cx, cy, Math.cos(a) * sp * 1.6, Math.sin(a) * sp * 1.6, m.k, STEP_SCRIPT);
        q.u0 = 0.3;
        push(q);
      }
      break;
    case "pendulum": {
      const amp = Math.min(80, Math.max(10, Math.abs(m.r))) * deg;
      for (let j = 0; j < n; j++) {
        const q = bullet(cx, cy, 0, 0, m.k, PENDULUM_SCRIPT);
        q.turn = 2.2;
        q.u0 = cx; q.u1 = cy; q.u2 = Math.PI / 2 + off; q.u3 = amp;
        q.maxSpeed = sp * 0.7;
        q.fuse = (j * 2 * Math.PI) / n + k * 0.7;
        push(q);
      }
      break;
    }
    case "constellation":
      for (let j = 0; j < n; j++) {
        let x = 20 + rng() * (W - 40);
        const y = 30 + rng() * (H * 0.55 - 30);
        if (Math.abs(x - px) < 60 && Math.abs(y - py) < 90) x = x < px ? Math.max(20, px - 60) : Math.min(W - 20, px + 60);
        const a = Math.atan2(py - y, px - x);
        push(bullet(x, y, Math.cos(a) * sp, Math.sin(a) * sp, m.k, 3));
      }
      break;
    case "proximity": {
      const b = Math.atan2(py - cy, px - cx) + off;
      for (let j = 0; j < n; j++) {
        const a = fan(b, j);
        const q = bullet(cx, cy, Math.cos(a) * sp, Math.sin(a) * sp, m.k, PROXIMITY_SCRIPT);
        q.u0 = 64;
        push(q);
      }
      break;
    }
    default:
      break;
  }
}

/** パック4の弾の1ステップ(アプリの Bullet.advancePack4Script と同じ)。パック4の弾でなければ null */
export function stepPack4(b: BossBullet, dt: number, px: number, py: number): "alive" | "gone" | "burst" | null {
  switch (b.script) {
    case MARK_SCRIPT:
      b.age += dt;
      return b.age >= (b.fuse ?? 0) ? "gone" : "alive";
    case PINBALL_SCRIPT:
      b.x += b.vx * dt; b.y += b.vy * dt;
      if ((b.u0 ?? 0) > 0) {
        if (b.x < 0) { b.x = -b.x; b.vx = -b.vx; b.u0 = (b.u0 ?? 0) - 1; }
        else if (b.x > W) { b.x = 2 * W - b.x; b.vx = -b.vx; b.u0 = (b.u0 ?? 0) - 1; }
        if ((b.u0 ?? 0) > 0) {
          if (b.y < 0 && b.vy < 0) { b.y = -b.y; b.vy = -b.vy; b.u0 = (b.u0 ?? 0) - 1; }
          else if (b.y > H && b.vy > 0) { b.y = 2 * H - b.y; b.vy = -b.vy; b.u0 = (b.u0 ?? 0) - 1; }
        }
      }
      return "alive";
    case WRAP_SCRIPT:
      b.x += b.vx * dt; b.y += b.vy * dt;
      if ((b.u0 ?? 0) > 0) {
        if (b.x < -6) { b.x += W + 12; b.u0 = (b.u0 ?? 0) - 1; }
        else if (b.x > W + 6) { b.x -= W + 12; b.u0 = (b.u0 ?? 0) - 1; }
      }
      return "alive";
    case STEP_SCRIPT: {
      b.age += dt;
      const k = Math.floor(b.age / (b.u0 ?? 1));
      if (k % 2 === 0) { b.x += b.vx * dt; b.y += b.vy * dt; }
      return "alive";
    }
    case PENDULUM_SCRIPT: {
      b.age += dt;
      const r = b.maxSpeed * b.age;
      const ang = (b.u2 ?? 0) + (b.u3 ?? 0) * Math.sin(b.turn * b.age + (b.fuse ?? 0));
      b.x = (b.u0 ?? 0) + Math.cos(ang) * r;
      b.y = (b.u1 ?? 0) + Math.sin(ang) * r;
      return "alive";
    }
    case PROXIMITY_SCRIPT: {
      b.x += b.vx * dt; b.y += b.vy * dt;
      const dx = b.x - px, dy = b.y - py;
      const u0 = b.u0 ?? 0;
      return dx * dx + dy * dy < u0 * u0 ? "burst" : "alive";
    }
    default:
      return null;
  }
}

/** 近接信管がはじけて出る弾の輪(アプリの Bullet.proximityChildren と同じ) */
export function proximityChildren(b: BossBullet, count?: number): BossBullet[] {
  const speed = Math.sqrt(b.vx * b.vx + b.vy * b.vy) * PROXIMITY_SPEED;
  const base = Math.atan2(b.vy, b.vx);
  const out: BossBullet[] = [];
  const n = count ?? PROXIMITY_COUNT;   // はじける数(1.6.3。発射台の bk)
  for (let j = 0; j < n; j++) {
    const a = base + (j * 2 * Math.PI) / n;
    out.push(bullet(b.x, b.y, Math.cos(a) * speed, Math.sin(a) * speed, b.color));
  }
  return out;
}
