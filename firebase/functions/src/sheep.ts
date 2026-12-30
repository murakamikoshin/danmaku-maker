/**
 * 羊王(bossLook 15。2027 年・未年のお正月の期間限定)の技。アプリの DanmakuCore/Sheep.swift と 1 ビットも違わないように、同じ順番で計算する。
 * 竜王(dragon.ts)と同じ仕組みに乗る: DragonState の 構え → 技 → 硬直 → 休み、範囲攻撃(zones)、本体のずれ(boff)、当たったあとの無敵(inv)。
 * 羊王の部分は偶数ステップ(60Hz)だけ進める。速さは px/フレーム(弾は ×60 で px/秒)。
 * 見た目だけのもの(雲・予告の印・演出の合図)は持たない。ただし、乱数を引く順番はアプリと同じにする(雲の乱数も引く)。
 */
import type { BossBullet } from "./bossscripts.js";
import { DRAGON_BODY, DRAGON_PLAIN, Shape, Stage, bossPos, zoneOf, type DragonEnv, type Safe } from "./dragon.js";
import type { SheepPair } from "./sheepstate.js";

const W = 360, H = 540, TAU = 2 * Math.PI;
export const SHEEP_LOOK = 15;
export const SHEEP_RADIUS = 56;
export const SHEEP_MOVES = ["sheepCount", "sheepDoze", "sheepFlip", "sheepClouds", "sheepOmen", "sheepKuji", "sheepMochi", "sheepKoma", "sheepRoll", "sheepDawn"] as const;
export const sheepMoveIndex = (t: string): number => (SHEEP_MOVES as readonly string[]).indexOf(t);

export const SHEEP_LAMB = 60, SHEEP_DREAM = 61, SHEEP_CHASE = 62, SHEEP_POL = 63, SHEEP_NASU = 64, SHEEP_HELD = 65, SHEEP_TOP = 66;
const WINDUP = 30, RECOVER = 15, REST = 50;
/** 夢の時間(アプリの SheepState.dreamSpeed・dreamMaxRate・dreamMaxBank) */
const DREAM_SPEED = 198, DREAM_MAX_RATE = 2.5, DREAM_MAX_BANK = 1;
const STEP = 1 / 120;

/** BulletLook.Kind の番号(アプリと同じ並び)。look = 16 + 番号 × 2 + (姿 > 0) */
const KIND = { lamb: 36, wool: 37, nmare: 38, day: 39, night: 40, fluff: 41, taka: 42, nasu: 43, kuji: 44, koban: 45, mochi: 46, koma: 47, kospark: 48, fleece: 49 } as const;
type Kind = keyof typeof KIND;
type SB = BossBullet & { wc?: boolean };

const dv = <T>(lv: number, a: T, b: T, c: T, e: T): T => (lv === 0 ? a : lv === 1 ? b : lv === 2 ? c : e);
const clamp = (v: number, a: number, b: number) => Math.max(a, Math.min(b, v));
/** Swift の .rounded()(0 から遠いほうへ)と同じ丸め */
const rnd = (v: number) => (v < 0 ? -Math.round(-v) : Math.round(v));
const round6 = (v: number) => Math.floor(v * 1e6 + 0.5) / 1e6;

const point = (e: DragonEnv, dx: number, dy: number) => { const b = bossPos(e); return { x: b.x + dx * e.scale, y: b.y + dy * e.scale }; };
const mouth = (e: DragonEnv) => point(e, -2, 44);
const chest = (e: DragonEnv) => point(e, 0, 30);
const fruit = (e: DragonEnv) => point(e, -2, 82);
const horn = (e: DragonEnv, right: boolean) => (right ? point(e, 74, -18) : point(e, -82, -16));
const hoof = (e: DragonEnv, right: boolean) => (right ? point(e, 28, 140) : point(e, -28, 140));
const halo = (e: DragonEnv) => point(e, 0, -36);
const ball = (e: DragonEnv) => { const b = bossPos(e); return { x: b.x, y: b.y + 24 * e.d.sheep.bscale * e.scale }; };
const ballR = (e: DragonEnv) => 56 * e.d.sheep.bscale * e.scale;
const aimFrom = (e: DragonEnv, o: { x: number; y: number }) => Math.atan2(e.py() - o.y, e.px() - o.x);

const blank = (x: number, y: number): SB => ({ x, y, vx: 0, vy: 0, color: 0, turn: 0, homeLeft: 0, accel: 0, maxSpeed: 0, bounces: 0, script: 0, age: 0 });

/** 羊王の弾を出す(アプリの sheepFire)。出せなければ null */
function fire(e: DragonEnv, kind: Kind, x: number, y: number, a: number, s: number, r: number, life = 0, script = DRAGON_PLAIN, gravity = 0): SB | null {
  const bs = e.bullets();
  if (bs.length >= e.maxBullets) return null;
  const b = blank(x, y);
  b.vx = Math.cos(a) * s * 60; b.vy = Math.sin(a) * s * 60;
  b.look = 16 + KIND[kind] * 2 + (e.d.lv > 0 ? 1 : 0);
  b.script = script;
  b.radius = r;
  b.fuse = life > 0 ? life / 60 : 0;
  b.gravity = gravity * 3600;
  bs.push(b);
  return b;
}

/** 技を始める(アプリの sheepStart) */
export function sheepStart(e: DragonEnv, move: number, lv: number) {
  const d = e.d;
  d.move = move; d.lv = lv; d.pc = 0;
  d.stage = Stage.Windup; d.stageStart = d.frame;
}

/** 弾の専用の動き。扱わないなら null(アプリの advanceSheepScript) */
export function stepSheepBullet(b: BossBullet, dt: number, px: number, py: number): "alive" | "gone" | null {
  switch (b.script) {
    case SHEEP_LAMB: case SHEEP_POL:
      b.age += dt;
      b.x += b.vx * dt; b.y += b.vy * dt;
      return "alive";
    case SHEEP_DREAM:
      b.age += dt;
      return "alive";
    case SHEEP_CHASE: {
      b.age += dt;
      if ((b.fuse ?? 0) > 0 && b.age >= (b.fuse ?? 0)) return "gone";
      // 自機のすぐそば(12px 以内)では曲がらない。真後ろになったら、いつも同じ向きに曲がる(アプリと同じ。計算の最後の桁の差で向きが分かれないように)
      const ex = px - b.x, ey = py - b.y;
      if (ex * ex + ey * ey >= 144) {
        let d = Math.atan2(ey, ex) - Math.atan2(b.vy, b.vx);
        while (d > Math.PI) d -= 2 * Math.PI;
        while (d < -Math.PI) d += 2 * Math.PI;
        if (Math.abs(d) > Math.PI - 0.02) d = Math.PI - 0.02;
        const m = b.turn * dt, da = Math.min(m, Math.max(-m, d));
        const c = Math.cos(da), s = Math.sin(da), nvx = b.vx * c - b.vy * s;
        b.vy = b.vx * s + b.vy * c; b.vx = nvx;
      }
      b.x += b.vx * dt; b.y += b.vy * dt;
      return "alive";
    }
    case SHEEP_NASU:
      b.age += dt;
      if (b.homeLeft === 0) {
        b.maxSpeed += 3.3 * dt;
        b.vx = (b.u0 ?? 0) * b.maxSpeed * 60; b.vy = (b.u1 ?? 0) * b.maxSpeed * 60;
        b.x += b.vx * dt; b.y += b.vy * dt;
        if (b.y > H - 26) { b.homeLeft = 1; b.vx = (b.u2 ?? 0) * 60; b.vy = (b.u3 ?? 0) * 60; }
      } else {
        b.vy += 324 * dt;
        if ((b.vx > 0 && b.x > W - 8) || (b.vx < 0 && b.x < 8)) b.vx = -b.vx;
        b.x += b.vx * dt; b.y += b.vy * dt;
      }
      return "alive";
    case SHEEP_HELD: case SHEEP_TOP:
      b.age += dt;
      return (b.fuse ?? 0) < 0 ? "gone" : "alive";
    default:
      return null;
  }
}
/** 当たっても消えない羊王の弾(子羊・悪夢・餅の塊・独楽) */
export const isSheepPersistent = (b: BossBullet): boolean =>
  b.script === SHEEP_LAMB || b.script === SHEEP_CHASE || b.script === SHEEP_HELD || b.script === SHEEP_TOP;
/** 子羊が柵を跳び越えている間か(当たらない) */
export const lambInAir = (b: BossBullet): boolean => b.script === SHEEP_LAMB && (b.u2 ?? 0) === 0 && Math.abs(b.x - (b.u0 ?? 0)) < (b.u1 ?? 0);

/** 毎ステップ(120Hz。アプリの sheepStep)。tick は、進めたあとのステップ数 */
export function sheepStep(e: DragonEnv, tick: number, movedX: number, movedY: number) {
  const q = e.d.sheep;
  if (q.dreaming) {
    const dist = Math.sqrt(movedX * movedX + movedY * movedY);
    const bank = Math.min(DREAM_MAX_BANK, q.dreamBank + dist / DREAM_SPEED);
    const use = Math.min(bank, STEP * DREAM_MAX_RATE);
    q.dreamBank = bank - use;
    q.dreamStep = use;
    q.dreamAcc += use * 60;
  } else {
    q.dreamStep = 0;
  }
  if (tick % 2 === 0) sheepFrame(e);
  const s = e.d.sheep;
  const odd = tick % 2 !== 0;
  const c = ball(e), cr = ballR(e), use = s.dreamStep;
  for (const b of e.bullets()) {
    switch (b.script) {
      case SHEEP_DREAM:
        b.x += b.vx * use; b.y += b.vy * use;
        break;
      case DRAGON_BODY:
        b.x = c.x; b.y = c.y; b.radius = cr;
        break;
      case SHEEP_HELD: {
        const id = Math.trunc(b.u0 ?? 0);
        const p = s.pairs.find((x) => x.id === id);
        if (p && p.stage >= 0) {
          if ((b.u1 ?? 0) === 0) { b.x = p.ax; b.y = p.ay; } else { b.x = p.bx; b.y = p.by; }
        } else b.fuse = -1;
        break;
      }
      case SHEEP_TOP: {
        const k = Math.trunc(b.u0 ?? 0);
        const t = k < s.tops.length ? s.tops[k]! : null;
        if (t && !t.dead) {
          b.x = odd ? t.x + t.vx * 0.5 : t.x;
          b.y = odd ? t.y + t.vy * 0.5 : t.y;
          b.vx = t.vx * 60; b.vy = t.vy * 60;
        } else b.fuse = -1;
        break;
      }
      default: break;
    }
  }
}

/** のびた餅(線)が自機に当たっているか(アプリの sheepStrandHits) */
export function strandHits(e: DragonEnv): boolean {
  const px = e.px(), py = e.py();
  for (const p of e.d.sheep.pairs) {
    if (!(p.stage >= 1 && p.len > 0)) continue;
    const ux = Math.cos(p.a), uy = Math.sin(p.a);
    let ox = px - p.ax, oy = py - p.ay, pr = ox * ux + oy * uy;
    if (pr > 0 && pr < p.len && Math.abs(ox * uy - oy * ux) < 5) return true;
    if (p.stage === 2) {
      ox = px - p.bx; oy = py - p.by; pr = -(ox * ux + oy * uy);
      if (pr > 0 && pr < p.len && Math.abs(ox * uy - oy * ux) < 5) return true;
    }
  }
  return false;
}

/** 60Hz の 1 フレーム(アプリの dragonFrame の、羊王のとき) */
function sheepFrame(e: DragonEnv) {
  const d = e.d;
  d.frame += 1;
  const f = d.frame;
  d.sheep.dreamFrames = d.sheep.dreamAcc; d.sheep.dreamAcc = 0;
  if (d.inv > 0) d.inv -= 1;
  if (d.bind > 0) d.bind -= 1;
  switch (d.stage) {
    case Stage.Idle: break;
    case Stage.Windup:
      if (d.frame - d.stageStart >= WINDUP) { d.stage = Stage.Attack; d.stageStart = d.frame; d.pc = 0; d.resumeAt = f; }
      break;
    case Stage.Attack:
      if (f >= d.resumeAt && d.move >= 0) {
        if (!runMove(e, d.move)) {
          d.boffX = 0; d.boffY = 0;
          // アプリの SheepState.endMove(弾や餅は残す)
          const q = d.sheep;
          q.flipIn = 0; q.dreaming = false; q.dreamBank = 0; q.dreamStep = 0; q.bscale = 1; q.slips = null; q.dawn = null;
          d.stage = Stage.Recover; d.stageStart = d.frame;
        }
      }
      break;
    case Stage.Recover:
      if (d.frame - d.stageStart >= RECOVER) { d.stage = Stage.Rest; d.stageStart = d.frame; }
      break;
    case Stage.Rest:
      if (d.frame - d.stageStart >= REST) { d.stage = Stage.Idle; d.stageStart = d.frame; }
      break;
  }
  entities(e);
  // 範囲攻撃を進める(羊王は、四角と安全な円だけ)
  for (const z of d.zones) {
    z.t += 1;
    if (z.shape === Shape.Safe) {
      for (const c of z.safe) {
        c.x += c.vx;
        if (c.x < 50 || c.x > W - 50) c.vx = -c.vx;
      }
    }
  }
  d.zones = d.zones.filter((z) => !(z.t >= z.warn + z.dur));
}

/** 技の外で進めるもの(餅・くじの雨・独楽。アプリの sheepEntities) */
function entities(e: DragonEnv) {
  const d = e.d, q = d.sheep, lv = d.lv;
  let i = 0;
  while (i < q.pairs.length) {
    const p = q.pairs[i]!;
    if (p.stage < 0) {
      const hl = hoof(e, false), hr = hoof(e, true);
      p.hlx = hl.x; p.hly = hl.y; p.hrx = hr.x; p.hry = hr.y;
      p.d = dv(lv, 70, 84, 98, 112);
      p.tx = clamp(e.px(), p.d + 16, W - p.d - 16);
      p.ty = p.up ? clamp(e.py() + 84, 300, H - 30) : clamp(e.py() - dv(lv, 74, 68, 62, 56), 246, H - 130);
      p.tilt = (e.rng() - 0.5) * 50;
      p.fly = p.up ? 34 : 24;
      p.sink = dv(lv, 1.4, 1.8, 2.2, 2.6) * (p.up ? -0.7 : 1);
      p.sp = dv(lv, 1.0, 1.2, 1.4, 1.6);
      p.lmax = dv(lv, 230, 262, 292, 320);
      p.ax = hl.x; p.ay = hl.y; p.bx = hr.x; p.by = hr.y;
      for (let side = 0; side < 2; side++) {
        const b = fire(e, "mochi", side === 0 ? hl.x : hr.x, side === 0 ? hl.y : hr.y, 0, 0, 9, 0, SHEEP_HELD);
        if (b) { b.u0 = p.id; b.u1 = side; }
      }
      p.stage = 0; p.i = 0;
    }
    let done = false;
    if (p.stage === 0 && p.i >= p.fly) p.stage = 1;
    if (p.stage === 0) {
      p.i += 1;
      const u = p.i / p.fly, ee = 1 - (1 - u) * (1 - u), h = Math.sin(u * Math.PI) * 30;
      p.ax = p.hlx + (p.tx - p.d - p.hlx) * ee; p.ay = p.hly + (p.ty - p.tilt / 2 - p.hly) * ee - h;
      p.bx = p.hrx + (p.tx + p.d - p.hrx) * ee; p.by = p.hry + (p.ty + p.tilt / 2 - p.hry) * ee - h;
      p.a = Math.atan2(p.by - p.ay, p.bx - p.ax);
      p.len = Math.sqrt((p.bx - p.ax) * (p.bx - p.ax) + (p.by - p.ay) * (p.by - p.ay));
    } else {
      if (p.stage === 1) {
        if (p.len < p.lmax && p.ay < H - 40 && p.by < H - 40 && p.ay > 236 && p.by > 236 && !(p.ax <= 13 && p.bx >= W - 13)) {
          p.ax = Math.max(12, p.ax - p.sp); p.bx = Math.min(W - 12, p.bx + p.sp);
          p.ay += p.sink; p.by += p.sink;
          p.a = Math.atan2(p.by - p.ay, p.bx - p.ax);
          p.len = Math.sqrt((p.bx - p.ax) * (p.bx - p.ax) + (p.by - p.ay) * (p.by - p.ay));
        } else {
          p.len /= 2;
          p.avy = Math.max(0, p.sink); p.bvy = p.avy; p.avx = -0.4; p.bvx = 0.4;
          p.stage = 2;
        }
      }
      if (p.stage === 2) {
        if (p.len > 0) {
          p.len = Math.max(0, p.len - 7);
          p.avy += 0.07; p.bvy += 0.07;
          p.a = Math.atan2(p.by - p.ay, p.bx - p.ax);
          p.ax += p.avx; p.ay += p.avy; p.bx += p.bvx; p.by += p.bvy;
        } else {
          for (let side = 0; side < 2; side++) {
            const vx = side === 0 ? p.avx : p.bvx, vy = side === 0 ? p.avy : p.bvy;
            const b = fire(e, "mochi", side === 0 ? p.ax : p.bx, side === 0 ? p.ay : p.by, 0, 0, 9, 200, DRAGON_PLAIN, 0.07);
            if (b) { b.vx = vx * 60; b.vy = vy * 60; }
          }
          done = true;
        }
      }
    }
    if (done) q.pairs.splice(i, 1); else i += 1;
  }
  if (q.rainLeft > 0) {
    if (q.rainWait > 0) q.rainWait -= 1;
    if (q.rainWait === 0) {
      const x = 8 + e.rng() * (W - 16), a = Math.PI / 2 + (e.rng() - 0.5) * 0.16;
      const s = dv(lv, 2.2, 2.5, 2.8, 3.1) + e.rng() * 0.8;
      fire(e, "kuji", x, -8, a, s, 3);
      q.rainLeft -= 1;
      q.rainWait = q.rainGap;
    }
  }
  if (q.tops.length > 0) {
    let alive = false;
    for (const t of q.tops) {
      if (t.dead) continue;
      t.x += t.vx; t.y += t.vy;
      if (t.life > 0) {
        t.life -= 1;
        if (t.life === 0) t.dead = true;
      }
      if (!t.dead) alive = true;
    }
    if (!alive) q.tops = [];
  }
}

function runMove(e: DragonEnv, m: number): boolean {
  for (;;) {
    let r: number | null;
    switch (m) {
      case 0: r = moveCount(e); break;
      case 1: r = moveDoze(e); break;
      case 2: r = moveFlip(e); break;
      case 3: r = moveClouds(e); break;
      case 4: r = moveOmen(e); break;
      case 5: r = moveKuji(e); break;
      case 6: r = moveMochi(e); break;
      case 7: r = moveKoma(e); break;
      case 8: r = moveRoll(e); break;
      default: r = moveDawn(e); break;
    }
    if (r === null) return false;
    if (r === 0) continue;
    e.d.resumeAt = e.d.frame + Math.max(1, r);
    return true;
  }
}

// 1. 初夢「羊が一匹、羊が二匹」
function wall(e: DragonEnv, dir: number, fx: number, jump: number, v: number, blacks: number) {
  const ys: number[] = [];
  for (let y = 10; y < H + 8; y += 24) ys.push(y);
  const black: boolean[] = new Array<boolean>(ys.length * 2).fill(false);
  let n = 0;
  while (n < blacks) {
    const k = Math.trunc(e.rng() * (ys.length * 2));
    if (!black[k]) { black[k] = true; n += 1; }
  }
  let k = 0;
  const bs = e.bullets();
  for (let col = 0; col < 2; col++) {
    for (const y of ys) {
      if (bs.length < e.maxBullets) {
        const b = blank(dir > 0 ? -16 - col * 22 : W + 16 + col * 22, y + col * 12);
        b.vx = dir * v * 60; b.vy = 0;
        b.look = 16 + KIND.lamb * 2 + (e.d.lv > 0 ? 1 : 0);
        b.script = SHEEP_LAMB;
        b.radius = 8;
        b.u0 = fx; b.u1 = jump; b.u2 = black[k] ? 1 : 0;
        bs.push(b);
      }
      k += 1;
    }
  }
}

function moveCount(e: DragonEnv): number | null {
  const d = e.d, q = d.sheep, L = d.lv;
  const total = dv(L, 5, 6, 8, 9), v = dv(L, 2.5, 3.1, 3.7, 4.3), jump = dv(L, 44, 40, 38, 36);
  const blacks = dv(L, 0, 0, 4, 7), rest = dv(L, 96, 84, 74, 66);
  const pass = (x: number) => (x + 22 + jump) / v;
  switch (d.pc) {
    case 0:
      q.c0 = 0; q.c1 = e.rng() < 0.5 ? 1 : -1; d.pc = 1; return 0;
    case 1: {
      if (q.c0 >= total) { d.pc = 9; return 150; }
      q.c0 += 1; q.c1 = -q.c1;
      const side = q.c1;
      const sgn = e.rng() < 0.5 ? -1 : 1;
      const fx = clamp(e.px() + sgn * (50 + e.rng() * 90), 44, W - 44), d1 = side > 0 ? fx + 16 : W - fx + 16;
      const lead = Math.max(dv(L, 30, 24, 20, 16), Math.trunc(rnd(Math.abs(fx - e.px()) / 3.3 + dv(L, 34, 28, 24, 20) - (d1 - jump) / v)));
      q.d0 = fx; q.d1 = d1;
      d.pc = 2; return lead;
    }
    case 2: {
      const side = q.c1, fx = q.d0, d1 = q.d1;
      wall(e, side, fx, jump, v, blacks);
      if (L >= 1 && q.c0 % 3 === 0 && q.c0 < total) {
        q.c0 += 1;
        const fx2 = clamp(fx + (fx < W / 2 ? 1 : -1) * (90 + e.rng() * 60), 44, W - 44), d2 = side > 0 ? W - fx2 + 16 : fx2 + 16;
        const wait = Math.max(8, Math.trunc(rnd(pass(d1) + Math.abs(fx2 - fx) / 3.3 + dv(L, 0, 22, 18, 14) - (d2 - jump) / v)));
        q.d2 = fx2; q.d3 = d2;
        d.pc = 3; return wait;
      }
      d.pc = 1; return Math.max(rest, Math.trunc(rnd(pass(d1))) - dv(L, 0, 12, 24, 40));
    }
    case 3:
      wall(e, -q.c1, q.d2, jump, v, blacks);
      d.pc = 4; return Math.max(1, Math.trunc(rnd(pass(q.d3) * 0.5)));
    case 4:
      d.pc = 1; return rest;
    default:
      return null;
  }
}

// 2. 微睡「まどろみの刻」
function moveDoze(e: DragonEnv): number | null {
  const d = e.d, q = d.sheep, L = d.lv;
  const T = dv(L, 420, 450, 480, 500);
  switch (d.pc) {
    case 0: {
      q.dreaming = true; q.dreamBank = 0; q.dreamAcc = 0; q.dreamFrames = 0;
      q.d0 = 0; q.d1 = 0; q.c0 = 0;
      const o = mouth(e);
      for (let i = 0; i < dv(L, 1, 1, 2, 2); i++) {
        const off = (i === 1 ? 50 : -50) * dv(L, 0, 0, 1, 1);
        const b = fire(e, "nmare", o.x + off, o.y + 20, Math.PI / 2, dv(L, 1.0, 1.2, 1.3, 1.5), 6, T, SHEEP_CHASE);
        if (b) b.turn = 0.035 * 60;
      }
      d.pc = 1; return 0;
    }
    case 1: {
      if (q.c0 >= T) {
        if (L >= 2) {
          for (const b of e.bullets()) if (b.script === SHEEP_DREAM) { b.script = DRAGON_PLAIN; b.vx *= 1.25; b.vy *= 1.25; }
        } else {
          e.setBullets(e.bullets().filter((b) => b.script !== SHEEP_DREAM));
        }
        q.dreaming = false; q.dreamBank = 0; q.dreamStep = 0;
        d.pc = 2; return L >= 2 ? 150 : 60;
      }
      q.d0 += q.dreamFrames; q.d1 += q.dreamFrames;
      if (q.d0 >= dv(L, 30, 26, 22, 19)) {
        q.d0 = 0;
        const o = mouth(e), n = dv(L, 9, 11, 13, 15), a0 = e.rng() * TAU;
        for (let i = 0; i < n; i++) fire(e, "wool", o.x, o.y, a0 + i * TAU / n, dv(L, 1.7, 1.9, 2.1, 2.3), 6, 0, SHEEP_DREAM);
      }
      if (q.d1 >= dv(L, 10, 9, 8, 7)) {
        q.d1 = 0;
        const x = 10 + e.rng() * (W - 20), a = Math.PI / 2 + (e.rng() - 0.5) * 0.5;
        fire(e, "wool", x, -8, a, dv(L, 1.6, 1.8, 2.0, 2.2), 5, 0, SHEEP_DREAM);
      }
      q.c0 += 1;
      return 1;
    }
    default:
      return null;
  }
}

// 3. 夢現「正夢・逆夢」
function moveFlip(e: DragonEnv): number | null {
  const d = e.d, q = d.sheep, L = d.lv;
  const period = dv(L, 150, 132, 114, 98), T = period * dv(L, 4, 5, 6, 7), arms = dv(L, 4, 5, 6, 7);
  switch (d.pc) {
    case 0:
      q.phase = 0; q.c0 = 0; d.pc = 1; return 0;
    case 1: {
      const t = q.c0;
      if (t >= T) { q.flipIn = 0; d.pc = 2; return 90; }
      q.flipIn = period - (t % period);
      if (t > 0 && t % period === 0) q.phase ^= 1;
      if (t % dv(L, 9, 8, 6, 5) === 0) {
        for (let pol = 0; pol < 2; pol++) {
          const o = horn(e, pol === 1);
          const w = (pol === 1 ? -1 : 1) * t * dv(L, 0.021, 0.024, 0.027, 0.030) + pol * 0.7;
          for (let i = 0; i < arms; i++) {
            const b = fire(e, pol === 1 ? "night" : "day", o.x, o.y, w + i * TAU / arms, dv(L, 1.7, 1.9, 2.1, 2.3), 4, 0, SHEEP_POL);
            if (b) b.u0 = pol;
          }
        }
      }
      if (L >= 3 && q.flipIn === 50) {
        const o = chest(e), pol = q.phase ^ 1, a = aimFrom(e, o);
        for (let i = -2; i <= 2; i++) {
          const b = fire(e, pol === 1 ? "night" : "day", o.x, o.y, a + i * 0.22, 2.6, 4, 0, SHEEP_POL);
          if (b) b.u0 = pol;
        }
      }
      q.c0 = t + 1;
      return 1;
    }
    case 2:
      q.phase = 0; d.pc = 3; return 0;
    default:
      return null;
  }
}

// 4. 雲隠「もこもこ雲海」(雲は見た目だけ。乱数だけ、アプリと同じ数を引く)
function moveClouds(e: DragonEnv): number | null {
  const d = e.d, q = d.sheep, L = d.lv;
  const T = dv(L, 420, 450, 480, 510), n = dv(L, 4, 4, 5, 5);
  switch (d.pc) {
    case 0:
      for (let i = 0; i < n; i++) { e.rng(); e.rng(); e.rng(); }
      q.c0 = 0; d.pc = 1; return 0;
    case 1: {
      const t = q.c0;
      if (t >= T + 50) { d.pc = 2; return 30; }
      if (t > 50 && t < T) {
        if (t % dv(L, 44, 38, 32, 28) === 0) {
          for (let s = 0; s < 2; s++) {
            const o = horn(e, s === 1), a = aimFrom(e, o);
            const spread = L >= 2 ? [-0.36, -0.18, 0, 0.18, 0.36] : [-0.22, 0, 0.22];
            for (const x of spread) fire(e, "fluff", o.x, o.y, a + x, dv(L, 2.0, 2.2, 2.4, 2.6), 3);
          }
        }
        if (t % dv(L, 90, 80, 70, 60) === 45) {
          const o = chest(e), m = dv(L, 14, 16, 18, 20), a0 = e.rng() * TAU;
          for (let i = 0; i < m; i++) fire(e, "fluff", o.x, o.y, a0 + i * TAU / m, dv(L, 1.5, 1.6, 1.8, 1.9), 3);
        }
      }
      q.c0 = t + 1;
      return 1;
    }
    default:
      return null;
  }
}

// 5. 縁起「一富士二鷹三茄子」
function moveOmen(e: DragonEnv): number | null {
  const d = e.d, q = d.sheep, L = d.lv;
  switch (d.pc) {
    case 0:
      q.c0 = 0; d.pc = 1; return 0;
    case 1: {
      if (q.c0 >= dv(L, 1, 1, 2, 2)) { d.pc = 8; return 40; }
      const cx = clamp(e.px(), 116, W - 116), bw = dv(L, 200, 212, 224, 232), hh = dv(L, 230, 244, 256, 266);
      const warn = dv(L, 62, 56, 52, 48), dur = dv(L, 330, 345, 350, 350), steps = 8;
      for (let i = 0; i < steps; i++) {
        const w = bw * (i + 0.5) / steps;
        const z = zoneOf(Shape.Rect, { x: cx - w / 2, y: H - hh + i * hh / steps, w, h: hh / steps + 1, warn, dur });
        z.id = d.nextZoneID; d.nextZoneID += 1;
        d.zones.push(z);
      }
      q.d0 = cx; q.d1 = hh; q.d2 = bw; q.c1 = 0;
      d.pc = 2; return warn + 20;
    }
    case 2: {
      if (q.c1 >= dv(L, 3, 4, 5, 6)) { q.c1 = 0; d.pc = 4; return 0; }
      const sx = q.c1 % 2 === 1 ? W + 10 : -10, sy = 196 + e.rng() * 50;
      q.d3 = sx; q.d4 = sy; q.d5 = Math.atan2(e.py() - sy, e.px() - sx);
      d.pc = 3; return 26;
    }
    case 3: {
      const a = q.d5;
      for (let j = 0; j < dv(L, 1, 1, 2, 2); j++) {
        const b = fire(e, "taka", q.d3 - Math.cos(a) * j * 30, q.d4 - Math.sin(a) * j * 30, a, dv(L, 5.2, 5.8, 6.4, 7.0), 6);
        if (b) b.wc = true;
      }
      q.c1 += 1;
      d.pc = 2; return dv(L, 30, 24, 20, 16);
    }
    case 4: {
      if (q.c1 >= dv(L, 4, 6, 8, 10)) { q.c0 += 1; d.pc = 1; return 110; }
      const s = q.c1 % 2 === 1 ? 1 : -1, sl = Math.atan2(q.d1, q.d2 / 2);
      const bx = s * (1.4 + e.rng() * 1.2), by = -(3.6 + e.rng() * 1.8);
      const b = fire(e, "nasu", q.d0 + s * 8, H - q.d1 - 12, 0, 0, 7, 0, SHEEP_NASU);
      if (b) { b.u0 = s * Math.cos(sl); b.u1 = Math.sin(sl); b.maxSpeed = 0.6; b.u2 = bx; b.u3 = by; }
      q.c1 += 1;
      return dv(L, 30, 24, 20, 17);
    }
    default:
      return null;
  }
}

// 6. 運試し「おみくじ」(くじの位置は見た目だけ。列と中身だけ持つ)
function moveKuji(e: DragonEnv): number | null {
  const d = e.d, q = d.sheep, L = d.lv;
  const lw = W / 4;
  switch (d.pc) {
    case 0:
      q.c0 = 0; d.pc = 1; return 0;
    case 1: {
      if (q.c0 >= dv(L, 2, 2, 3, 3)) { d.pc = 20; return 40; }
      const f = [...dv(L, [0, 1, 2, 3], [0, 1, 2, 3], [0, 2, 2, 3], [0, 2, 3, 3])];
      for (let i = 3; i > 0; i--) { const j = Math.trunc(e.rng() * (i + 1)); const t = f[i]!; f[i] = f[j]!; f[j] = t; }
      q.slips = f.map((x, i) => ({ f: x, lane: i }));
      d.pc = 2; return dv(L, 54, 46, 40, 34);
    }
    case 2:
      q.c1 = 0;
      d.pc = 3; return 14;
    case 3: {
      if (q.c1 >= dv(L, 2, 3, 4, 6)) { q.c2 = 0; d.pc = 5; return 0; }
      const a = Math.trunc(e.rng() * 4);
      let b = Math.trunc(e.rng() * 3);
      if (b >= a) b += 1;
      q.c2 = a; q.c3 = b; q.d0 = 0;
      d.pc = 4; return 0;
    }
    case 4: {
      if (!q.slips) return null;
      const ia = q.slips.findIndex((x) => x.lane === q.c2), ib = q.slips.findIndex((x) => x.lane === q.c3);
      if (ia < 0 || ib < 0) return null;
      q.d0 += 1;
      const n = dv(L, 26, 22, 18, 14);
      if (q.d0 >= n) {
        q.slips[ia]!.lane = q.c3; q.slips[ib]!.lane = q.c2;
        q.c1 += 1; d.pc = 3; return 5;
      }
      return 1;
    }
    case 5: {
      const wait = dv(L, 64, 54, 48, 42);
      if (q.c2 >= wait) {
        if (!q.slips) return null;
        const lane = Math.min(3, Math.max(0, Math.trunc(e.px() / lw)));
        const g = Math.max(0, q.slips.findIndex((x) => x.lane === lane));
        q.c3 = q.slips[g]!.f;
        d.pc = 6; return 24;
      }
      q.c2 += 1;
      return 1;
    }
    case 6:
      q.c2 = 0;
      switch (q.c3) {
        case 0: d.pc = 7; return 0;
        case 1: d.pc = 9; return 0;
        case 2:
          q.rainLeft = dv(L, 30, 38, 46, 54); q.rainGap = dv(L, 4, 3, 3, 2); q.rainWait = 0;
          d.pc = 15; return 150;
        default:
          q.rainLeft = dv(L, 44, 54, 64, 74); q.rainGap = dv(L, 3, 3, 2, 2); q.rainWait = 0;
          d.pc = 11; return 0;
      }
    case 7: {
      if (q.c2 >= 2) { d.pc = 15; return 30; }
      const p = fruit(e), a0 = e.rng() * TAU;
      for (let i = 0; i < 6; i++) fire(e, "koban", p.x, p.y, a0 + i * TAU / 6, 1.0, 4);
      q.c2 += 1;
      return 50;
    }
    case 9: {
      if (q.c2 >= 3) { d.pc = 15; return 40; }
      const p = fruit(e), a = aimFrom(e, p);
      for (const x of [-0.2, 0, 0.2]) fire(e, "kuji", p.x, p.y, a + x, dv(L, 2.4, 2.6, 2.8, 3.0), 3);
      q.c2 += 1;
      return 34;
    }
    case 11: {
      const p = fruit(e);
      if (q.c2 >= 4) {
        const a0 = e.rng() * TAU;
        for (let i = 0; i < 16; i++) fire(e, "koban", p.x, p.y, a0 + i * TAU / 16, 1.8, 4);
        d.pc = 15; return 40;
      }
      const a = aimFrom(e, p);
      for (let i = -2; i <= 2; i++) fire(e, "kuji", p.x, p.y, a + i * 0.2, dv(L, 2.8, 3.0, 3.2, 3.4), 3);
      q.c2 += 1;
      return 36;
    }
    case 15:
      q.slips = null;
      q.c0 += 1;
      d.pc = 1; return 40;
    default:
      return null;
  }
}

// 7. 餅つき「のびる餅」
const newPair = (id: number, up: boolean): SheepPair => ({
  id, up, stage: -1, i: 0, hlx: 0, hly: 0, hrx: 0, hry: 0, d: 0, tx: 0, ty: 0, tilt: 0, sink: 0, sp: 0, lmax: 0, fly: 0,
  ax: 0, ay: 0, bx: 0, by: 0, avx: 0, avy: 0, bvx: 0, bvy: 0, a: 0, len: 0,
});
function moveMochi(e: DragonEnv): number | null {
  const d = e.d, q = d.sheep, L = d.lv;
  switch (d.pc) {
    case 0:
      q.c0 = 0; d.pc = 1; return 0;
    case 1:
      if (q.c0 >= dv(L, 3, 4, 5, 6)) { d.pc = 9; return 190; }
      d.pc = 2; return 12;
    case 2: {
      const s = q.c0;
      q.pairs.push(newPair(q.nextPairID, false)); q.nextPairID += 1;
      if (L >= 2 && s % 2 === 1) { q.pairs.push(newPair(q.nextPairID, true)); q.nextPairID += 1; }
      for (let k = 0; k < dv(L, 0, 3, 4, 6); k++) {
        const h = hoof(e, k % 2 === 1);
        const a = -Math.PI / 2 + (e.rng() - 0.5) * 2.2, sp = 2.2 + e.rng() * 1.8;
        fire(e, "mochi", h.x, h.y, a, sp, 4, 0, DRAGON_PLAIN, 0.06);
      }
      const wait = 44 + dv(L, 40, 26, 16, 6);
      q.c0 = s + 1;
      d.pc = 1; return wait + ((L < 3 && s % 2 === 1) ? 56 - wait % 56 : 0);
    }
    default:
      return null;
  }
}

// 8. 独楽「喧嘩独楽」(はね返りは + − × ÷ と平方根だけ)
function moveKoma(e: DragonEnv): number | null {
  const d = e.d, q = d.sheep, L = d.lv;
  const n = dv(L, 3, 4, 5, 6), T = dv(L, 400, 440, 480, 520), m = dv(L, 8, 10, 12, 14);
  const x0 = 4, x1 = W - 4, y0 = 4, y1 = H - 4, cap = dv(L, 3.2, 3.6, 4.0, 4.4);
  switch (d.pc) {
    case 0:
      q.tops = []; q.c0 = 0; d.pc = 1; return 0;
    case 1: {
      if (q.c0 >= n) { q.c1 = 0; d.pc = 3; return 0; }
      const fi = q.c0;
      q.d0 = Math.PI / 2 + (fi - (n - 1) / 2) * (2.0 / n) + (e.rng() - 0.5) * 0.24;
      d.pc = 2; return 12;
    }
    case 2: {
      const o = chest(e), sp = dv(L, 2.0, 2.3, 2.6, 2.9), a = q.d0;
      const top = { x: round6(o.x), y: round6(o.y + 30), vx: round6(Math.cos(a) * sp), vy: round6(Math.sin(a) * sp), r: 13, life: -1, dead: false };
      const b = fire(e, "koma", top.x, top.y, 0, 0, 13, 0, SHEEP_TOP);
      if (b) b.u0 = q.tops.length;
      q.tops.push(top);
      q.c0 += 1;
      d.pc = 1; return 0;
    }
    case 3: {
      if (q.c1 >= T) {
        for (const t of q.tops) t.life = 46;
        d.pc = 4; return 90;
      }
      for (const b of q.tops) {
        let hitW = false;
        if ((b.x < x0 + b.r && b.vx < 0) || (b.x > x1 - b.r && b.vx > 0)) { b.vx = -b.vx; hitW = true; }
        if ((b.y < y0 + b.r && b.vy < 0) || (b.y > y1 - b.r && b.vy > 0)) { b.vy = -b.vy; hitW = true; }
        if (hitW) {
          const a = Math.atan2(b.vy, b.vx);
          for (const x of [-0.6, 0, 0.6]) fire(e, "kospark", b.x, b.y, a + x, 2.4, 2.5, 120);
        }
        const s = Math.sqrt(b.vx * b.vx + b.vy * b.vy);
        if (s < 1.3) {
          if (s > 0.05) { b.vx = b.vx / s * 1.3; b.vy = b.vy / s * 1.3; }
          else { const a = e.rng() * TAU; b.vx = round6(Math.cos(a) * 1.3); b.vy = round6(Math.sin(a) * 1.3); }
        }
      }
      const cnt = q.tops.length;
      for (let i = 0; i < cnt; i++) {
        for (let j = i + 1; j < cnt; j++) {
          const a = q.tops[i]!, b = q.tops[j]!;
          const dx = b.x - a.x, dy = b.y - a.y, dd = Math.sqrt(dx * dx + dy * dy);
          if (dd >= a.r + b.r || dd < 0.01) continue;
          const nx = dx / dd, ny = dy / dd, rv = (b.vx - a.vx) * nx + (b.vy - a.vy) * ny;
          if (rv >= 0) continue;
          a.vx += rv * nx; a.vy += rv * ny; b.vx -= rv * nx; b.vy -= rv * ny;
          let s = Math.sqrt(a.vx * a.vx + a.vy * a.vy), k = Math.min(cap, s * 1.06) / (s === 0 ? 1 : s);
          a.vx *= k; a.vy *= k;
          s = Math.sqrt(b.vx * b.vx + b.vy * b.vy); k = Math.min(cap, s * 1.06) / (s === 0 ? 1 : s);
          b.vx *= k; b.vy *= k;
          const mx = (a.x + b.x) / 2, my = (a.y + b.y) / 2, a0 = e.rng() * TAU;
          for (let u = 0; u < m; u++) fire(e, "kospark", mx, my, a0 + u * TAU / m, 2.2, 2.5, 150);
        }
      }
      q.c1 += 1;
      return 1;
    }
    default:
      return null;
  }
}

// 9. 毛玉「金羊毛の大玉」
function moveRoll(e: DragonEnv): number | null {
  const d = e.d, q = d.sheep, L = d.lv;
  const bounces = dv(L, 5, 6, 7, 8), x0 = 0, x1 = W, y0 = 0, y1 = H;
  const lead = dv(L, 26, 22, 18, 15);
  switch (d.pc) {
    case 0: {
      const bs = e.bullets();
      if (bs.length < e.maxBullets) {
        const c = ball(e);
        const b = blank(c.x, c.y);
        b.script = DRAGON_BODY; b.radius = ballR(e); b.fuse = 9999;
        bs.push(b);
      }
      q.c0 = 0; d.pc = 1; return 0;
    }
    case 1: {
      q.c0 += 1;
      const u = q.c0 / 14;
      q.bscale = 1 - 0.5 * u * u;
      if (q.c0 >= 14) {
        q.d0 = aimFrom(e, ball(e)); q.d1 = dv(L, 5.0, 5.8, 6.6, 7.4); q.c1 = 0;
        d.pc = 2;
      }
      return 1;
    }
    case 2: {
      const c = ball(e), r = ballR(e), ux = Math.cos(q.d0), uy = Math.sin(q.d0), sp = q.d1;
      const tx = ux > 0 ? (x1 - r - c.x) / ux : ux < 0 ? (x0 + r - c.x) / ux : 1e9;
      const ty = uy > 0 ? (y1 - r - c.y) / uy : uy < 0 ? (y0 + r - c.y) / uy : 1e9;
      const dist = Math.max(0, Math.min(tx, ty)), n = Math.max(1, Math.ceil(dist / sp));
      q.c2 = n; q.c3 = tx < ty ? 1 : 0; q.d2 = ux * dist; q.d3 = uy * dist;
      q.d5 = d.boffX; q.d6 = d.boffY; q.c0 = 0;
      d.pc = 3; return lead;
    }
    case 3: {
      q.c0 += 1;
      const u = q.c0 / q.c2;
      d.boffX = q.d5 + q.d2 * u; d.boffY = q.d6 + q.d3 * u;
      if (q.c0 >= q.c2) d.pc = 4;
      return 1;
    }
    case 4: {
      if (q.c1 >= bounces) { d.pc = 5; return 0; }
      const c = ball(e), r = ballR(e), ux = Math.cos(q.d0), uy = Math.sin(q.d0), side = q.c3 === 1;
      const nx = side ? (ux > 0 ? -1 : ux < 0 ? 1 : 0) : 0, ny = side ? 0 : (uy > 0 ? -1 : uy < 0 ? 1 : 0);
      const na = Math.atan2(ny, nx), m = dv(L, 7, 9, 11, 13);
      for (let k = 0; k < m; k++) {
        fire(e, "fleece", c.x + ux * r * 0.8, c.y + uy * r * 0.8, na + (k / (m - 1) - 0.5) * 2.7, 1.0 + e.rng() * 0.7, 4, dv(L, 200, 230, 260, 290));
      }
      let a = side ? Math.PI - q.d0 : -q.d0;
      let dd = aimFrom(e, ball(e)) - a;
      while (dd > Math.PI) dd -= TAU;
      while (dd < -Math.PI) dd += TAU;
      const bend = dv(L, 0.25, 0.35, 0.45, 0.55);
      a += clamp(dd, -bend, bend);
      q.d0 = a;
      q.bscale = Math.min(1, q.bscale + dv(L, 0.10, 0.10, 0.09, 0.08));
      q.d1 += dv(L, 0.3, 0.35, 0.4, 0.45);
      const c2 = ball(e), r2 = ballR(e);
      d.boffX += clamp(c2.x, x0 + r2, x1 - r2) - c2.x;
      d.boffY += clamp(c2.y, y0 + r2, y1 - r2) - c2.y;
      q.c1 += 1;
      d.pc = 2; return 4;
    }
    case 5:
      e.setBullets(e.bullets().filter((b) => b.script !== DRAGON_BODY));
      q.d2 = q.bscale; q.d5 = d.boffX; q.d6 = d.boffY; q.c0 = 0;
      d.pc = 6; return 0;
    case 6: {
      q.c0 += 1;
      const u = q.c0 / 34, k = u * u * (3 - 2 * u);
      d.boffX = q.d5 * (1 - k); d.boffY = q.d6 * (1 - k);
      q.bscale = q.d2 + (1 - q.d2) * k;
      if (q.c0 >= 34) {
        q.bscale = 1; d.boffX = 0; d.boffY = 0;
        d.pc = 7; return 30;
      }
      return 1;
    }
    default:
      return null;
  }
}

// 10. 元旦「初日の出」
function shadow(th: number, al: number, pivX: number, pivY: number): Safe[] {
  const sa = Math.sin(al), g = 1 + 1.15 * sa, st = Math.sin(th), ct = Math.cos(th);
  const out: Safe[] = [];
  let l = 84;
  for (let i = 0; i < 9; i++) {
    out.push({ x: pivX + st * l, y: pivY + ct * l, r: l * sa, vx: 0 });
    l *= g;
  }
  return out;
}
function moveDawn(e: DragonEnv): number | null {
  const d = e.d, q = d.sheep, L = d.lv;
  const warn = dv(L, 84, 72, 62, 54), D = dv(L, 380, 400, 420, 440), Tp = dv(L, 680, 620, 570, 530), A = 0.85;
  switch (d.pc) {
    case 0: {
      const b = bossPos(e), pivX = b.x, pivY = b.y + 8 * e.scale;
      const pa = clamp(Math.atan2(e.px() - pivX, e.py() - pivY), -A * 0.9, A * 0.9);
      q.dawn = { th: pa, al: dv(L, 0.36, 0.32, 0.28, 0.25), pivX, pivY, ph0: Math.asin(pa / A) };
      const z = zoneOf(Shape.Safe, { safe: shadow(pa, q.dawn.al, pivX, pivY), warn, dur: D });
      z.id = d.nextZoneID; d.nextZoneID += 1;
      d.zones.push(z);
      q.c1 = z.id;
      q.c0 = 0; d.pc = 1; return 0;
    }
    case 1: {
      const t = q.c0, w = q.dawn;
      if (!w || !(t < warn + D)) { q.dawn = null; d.pc = 2; return 60; }
      w.th = A * Math.sin(w.ph0 + Math.max(0, t - warn * 0.6) * TAU / Tp);
      const z = d.zones.find((x) => x.id === q.c1);
      if (z) z.safe = shadow(w.th, w.al, w.pivX, w.pivY);
      if (t > warn && (t - warn) % dv(L, 54, 46, 40, 34) === 0) {
        const o = halo(e), n = dv(L, 10, 12, 14, 16), a0 = e.rng() * TAU;
        for (let i = 0; i < n; i++) fire(e, "day", o.x, o.y, a0 + i * TAU / n, dv(L, 1.5, 1.7, 1.9, 2.1), 4);
      }
      q.c0 = t + 1;
      return 1;
    }
    default:
      return null;
  }
}
