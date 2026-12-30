import { inflateRawSync } from "node:zlib";
import { BEAM_SCRIPT, BLAST_SCRIPT, BOOMERANG_SCRIPT, GIANT_SCRIPT, MINE_SCRIPT, RECIPES, WEAVE_SCRIPT, ZIGZAG_SCRIPT, emitRecipe } from "./adpatterns.js";
import { PATH_STEP, pathPosition } from "./custompath.js";
import { FEATHER_DECAY, FEATHER_DECEL_SECONDS, FEATHER_SCRIPT, RING_SCRIPT, RING_START_RADIUS, SHARD_SCRIPT, emitFallenAngel, isFallenAngelPattern } from "./fallenangel.js";
import { CHARACTER_MOVE_Y_OFFSET, CURVE_SCRIPT, HOLD_SCRIPT, HOOK_SCRIPT, KAIYU_SCRIPT, characterScaleOf, setAnchorScale, LATERAL_SCRIPT, ORBIT_SCRIPT, WIND_SCRIPT, WOBBLE_SCRIPT, branchChildren, isDormant, lockBeam, stepBossScript } from "./bossscripts.js";
import { WARP_SCRIPT, emitPuni, isPuniPattern } from "./puni.js";
import { emitHire, isHirePattern } from "./hire.js";
import { emitSanta, isSantaPattern } from "./santa.js";
import { SHEEP_LOOK, SHEEP_POL, SHEEP_RADIUS, isSheepPersistent, lambInAir, sheepMoveIndex, sheepStart, sheepStep, stepSheepBullet, strandHits } from "./sheep.js";
import { emitDragonFree, isDragonFreePattern, setDragonLv } from "./dragonfree.js";
import { emitMech, isMechPattern } from "./mech.js";
import { emitWitch, isWitchPattern } from "./witch.js";
import { emitReaper, isReaperPattern } from "./reaper.js";
import { emitIceQueen, isIceQueenPattern } from "./icequeen.js";
import { FOLD_SCRIPT, SWAY_SCRIPT, emitKitsune, isKitsunePattern } from "./kitsune.js";
import { DRAGON_BODY, DRAGON_CURVE, DRAGON_INV, DRAGON_WAIT, DRAGON_LOOK, DRAGON_RADIUS, DRAGON_TORNADO, Stage as DStage, abortDragon, cloneDragon, dragonAbsorb, dragonFrame, dragonMoveIndex, dragonPushPlayer, dragonStart, isDragonPersistent, newDragon, stepDragonBullet, zoneHits, type DragonEnv } from "./dragon.js";
import { IMPLODE_RADIUS, IMPLODE_SCRIPT, WHIRL_SCRIPT, emitPack3, isPack3Pattern, stepPack3 } from "./pack3.js";
import { PENDULUM_SCRIPT, PROXIMITY_SCRIPT, emitPack4, isPack4Pattern, proximityChildren, stepPack4 } from "./pack4.js";
import { emitPack5, isPack5Pattern } from "./pack5.js";
import { BOSS_MOVE_COUNT, MOVE_PERIOD_DEFAULT, MOVE_WIDTH_DEFAULT, PATTERNS, firesInPhase, timeLimitSec, type Emitter, type LifeMode, type Mode, type Wave } from "./validate.js";

/**
 * ゲーム計算の完全版(アプリの DanmakuCore.Simulation の移植)。ランキングの記録を、
 * アプリから届いた操作記録(リプレイ)を再生して確かめるために使う。
 * アプリ側と同じ結果になることは、test/fullsim.test.ts が Swift 版の正解データで確かめている。
 */
const W = 360, H = 540;
const STEP = 1 / 120;
const READY = 1.2;
const MAX_BULLETS = 1600;
const HIT_R2 = 30.25;
const MOVE_UNIT = 0.25;
const LIFE_SHIELD_SECONDS = 2.0;
const HOMING_SECONDS = 2.5;
const STOPGO_MOVE = 0.55, STOPGO_HOLD = 0.6, STOPGO_BOOST = 1.3;
const SPLIT_AFTER = 0.7, SPLIT_COUNT = 6, SPLIT_SPEED = 0.7;
const TIMED_HOLD = 1.1;
/** チャージビーム: ためる時間・撃つ時間(秒)と、当たる太さ(中心からの距離の2乗)。アプリの DanmakuConfig と同じ */
const BEAM_CHARGE = 1.0, BEAM_FIRE = 0.5, BEAM_HIT_R2 = 81;
/** 巨大弾の当たる範囲(中心からの距離の2乗)。アプリの DanmakuConfig.giantHitRadiusSquared と同じ */
const GIANT_HIT_R2 = 400;
/** ふつうの弾の当たる半径、爆風の当たる時間、地雷の爆風の半径と散る弾の数。アプリの DanmakuConfig と同じ */
/** ボス専用の弾の、弾そのものの半径(種類の順はアプリの BulletLook.Kind と同じ)と、自機の半径、専用の弾の最初の look */
/** ボス専用の弾の、種類ごとの体の半径(番号 = (look - 16) / 2)。アプリの SpecialBulletLook と同じ */
export const BULLET_BODY_R = [3, 3, 2.5, 4, 6, 3, 3, 2, 3, 3, 2.5, 3, 3, 2.5, 3.5, 4, 2.5, 2.5, 3, 4, 2.5, 2.5,
  3, 4, 4, 5, 4, 2.5, 5, 2, 2, 2.5,
  4, 2.5, 3, 2.5,
  8, 6, 6, 4, 4, 3, 6, 7, 3, 4, 9, 13, 2.5, 4];
/** 画面の外に出た弾を消す距離。竜王の自由な技の弾は、画面の外(翼の先・飛び去った本体・自機から離れた爪あと)から入ってくるので広く取る(アプリの Bullet.offscreenMargin と同じ) */
export function offscreenMargin(b: { script: number; wc?: boolean }): number {
  const m = baseOffscreenMargin(b);
  return b.wc === true ? Math.max(m, WIDE_MARGIN) : m;
}
/** 画面の外でも消さない弾(発射台の om。1.5.1)が、画面の端からどこまで離れたら消えるか。アプリの Emitter.wideMargin と同じ */
export const WIDE_MARGIN = 200;
function baseOffscreenMargin(b: { script: number }): number {
  if (b.script === DRAGON_CURVE || b.script === DRAGON_WAIT) return 400;
  // 吸い込み弾は、画面の外の大きな輪から入ってくる(アプリと同じ)
  if (b.script === IMPLODE_SCRIPT) return IMPLODE_RADIUS + 0.5;   // 境目に弾がぴったり乗らないよう半端な値に(アプリと同じ)
  return 20;
}
const PLAYER_R = 2.5, FIRST_SPECIAL_LOOK = 16;
export function lookHitDistance(look: number | undefined): number | undefined {
  if (look === undefined || look < FIRST_SPECIAL_LOOK) return undefined;
  const r = BULLET_BODY_R[Math.floor((look - FIRST_SPECIAL_LOOK) / 2)];
  return r === undefined ? undefined : r + PLAYER_R;
}
const HIT_R = 5.5, BLAST_ACTIVE = 0.35, MINE_BLAST_RADIUS = 30, MINE_RING = 8;

/** 爆風(隕石・地雷の爆発)が (px, py) に当たるか。予告(fuse 秒)のあと、1つで1回だけ */
export function blastHits(b: { x: number; y: number; age: number; bounces: number; radius?: number; fuse?: number }, px: number, py: number): boolean {
  if (b.age < (b.fuse ?? 0) || b.bounces <= 0) return false;
  const dx = px - b.x, dy = py - b.y;
  const r = (b.radius ?? 0) + HIT_R;
  return dx * dx + dy * dy < r * r;
}

/** 自機に当たる距離の2乗(弾の種類と広さで変わる)。アプリの Bullet.hitDistanceSquared と同じ */
export function hitDistanceSquared(b: Bullet, legacyHit = false): number {
  const base = baseHitDistanceSquared(b);
  const sc = b.sc ?? 1;
  if (sc === 1) return base;
  // 1.6.1 までの計算: 自機の半径にまで倍率を掛けていた。古いアプリから届いた操作記録を確かめるときだけ使う
  if (legacyHit) return base * (sc * sc);
  // 1.6.2 から: 倍率を掛けるのは弾の半径だけ(アプリと同じ順で計算する)
  const r = (Math.sqrt(base) - PLAYER_R) * sc + PLAYER_R;
  return r * r;
}
function baseHitDistanceSquared(b: Bullet): number {
  if (b.script === GIANT_SCRIPT) return GIANT_HIT_R2;
  const radius = b.radius ?? 0;
  if (radius > 0) { const r = radius + HIT_R; return r * r; }
  const lr = lookHitDistance(b.look);
  if (lr !== undefined) return lr * lr;
  return HIT_R2;
}

/** チャージビームが (px, py) に当たるか。撃っている間だけ、出る場所から向きのほうへ伸びる光線に触れると当たる(1本で1回だけ) */
export function beamHits(b: { x: number; y: number; vx: number; vy: number; age: number; bounces: number; maxSpeed?: number; bc?: number }, px: number, py: number): boolean {
  if (b.age < (b.bc ?? BEAM_CHARGE) || b.bounces <= 0) return false;
  const rx = px - b.x, ry = py - b.y;
  const along = rx * b.vx + ry * b.vy;
  const len = b.maxSpeed ?? 0;
  let d2: number;
  if (along < 0) d2 = rx * rx + ry * ry;
  else if (len > 0 && along > len) {
    // 長さのある光線は、先の端より向こうには届かない
    const ex = px - (b.x + b.vx * len), ey = py - (b.y + b.vy * len);
    d2 = ex * ex + ey * ey;
  } else d2 = rx * rx + ry * ry - along * along;
  const rad = (b as { radius?: number }).radius ?? 0;
  const base = rad > 0 ? rad * rad : BEAM_HIT_R2;
  const sc = (b as { sc?: number }).sc ?? 1;
  return d2 < (sc === 1 ? base : base * (sc * sc));   // 弾の大きさで、光線の太さも変わる(アプリと同じ)
}
/** ボスの大きさ(小・中・大)ごとの、弾が当たる半径。アプリの DanmakuConfig.bossRadii と同じ */
const BOSS_RADII = [17, 24, 34] as const;
/** ボスの大きさの指定から、当たる半径を出す。10〜44 は半径そのもの(px)。範囲外は中。アプリの DanmakuConfig.bossRadius(size:) と同じ */
const bossRadiusOf = (size: number): number => (size >= 10 && size <= 44 ? size : BOSS_RADII[Math.min(Math.max(size, 0), 2)]!);
/** 専用の絵を持つボス(堕天使)。bossLook がこの番号のとき、位置と当たり半径が図形のボスと違う。アプリの BossCharacter と同じ */
/** 専用の絵を持つボス(堕天使 5・九尾 6)。位置と当たり判定はアプリの BossCharacter と同じ */
const FALLEN_ANGEL_LOOK = 5, KITSUNE_LOOK = 6, ICE_QUEEN_LOOK = 7, REAPER_LOOK = 8, WITCH_LOOK = 9, MECH_LOOK = 10, PUNI_LOOK = 11, HIRE_LOOK = 12, SANTA_LOOK = 14;
const FALLEN_ANGEL_RADIUS = 40;
/** 発射台の位置を使わないパターン(アプリの Emitter.positionless と同じ) */
const POSITIONLESS: readonly string[] = ["rain", "sideL", "sideR", "corner", "lightning", "pincer", "zoneRain", "encircle", "slideLaser", "uprising", "constellation", "needleRain"];
/** 撃つたびの発射位置のずれ(-radius〜radius の四角の中)。アプリの Emitter.jitterOffset と同じ */
export function jitterOffset(m: Emitter, shot: number, radius: number): { dx: number; dy: number } {
  let seed = Math.imul(shot >>> 0, 0x9e3779b1) >>> 0;
  seed = (seed + Math.imul((PATTERNS as readonly string[]).indexOf(m.t) >>> 0, 0x85ebca77)) >>> 0;
  seed = (seed + Math.imul(Math.round(m.x * 100) >>> 0, 0xc2b2ae3d)) >>> 0;
  seed = (seed + Math.imul(Math.round(m.y * 100) >>> 0, 0x27d4eb2f)) >>> 0;
  const r = mulberry(seed);
  const u = r(), v = r();
  return { dx: (u * 2 - 1) * radius, dy: (v * 2 - 1) * radius };
}
/** 専用の絵を持つボス(キャラクター)の見た目の番号か */
const isCharacterLook = (look: number): boolean => look === FALLEN_ANGEL_LOOK || look === KITSUNE_LOOK || look === ICE_QUEEN_LOOK || look === REAPER_LOOK || look === WITCH_LOOK || look === MECH_LOOK || look === PUNI_LOOK || look === HIRE_LOOK || look === DRAGON_LOOK || look === SANTA_LOOK || look === SHEEP_LOOK;
/** 竜王と同じ作りの、大きなボスか(技は 1 つずつ・本体が動く・段階ごとに姿を選ぶ。アプリの BossCharacter.isGiant) */
const isGiantLook = (look: number): boolean => look === DRAGON_LOOK || look === SHEEP_LOOK;
const BOSS_MOVES = [{ a: 0, w: 0 }, { a: 0.25, w: 0.6 }, { a: 0.32, w: 1.3 }] as const;
/** ボスの動き(Swift の Simulation.bossPoint と同じ式) */
const WARP_POINTS = [[0.5, 0.18], [0.22, 0.26], [0.78, 0.16], [0.35, 0.12], [0.68, 0.30], [0.5, 0.22]] as const;
const WARP_PERIOD = 4, WARP_HOLD = 3.4;
/** 発射台の動きのずれ(px。1.5.4。自機を追う以外)。アプリの Emitter.moveOffset と同じ式 */
export function moveOffset(m: Emitter, rawT: number): { dx: number; dy: number } {
  const mv = m.mv ?? 0;
  if (mv === 0 || mv === 6) return { dx: 0, dy: 0 };
  const t = Math.max(0, rawT), w = m.mw ?? MOVE_WIDTH_DEFAULT, T = m.mt ?? MOVE_PERIOD_DEFAULT;
  // 1.6.3: 向きを反対に・動き始めの位置(アプリと同じ式。どちらも無ければ、これまでと同じ値)
  const dir = m.mr === 1 ? -1 : 1;
  const a0 = m.ma ?? 0;
  const ph = m.ma === undefined ? 2 * Math.PI * t / T : 2 * Math.PI * t / T + a0 * Math.PI / 180;
  switch (mv) {
    case 1: return { dx: dir * w * Math.sin(ph), dy: 0 };
    case 2: return { dx: 0, dy: dir * w * Math.sin(ph) };
    case 3: return { dx: dir * w * Math.sin(ph), dy: w * (1 - Math.cos(ph)) };
    case 4: return { dx: dir * w * Math.sin(ph), dy: w * 0.5 * Math.sin(2 * ph) };
    case 7: {
      // 螺旋(1.6.3): まわりながら、4周かけて幅まで広がって、また中心へ戻る
      const rad = w * (0.5 - 0.5 * Math.cos(Math.PI * t / (2 * T)));
      return { dx: dir * rad * Math.sin(ph), dy: -rad * Math.cos(ph) };
    }
    default: {
      const tri = (u: number) => { const f = u + 0.25 - Math.floor(u + 0.25); return 1 - 4 * Math.abs(f - 0.5); };
      const u = m.ma === undefined ? t / T : t / T + a0 / 360;
      return { dx: dir * w * tri(u), dy: w * 0.25 * tri(4 * u) };
    }
  }
}

/** 発射台の、決めた場所に動きのずれを足した位置(画面の中に収める)。アプリの Emitter.movedPoint と同じ */
export function movedPoint(m: Emitter, t: number, chaseDX: number): { x: number; y: number } {
  const o = (m.mv ?? 0) === 6 ? { dx: chaseDX, dy: 0 } : moveOffset(m, t);
  return { x: Math.min(W, Math.max(0, m.x * W + o.dx)), y: Math.min(H, Math.max(0, m.y * H + o.dy)) };
}

/** 逆再生できる弾の印(アプリの Bullet.reversibleScripts と同じ) */
const REVERSIBLE = new Set([0, 1, 2, 3, 5, 6, 9, 10]);

/** 逆再生にする(撃った直後に1回だけ。アプリの Bullet.reverseFlight と同じ計算) */
function reverseFlight(b: Bullet, rev: (pts: readonly number[]) => readonly number[]) {
  if (b.follow) {
    const f = b.follow;
    const n = f.pts.length / 2;
    if (n < 2 || !(f.scale > 0)) return;
    const pts = rev(f.pts);
    b.follow = { pts, ox: f.ox, oy: f.oy, cs: f.cs, sn: f.sn, scale: f.scale };
    b.rl = (n - 1) * PATH_STEP / f.scale;
    b.age = 0;
    const p = pathPosition(pts, 0);
    b.x = f.ox + f.cs * p.x - f.sn * p.y;
    b.y = f.oy + f.sn * p.x + f.cs * p.y;
    return;
  }
  if (!REVERSIBLE.has(b.script)) return;
  const sp = Math.sqrt(b.vx * b.vx + b.vy * b.vy);
  if (!(sp >= 1)) return;
  const ux = b.vx / sp, uy = b.vy / sp;
  let d = Infinity;
  if (ux > 0) d = Math.min(d, (W - b.x) / ux); else if (ux < 0) d = Math.min(d, -b.x / ux);
  if (uy > 0) d = Math.min(d, (H - b.y) / uy); else if (uy < 0) d = Math.min(d, -b.y / uy);
  if (!Number.isFinite(d) || !(d > 0)) return;
  b.x += ux * d; b.y += uy * d;
  b.vx = -b.vx; b.vy = -b.vy;
  b.rl = d / sp;
}

/** 点の並びを逆にする(アプリの PathData.reversed と同じ) */
function reversedPath(p: readonly number[]): number[] {
  const out: number[] = [];
  for (let i = p.length / 2 - 1; i >= 0; i--) out.push(p[2 * i]!, p[2 * i + 1]!);
  return out;
}

export function bossPoint(move: number, rawT: number): { x: number; y: number } {
  const t = Math.max(0, rawT);
  switch (Math.min(Math.max(move, 0), BOSS_MOVE_COUNT - 1)) {
    case 3: return { x: W * 0.5, y: H * (0.2 + 0.09 * Math.sin(t * 0.9)) };
    case 4: return { x: W * 0.5 + 85 * Math.cos(t * 0.7), y: H * 0.2 + 45 * Math.sin(t * 0.7) };
    case 5: return { x: W * 0.5 + 115 * Math.sin(t * 0.6), y: H * 0.2 + 40 * Math.sin(t * 1.2) };
    case 6: {
      const k = Math.floor(t / WARP_PERIOD);
      const idx = k % WARP_POINTS.length;
      const f = t - k * WARP_PERIOD;
      const a = WARP_POINTS[idx]!, b = WARP_POINTS[(idx + 1) % WARP_POINTS.length]!;
      if (f <= WARP_HOLD) return { x: W * a[0], y: H * a[1] };
      const u = (f - WARP_HOLD) / (WARP_PERIOD - WARP_HOLD);
      const s = u * u * (3 - 2 * u);
      return { x: W * (a[0] + (b[0] - a[0]) * s), y: H * (a[1] + (b[1] - a[1]) * s) };
    }
    case 7: return { x: W * 0.5 + 85 * Math.cos(t * 0.7), y: H * 0.2 - 45 * Math.sin(t * 0.7) };
    case 8: return { x: W * 0.5 - 115 * Math.sin(t * 0.6), y: H * 0.2 + 40 * Math.sin(t * 1.2) };
    // 動かない(1.5.6〜): 0 と同じ場所で止まる(キャラクターのボスでも、ゆれない)
    case 11: return { x: W * 0.5, y: H * 0.18 };
    // 自機を追う(1.6.0〜): 中心の位置。横のずれは計算が持つ(posFor の chaseDX)
    case 12: return { x: W * 0.5, y: H * 0.18 };
    case 9: case 10: {
      const bm = BOSS_MOVES[Math.min(Math.max(move, 0), 10) - 8]!;
      return { x: W * (0.5 - bm.a * Math.sin(t * bm.w)), y: H * 0.18 };
    }
    default: {
      const bm = BOSS_MOVES[Math.min(Math.max(move, 0), 2)]!;
      return { x: W * (0.5 + bm.a * Math.sin(t * bm.w)), y: H * 0.18 };
    }
  }
}

export type ShotType = "standard" | "spread" | "heavy";
const SHOTS: Record<ShotType, { interval: number; volley: { dx: number; vx: number; damage: number }[] }> = {
  standard: { interval: 0.09, volley: [{ dx: -5, vx: 0, damage: 1 }, { dx: 5, vx: 0, damage: 1 }] },
  spread: { interval: 0.135, volley: [{ dx: -4, vx: -28, damage: 1 }, { dx: 0, vx: 0, damage: 1 }, { dx: 4, vx: 28, damage: 1 }] },
  heavy: { interval: 0.18, volley: [{ dx: 0, vx: 0, damage: 4 }] },
};
export const isShotType = (v: unknown): v is ShotType => v === "standard" || v === "spread" || v === "heavy";

export interface SimStage {
  mode: Mode;
  durationSec: number;
  bossHp?: number | null;
  bossMove?: number | null;
  emitters: Emitter[];
  lifeMode?: LifeMode | null;
  lifeCount?: number | null;
  waves?: Wave[] | null;
  bossSize?: number | null;
  bossLook?: number | null;
  awaken?: number | null;
  bossX?: number | null;
  bossY?: number | null;
  mooks?: number | null;
  mooksBreakable?: boolean | null;
  mookHits?: number | null;
  mooksClear?: boolean | null;
  bodyHit?: boolean | null;
  /** ボスの段階の数(3〜5。無ければ3)。1.3.0 から */
  phases?: number | null;
  /** 竜王だけ: 段階ごとの姿(0〜3)。1.4.0 から */
  forms?: number[] | null;
  /** 段階ごとのボスの動き。1.5.1 から */
  pm?: number[] | null;
  /** 耐久の段階の秒数(0 はふつう)。1.5.2 から */
  pd?: number[] | null;
  /** 段階ごとのボスの位置。1.7.0 から */
  hx?: number[] | null;
  hy?: number[] | null;
  /** 段階が変わっても弾を消さない。1.6.0 から */
  kb?: boolean | null;
}

/** 1つの場面。連戦以外は、ステージ全体が「場面1つ」 */
interface Spec { boss: boolean; damage: boolean; limit: number; hp: number; move: number; emitters: Emitter[]; size: number; look: number; awaken?: number; forms?: number[]; homeDX: number; homeDY: number; mooks?: number; breakable: boolean; mookHits: number; mooksClear: boolean; bodyHit: boolean; phases: number; oneUp: number; moves?: number[]; holds?: number[]; keepBullets: boolean; homes?: { x: number; y: number }[] }
/** 段階ごとのボスの位置のずらし量(1.7.0。アプリの WaveSpec.homes / home(inPhase:) と同じ) */
const homesOf = (xs?: number[] | null, ys?: number[] | null): { x: number; y: number }[] | undefined =>
  xs && ys && xs.length === ys.length && xs.length > 0 ? xs.map((v, i) => ({ x: (v - 0.5) * W, y: (ys[i]! - 0.2) * H })) : undefined;
const homeInPhase = (sp: Spec, phase: number): { x: number; y: number } => {
  const hs = sp.homes;
  return hs ? hs[Math.min(Math.max(phase, 1), hs.length) - 1]! : { x: sp.homeDX, y: sp.homeDY };
};
/** 段階 phase(1〜)のボスの動き(アプリの WaveSpec.move(inPhase:) と同じ) */
const moveInPhase = (sp: Spec, phase: number): number => {
  const ms = sp.moves;
  if (!ms || ms.length === 0) return sp.move;
  return ms[Math.min(Math.max(phase, 1), ms.length) - 1]!;
};
/** 耐久の段階(アプリの WaveSpec.hold / hpAtStart / hpFloor と同じ) */
const holdInPhase = (sp: Spec, phase: number): number => (sp.damage || !sp.holds || phase < 1 || phase > sp.holds.length ? 0 : sp.holds[phase - 1]!);
const hpAtStart = (sp: Spec, phase: number): number => Math.trunc((sp.hp * (sp.phases - phase + 1)) / Math.max(1, sp.phases));
const hpFloor = (sp: Spec, phase: number): number => {
  for (let j = phase + 1; j <= sp.phases; j++) if (holdInPhase(sp, j) > 0) return hpAtStart(sp, j);
  return 0;
};
/** 段階が変わったときに、名前の帯を出している(ボスが撃たない)秒数 */
const PHASE_BANNER_SECONDS = 1.2;
/** 自機を追うボス(1.6.0)の動きの番号・横の速さ(px/秒)・中心から動ける幅(px)。アプリの Simulation.chaseMove などと同じ */
export const BOSS_MOVE_CHASE = 12, BOSS_CHASE_SPEED = 70, BOSS_CHASE_RANGE = 140;
/** だんだん大きく・小さくの、標準の秒数(アプリの Emitter.growTimeDefault と同じ) */
const GROW_TIME_DEFAULT = 2;
/** 段階ごとの動きが変わるとき、前の動きの位置から移る秒数(アプリの Simulation.moveBlendSeconds と同じ) */
const MOVE_BLEND_SECONDS = 1.2;
/** 倒せる雑魚の体力・当たる半径(アプリの DanmakuConfig.mookHp / Simulation.mookRadius と同じ) */
const MOOK_HP = 20;
/** 雑魚を倒すのに当てる回数(1〜50、無ければ 20)。アプリの Wave.sanitizedMookHits と同じ */
const mookHitsOf = (v: number | null | undefined): number => (typeof v === "number" && Number.isFinite(v) ? Math.min(Math.max(Math.trunc(v), 1), 50) : MOOK_HP);
const MOOK_RADII = [9, 13, 18];
/** 雑魚が出る発射台か(アプリの Simulation.hasMook と同じ) */
const hasMook = (m: Emitter, boss: boolean): boolean => !["rain", "sideL", "sideR", "corner", "lightning", "pincer", "zoneRain", "encircle", "slideLaser", "uprising", "constellation", "needleRain"].includes(m.t) && m.cr === undefined && (!boss || m.p === 1);
const INTERMISSION = 1.5;
/** 1UP(アプリの Simulation.oneUpHeal / oneUpFallSpeed / oneUpPickRadius と同じ) */
const ONE_UP_HEAL = 3, ONE_UP_FALL = 90, ONE_UP_RADIUS = 18;

function specsOf(st: SimStage): Spec[] {
  if (st.mode === "sequence" && st.waves && st.waves.length > 0) {
    return st.waves.map((w) => ({ boss: w.kind === "boss", damage: false, limit: w.durationSec, hp: w.bossHp ?? 0, move: w.bossMove ?? 0, emitters: w.emitters, size: w.bossSize ?? 1, look: w.bossLook ?? 0, awaken: w.awaken, forms: w.kind === "boss" ? (w.forms ?? undefined) : undefined, homeDX: ((w.bossX ?? 0.5) - 0.5) * W, homeDY: ((w.bossY ?? 0.2) - 0.2) * H, mooks: w.mooks ?? undefined, breakable: w.mooks !== undefined && w.mooks !== null && w.mooksBreakable === true, mookHits: mookHitsOf(w.mookHits), mooksClear: w.kind === "survive" && w.mooks !== undefined && w.mooks !== null && w.mooksBreakable === true && w.mooksClear === true, bodyHit: w.kind === "boss" && w.bodyHit === true, phases: w.kind === "boss" ? (w.phases ?? 3) : 3, oneUp: w.kind === "boss" ? (w.oneUp ?? 0) : 0, moves: w.kind === "boss" ? (w.pm ?? undefined) : undefined, holds: w.kind === "boss" ? (w.pd ?? undefined) : undefined, keepBullets: w.kind === "boss" && w.kb === true, homes: w.kind === "boss" ? homesOf(w.hx, w.hy) : undefined }));
  }
  return [{ boss: st.mode !== "survive", damage: st.mode === "damage", limit: timeLimitSec(st.mode, st.durationSec), hp: st.bossHp ?? 0, move: st.bossMove ?? 0, emitters: st.emitters, size: st.bossSize ?? 1, look: st.bossLook ?? 0, awaken: st.awaken ?? undefined, forms: st.mode !== "survive" ? (st.forms ?? undefined) : undefined, homeDX: ((st.bossX ?? 0.5) - 0.5) * W, homeDY: ((st.bossY ?? 0.2) - 0.2) * H, mooks: st.mooks ?? undefined, breakable: st.mooks !== undefined && st.mooks !== null && st.mooksBreakable === true, mookHits: mookHitsOf(st.mookHits), mooksClear: st.mode === "survive" && st.mooks !== undefined && st.mooks !== null && st.mooksBreakable === true && st.mooksClear === true, bodyHit: st.mode !== "survive" && st.bodyHit === true, phases: st.mode !== "survive" ? (st.phases ?? 3) : 3, oneUp: 0, moves: st.mode !== "survive" ? (st.pm ?? undefined) : undefined, holds: st.mode === "boss" ? (st.pd ?? undefined) : undefined, keepBullets: st.mode !== "survive" && st.kb === true, homes: st.mode !== "survive" ? homesOf(st.hx, st.hy) : undefined }];
}

export type Outcome = "playing" | "cleared" | "hit" | "timeUp";
export interface SimResult { outcome: Outcome; tick: number; hp: number; damage: number; lifeLeft: number; wave: number; defeats: number; bulletCount: number; bulletHash: number; bulletHashCoarse: number }

// --- 乱数(mulberry32)とハッシュ(FNV-1a)
export interface Rng { (): number; state: number }
export function mulberry(seed: number): Rng {
  const f = (() => {
    f.state = (f.state + 0x6d2b79f5) >>> 0;
    const a = f.state;
    let t = Math.imul(a ^ (a >>> 15), 1 | a) >>> 0;
    t = ((t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t) >>> 0;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  }) as Rng;
  f.state = seed >>> 0;
  return f;
}

class Fnv {
  value = 2166136261;
  addByte(b: number) { this.value = Math.imul(this.value ^ (b & 0xff), 16777619) >>> 0; }
  addInt32(n: number) { const u = n >>> 0; for (let s = 0; s < 32; s += 8) this.addByte((u >>> s) & 0xff); }
}

/** アプリの Stage.seed と同じ。ライフの設定は入れない */
export function stageSeed(st: SimStage): number {
  const h = new Fnv();
  h.addInt32(st.mode === "boss" ? 1 : st.mode === "damage" ? 2 : st.mode === "sequence" ? 3 : 0);
  h.addInt32(st.bossHp ?? 0);
  h.addInt32(st.bossMove ?? 0);
  h.addInt32(st.durationSec);
  hashEmitters(h, st.emitters);
  if (st.mode === "sequence") {
    for (const w of st.waves ?? []) {
      h.addInt32(w.kind === "boss" ? 1 : 0);
      h.addInt32(w.durationSec);
      h.addInt32(w.bossHp ?? 0);
      h.addInt32(w.bossMove ?? 0);
      hashEmitters(h, w.emitters);
    }
  }
  return h.value;
}

function hashEmitters(h: Fnv, list: Emitter[]) {
  for (const m of list) {
    h.addInt32((PATTERNS as readonly string[]).indexOf(m.t));
    for (const q of [m.x, m.y, m.s, m.e, m.i, m.v]) h.addInt32(Math.round(q * 100));
    h.addInt32(m.c); h.addInt32(Math.round(m.r)); h.addInt32(m.k); h.addInt32(m.ph);
    if (m.a) h.addInt32(1000 + m.a);   // 回さないときは混ぜない(アプリの Stage.seed と同じ)
    if (m.p) h.addInt32(m.p);   // 標準(0)のときは混ぜない: アプリの Stage.seed と同じ
  }
}

interface Follow { pts: readonly number[]; ox: number; oy: number; cs: number; sn: number; scale: number }
interface Bullet {
  x: number; y: number; vx: number; vy: number; color: number; turn: number; homeLeft: number; accel: number; maxSpeed: number; bounces: number; script: number; age: number; follow?: Follow;
  /** 光線の予告の秒数(発射台の bc。1.5.2。なければ BEAM_CHARGE) */
  bc?: number;
  /** 逆再生の弾(発射台の rv。1.5.4): 発射台に戻り着くまでの残り秒数(アプリの Bullet.revLeft と同じ) */
  rl?: number;
  /** 重力弾・膨らむ泡・地雷・爆風だけが使う(ない弾は 0 と同じ)。アプリの Bullet と同じ意味 */
  gravity?: number; radius?: number; grow?: number; growMax?: number; fuse?: number;
  /** スワイプ弾幕: もうかすった弾(1発で1回だけ数える) */
  grazed?: boolean;
  /** 見た目の番号。16 以上はボス専用の弾で、種類ごとに当たる半径が決まる(アプリの BulletLook と同じ) */
  look?: number;
  /** 堕天使の技だけが使う予備の数値(羽・破片・閉じる輪)。アプリの Bullet と同じ意味 */
  u0?: number; u1?: number; u2?: number; u3?: number;
  /** 発射台の「弾の大きさ」の倍率(1.5.1。無ければ 1)と、画面の外でも消さない(om)。撃った弾にだけ付ける(アプリの Bullet.scale / wideCull と同じ) */
  sc?: number; wc?: boolean;
  /** 画面の下の端でもはね返る(発射台の bb。1.6.0。アプリの Bullet.floorBounce と同じ) */
  fb?: boolean;
  /** 回復の弾(発射台の hl。1.6.0。アプリの Bullet.heal と同じ) */
  hl?: boolean;
  /** だんだん大きく・小さく(発射台の gz。1.6.0): 1秒あたりの倍率の変化と、行き着く倍率(アプリの Bullet.scaleRate / scaleTo と同じ) */
  sr?: number; st?: number;
  /** はじける数(発射台の bk。1.6.3。無ければパターンの標準)と、ついていく発射台の番号(発射台の fo。1.6.3)。アプリの Bullet.burstN / anchor と同じ */
  bk?: number; an?: number;
  /** 上の端でもはね返る(発射台の ub。1.7.0)。ほかの発射台を載せた弾(1.7.0): 撃った発射台の番号と、載せて飛んでいる秒数(アプリの ceilBounce / carrier / rideAge と同じ) */
  cb?: boolean; ca?: number; ra?: number;
}
/** はじけて生まれた弾に、親の弾の大きさ(変化の途中も)・画面の外でも消さない・形を引き継ぐ(1.6.3。アプリの Bullet.inherit と同じ)。legacy は 1.6.2 までの計算(引き継がない) */
function inherit(p: Bullet, c: Bullet, legacy: boolean): Bullet {
  if (legacy) return c;
  if (p.sc !== undefined) c.sc = p.sc;
  if (p.sr !== undefined) c.sr = p.sr;
  if (p.st !== undefined) c.st = p.st;
  if (p.wc !== undefined) c.wc = p.wc;
  if ((p.look ?? 0) < FIRST_SPECIAL_LOOK && p.look !== undefined) c.look = p.look;
  return c;
}
/** 左右の壁(と、fb なら下の端)ではね返る。はね返る回数は共通(アプリの Bullet.wallBounce と同じ) */
function wallBounce(b: Bullet) {
  if (b.bounces <= 0) return;
  if (b.x < 0) { b.x = -b.x; b.vx = -b.vx; b.bounces -= 1; }
  else if (b.x > W) { b.x = 2 * W - b.x; b.vx = -b.vx; b.bounces -= 1; }
  if (b.fb && b.bounces > 0 && b.y > H && b.vy > 0) { b.y = 2 * H - b.y; b.vy = -b.vy; b.bounces -= 1; }
  if (b.cb && b.bounces > 0 && b.y < 0 && b.vy < 0) { b.y = -b.y; b.vy = -b.vy; b.bounces -= 1; }
}
/** ほかの発射台を載せられる弾か(アプリの Bullet.canCarryRider と同じ) */
const canCarryRider = (b: Bullet): boolean => b.script !== BEAM_SCRIPT && b.script !== BLAST_SCRIPT && b.script !== MINE_SCRIPT && b.script !== RING_SCRIPT && b.script !== 50 && !(b.script >= 30 && b.script < 40);
/** 同時に発射台を載せて撃てる弾の数の上限(アプリの Simulation.maxCarriers と同じ) */
const MAX_CARRIERS = 60;
/** だんだん大きく・小さく(1.6.0): 行き着く大きさまで変える。0 まで小さくなったら true(消える)。アプリと同じ */
function growScale(b: Bullet, dt: number): boolean {
  if (!b.sr) return false;
  const sr = b.sr, to = b.st ?? 1;
  b.sc = (b.sc ?? 1) + sr * dt;
  if ((sr > 0 && b.sc >= to) || (sr < 0 && b.sc <= to)) { b.sc = to; b.sr = 0; }
  return b.sc <= 0;
}
/** 回復の弾にできる、ふつうの弾か(アプリの Bullet.canHeal と同じ) */
const canHeal = (b: Bullet): boolean => b.script !== BEAM_SCRIPT && b.script !== BLAST_SCRIPT && b.script !== MINE_SCRIPT && b.script !== RING_SCRIPT && b.script < 30 && b.script !== FEATHER_SCRIPT && b.script !== SHARD_SCRIPT;
/** 撃つ・止めるをくり返す発射台で、時刻 t が止める時間なら、次に撃ち始める時刻。撃つ時間なら null(アプリの Emitter.burstResume と同じ) */
export function burstResume(m: Emitter, t: number): number | null {
  if (m.bn === undefined || m.bo === undefined) return null;
  const cyc = m.bn + m.bo;
  const u = t - m.s;
  if (u < 0) return null;
  // 小数の誤差で、撃ち始めの時刻ちょうどが「前の周の止める時間」に見えないよう、わずかに足して周を数える
  const k = Math.floor((u + 1e-9) / cyc);
  const f = u - k * cyc;
  if (f < m.bn - 1e-9) return null;
  const r = m.s + (k + 1) * cyc;
  return r > t ? r : null;   // 先へ進まない答えは返さない(同じ時刻をくり返して止まらなくなるのを防ぐ)
}
interface Shot { x: number; y: number; vx: number; damage: number; vy: number }

/** 左右反転(線対称)。アプリの Bullet.mirrorX と同じ */
function mirrorBullet(b: Bullet) {
  b.x = W - b.x; b.vx = -b.vx;
  switch (b.script) {
    case BEAM_SCRIPT: b.turn = -b.turn; if (b.gravity) b.gravity = -b.gravity; break;   // スライドレーザーの横の速さも反対に
    case BOOMERANG_SCRIPT: case WEAVE_SCRIPT: case ZIGZAG_SCRIPT: b.turn = -b.turn; break;
    case PENDULUM_SCRIPT: b.u0 = W - (b.u0 ?? 0); b.u2 = Math.PI - (b.u2 ?? 0); b.u3 = -(b.u3 ?? 0); break;
    case SHARD_SCRIPT: case RING_SCRIPT: b.u0 = W - (b.u0 ?? 0); b.u2 = Math.PI - (b.u2 ?? 0); b.turn = -b.turn; break;
    case FOLD_SCRIPT: b.u1 = -(b.u1 ?? 0); break;
    case SWAY_SCRIPT: if ((b.u3 ?? 0) !== 1) b.u2 = -(b.u2 ?? 0); break;
    case HOLD_SCRIPT: b.u1 = b.u2 === 1 ? -(b.u1 ?? 0) : Math.PI - (b.u1 ?? 0); break;
    case WIND_SCRIPT: case CURVE_SCRIPT: case DRAGON_CURVE: b.u0 = -(b.u0 ?? 0); break;
    case ORBIT_SCRIPT: b.u0 = W - (b.u0 ?? 0); b.u2 = Math.PI - (b.u2 ?? 0); b.u3 = -(b.u3 ?? 0); break;
    case LATERAL_SCRIPT: b.u0 = Math.PI - (b.u0 ?? 0); b.u2 = -(b.u2 ?? 0); break;
    case WARP_SCRIPT: b.u0 = Math.PI - (b.u0 ?? 0); break;
    case WOBBLE_SCRIPT: case HOOK_SCRIPT: b.u0 = -(b.u0 ?? 0); break;
    case KAIYU_SCRIPT: b.u0 = W - (b.u0 ?? 0); b.u2 = Math.PI - (b.u2 ?? 0); b.turn = -b.turn; break;
    case WHIRL_SCRIPT: b.u0 = W - (b.u0 ?? 0); b.u2 = Math.PI - (b.u2 ?? 0); b.turn = -b.turn; break;
    default: break;
  }
  if (b.follow) b.follow.ox = W - b.follow.ox;
}

/** 弾を出す。mir === 1 のときは、左右を反転した世界で撃って、出た弾を反転して戻す(アプリの Emit.emit と同じ) */
function emit(m: Emitter, k: number, cx: number, cy: number, px: number, py: number, rng: () => number, out: Bullet[], awakened = false, salt = 0) {
  if (m.mir !== 1) { emitCore(m, k, cx, cy, px, py, rng, out, awakened, salt); return; }
  const before = out.length;
  emitCore(m, k, W - cx, cy, W - px, py, rng, out, awakened, salt);
  for (let j = before; j < out.length; j++) mirrorBullet(out[j]!);
}

function emitCore(m: Emitter, k: number, cx: number, cy: number, px: number, py: number, rng: () => number, out: Bullet[], awakened = false, salt = 0) {
  const sp = m.v * 60;
  const n = Math.max(1, m.c);
  const deg = Math.PI / 180;
  const off = (m.a ?? 0) * deg;   // パターン全体を回す角度
  const add = (x: number, y: number, a: number) => {
    if (out.length < MAX_BULLETS) out.push({ x, y, vx: Math.cos(a) * sp, vy: Math.sin(a) * sp, color: m.k, turn: 0, homeLeft: 0, accel: 0, maxSpeed: 0, bounces: 0, script: 0, age: 0 });
  };
  switch (m.t) {
    case "ring": case "spiral":
      for (let j = 0; j < n; j++) add(cx, cy, (j * 2 * Math.PI) / n + k * m.r * deg + off);
      break;
    case "aim": {
      const b = Math.atan2(py - cy, px - cx) + off;
      for (let j = 0; j < n; j++) add(cx, cy, b + (n > 1 ? (j / (n - 1) - 0.5) * m.r * deg : 0));
      break;
    }
    case "rain":
      for (let j = 0; j < n; j++) { const x = rng() * W; const a = Math.PI / 2 + (rng() - 0.5) * 0.3; add(x, -8, a); }
      break;
    case "homing": {
      const b = Math.atan2(py - cy, px - cx) + off;
      const turn = Math.max(25, Math.abs(m.r) * 2) * deg;
      for (let j = 0; j < n; j++) {
        const a = b + (j - (n - 1) / 2) * 0.35;
        if (out.length < MAX_BULLETS) out.push({ x: cx, y: cy, vx: Math.cos(a) * sp, vy: Math.sin(a) * sp, color: m.k, turn, homeLeft: HOMING_SECONDS, accel: 0, maxSpeed: 0, bounces: 0, script: 0, age: 0 });
      }
      break;
    }
    case "flower": case "star": case "heart": {
      const rot = k * m.r * deg;
      for (let j = 0; j < n; j++) {
        const th = (j * 2 * Math.PI) / n + rot + off;
        const rel = th - rot - off;
        let f: number;
        if (m.t === "flower") f = 0.4 + 0.6 * Math.abs(Math.cos(2.5 * rel));
        else if (m.t === "star") {
          const u = (rel * 5 / (2 * Math.PI)) % 1;
          const ph = u < 0 ? u + 1 : u;
          f = 0.45 + 0.55 * Math.abs(ph - 0.5) * 2;
        } else {
          const q = -rel;
          const sq = Math.sqrt(Math.abs(Math.cos(q)));
          const rr = (2 - 2 * Math.sin(q) + (Math.sin(q) * sq) / (Math.sin(q) + 1.4)) / 4;
          f = 0.15 + 0.85 * Math.max(0, Math.min(1, rr));
        }
        if (out.length < MAX_BULLETS) out.push({ x: cx, y: cy, vx: Math.cos(th) * sp * f, vy: Math.sin(th) * sp * f, color: m.k, turn: 0, homeLeft: 0, accel: 0, maxSpeed: 0, bounces: 0, script: 0, age: 0 });
      }
      break;
    }
    case "beam": {
      const b = Math.atan2(py - cy, px - cx) + off + m.r * deg * 0.2;
      for (let j = 0; j < n; j++) {
        const f = 1 + j * 0.18;
        if (out.length < MAX_BULLETS) out.push({ x: cx, y: cy, vx: Math.cos(b) * sp * f, vy: Math.sin(b) * sp * f, color: m.k, turn: 0, homeLeft: 0, accel: 0, maxSpeed: 0, bounces: 0, script: 0, age: 0 });
      }
      break;
    }
    case "cross": {
      const per = Math.max(1, Math.trunc(n / 4));
      const rot = k * m.r * deg;
      for (let arm = 0; arm < 4; arm++) {
        const a = (arm * Math.PI) / 2 + rot + off;
        for (let j = 0; j < per; j++) {
          const f = 1 + j * 0.25;
          if (out.length < MAX_BULLETS) out.push({ x: cx, y: cy, vx: Math.cos(a) * sp * f, vy: Math.sin(a) * sp * f, color: m.k, turn: 0, homeLeft: 0, accel: 0, maxSpeed: 0, bounces: 0, script: 0, age: 0 });
        }
      }
      break;
    }
    case "accel": case "bounce": {
      const b = Math.atan2(py - cy, px - cx) + off;
      for (let j = 0; j < n; j++) {
        const a = b + (n > 1 ? (j / (n - 1) - 0.5) * m.r * deg : 0);
        if (out.length >= MAX_BULLETS) continue;
        if (m.t === "accel") out.push({ x: cx, y: cy, vx: Math.cos(a) * sp * 0.3, vy: Math.sin(a) * sp * 0.3, color: m.k, turn: 0, homeLeft: 0, accel: 0.9, maxSpeed: sp * 2, bounces: 0, script: 0, age: 0 });
        else out.push({ x: cx, y: cy, vx: Math.cos(a) * sp, vy: Math.sin(a) * sp, color: m.k, turn: 0, homeLeft: 0, accel: 0, maxSpeed: 0, bounces: 2, script: 0, age: 0 });
      }
      break;
    }
    case "stopgo": case "split": {
      const b = Math.atan2(py - cy, px - cx) + off;
      for (let j = 0; j < n; j++) {
        const a = b + (n > 1 ? (j / (n - 1) - 0.5) * m.r * deg : 0);
        if (out.length < MAX_BULLETS) out.push({ x: cx, y: cy, vx: Math.cos(a) * sp, vy: Math.sin(a) * sp, color: m.k, turn: 0, homeLeft: 0, accel: 0, maxSpeed: 0, bounces: 0, script: m.t === "stopgo" ? 1 : 2, age: 0 });
      }
      break;
    }
    case "timed": {
      for (let j = 0; j < n; j++) {
        const a = (j * 2 * Math.PI) / n + k * m.r * deg + off;
        if (out.length < MAX_BULLETS) out.push({ x: cx, y: cy, vx: Math.cos(a) * sp, vy: Math.sin(a) * sp, color: m.k, turn: 0, homeLeft: 0, accel: 0, maxSpeed: 0, bounces: 0, script: 3, age: 0 });
      }
      break;
    }
    case "sideL": case "sideR": {
      const toRight = m.t === "sideL";
      const x0 = toRight ? -8 : W + 8;
      const spread = Math.abs(m.r) * deg;
      // 高さの範囲(1.4.2 から。アプリの Emitter.heightBand と同じ): 無し = 上から 78%、1 = 画面全体、2 = 下半分
      const lo = m.yr === 2 ? 0.5 : 0, span = m.yr === 1 ? 1 : m.yr === 2 ? 0.5 : 0.78;
      for (let j = 0; j < n; j++) {
        const y = m.yr === undefined ? rng() * H * 0.78 : H * (lo + rng() * span);
        const a = (toRight ? 0 : Math.PI) + (rng() - 0.5) * 2 * spread;
        add(x0, y, a);
      }
      break;
    }
    case "corner": {
      for (const [ox, oy] of [[-8, -8], [W + 8, -8], [-8, H * 0.6], [W + 8, H * 0.6]] as const) {
        const b = Math.atan2(py - oy, px - ox);
        for (let j = 0; j < n; j++) add(ox, oy, b + (n > 1 ? (j / (n - 1) - 0.5) * m.r * deg : 0));
      }
      break;
    }
    case "sweep": {
      const b = Math.PI / 2 + Math.sin(k * 0.25) * m.r * deg + off;
      for (let j = 0; j < n; j++) add(cx, cy, b + (n > 1 ? (j / (n - 1) - 0.5) * 0.5 : 0));
      break;
    }
    case "custom": {
      // 弾幕作成モードで描いた軌道を、n 個、均等に回して出す
      const pts = m.path;
      if (!pts) break;
      for (let j = 0; j < n; j++) {
        const a = (j * 2 * Math.PI) / n + k * m.r * deg + off;
        if (out.length < MAX_BULLETS) out.push({ x: cx + pts[0]! * Math.cos(a) - pts[1]! * Math.sin(a), y: cy + pts[0]! * Math.sin(a) + pts[1]! * Math.cos(a), vx: 0, vy: 0, color: m.k, turn: 0, homeLeft: 0, accel: 0, maxSpeed: 0, bounces: 0, script: 0, age: 0, follow: { pts, ox: cx, oy: cy, cs: Math.cos(a), sn: Math.sin(a), scale: m.v / 2 } });
      }
      break;
    }
    default: {
      // 竜王・羊王の技は、弾を出すだけではない(本体の動き・範囲攻撃)。createSim が dragon.ts・sheep.ts で動かす
      if (dragonMoveIndex(m.t) >= 0 || sheepMoveIndex(m.t) >= 0) break;
      if (isPack3Pattern(m.t)) { emitPack3(m, k, cx, cy, px, py, rng, out, MAX_BULLETS); break; }
      if (isPack4Pattern(m.t)) { emitPack4(m, k, cx, cy, px, py, rng, out, MAX_BULLETS); break; }
      if (isPack5Pattern(m.t)) { emitPack5(m, k, cx, cy, px, py, rng, out, MAX_BULLETS); break; }
      if (isDragonFreePattern(m.t)) { emitDragonFree(m, k, cx, cy, px, py, rng, out, MAX_BULLETS); break; }
      if (isSantaPattern(m.t)) { emitSanta(m, k, cx, cy, px, py, rng, out, awakened, salt, MAX_BULLETS); break; }
      if (isHirePattern(m.t)) { emitHire(m, k, cx, cy, px, py, rng, out, awakened, salt, MAX_BULLETS); break; }
      if (isPuniPattern(m.t)) { emitPuni(m, k, cx, cy, px, py, rng, out, awakened, salt, MAX_BULLETS); break; }
      if (isMechPattern(m.t)) { emitMech(m, k, cx, cy, px, py, rng, out, awakened, salt, MAX_BULLETS); break; }
      if (isWitchPattern(m.t)) { emitWitch(m, k, cx, cy, px, py, rng, out, awakened, salt, MAX_BULLETS); break; }
      if (isReaperPattern(m.t)) { emitReaper(m, k, cx, cy, px, py, rng, out, awakened, salt, MAX_BULLETS); break; }
      if (isIceQueenPattern(m.t)) { emitIceQueen(m, k, cx, cy, px, py, rng, out, awakened, salt, MAX_BULLETS); break; }
      if (isKitsunePattern(m.t)) { emitKitsune(m, k, cx, cy, px, py, rng, out, awakened, salt, MAX_BULLETS); break; }
      if (isFallenAngelPattern(m.t)) { emitFallenAngel(m, k, cx, cy, px, py, rng, out, awakened, salt, MAX_BULLETS); break; }
      // 広告で解放するパターン: 弾の出し方の表に従う
      const recipe = RECIPES[m.t];
      if (recipe) {
        emitRecipe(recipe, m, k, cx, cy, px, py, off, sp, n, rng, HOMING_SECONDS, (x, y, vx, vy, e) => {
          if (out.length < MAX_BULLETS) {
            out.push({ x, y, vx, vy, color: m.k, turn: e.turn, homeLeft: e.homeLeft, accel: e.accel, maxSpeed: e.maxSpeed, bounces: e.bounces, script: e.script, age: 0,
              gravity: e.gravity, radius: e.radius, grow: e.grow, growMax: e.growMax, fuse: e.fuse });
          }
        });
      }
    }
  }
}

const clamp = (v: number, lo: number, hi: number) => Math.min(hi, Math.max(lo, v));
const LIVES_RANGE = [1, 5] as const, HP_RANGE = [3, 20] as const;

/** 操作記録(dx, dy は 0.25 論理px 単位)を再生して、結果を返す。入力が尽きたら動かさずに続ける */
/** 1ステップごとの弾の様子(分析用。ランキングの確認では使わない) */
export type StepObserver = (tick: number, bullets: readonly { x: number; y: number; vx: number; vy: number; script: number; radius?: number }[], player: { x: number; y: number }) => void;

export interface SwipeOptions {
  swipe?: boolean;
  /** ランダムの狙い方(aim === 2)の並びを決める月(UTC の 西暦×12 + 月-1。アプリの Simulation.month と同じ) */
  month?: number;
  /** 1.6.1 までのアプリの当たり判定(大きさを変えた弾だけ違う)で計算する。古いアプリの操作記録を確かめるときだけ true */
  legacyHit?: boolean;
  /** 1.6.2 までのアプリの計算(はじけた弾が大きさを引き継がない・段階が変わった直後の名前の帯の間もボスに攻撃が効く)。古いアプリの操作記録を確かめるときだけ true */
  legacy162?: boolean;
}

/** 大きさを変えた弾(発射台の sz・gz)があるステージか。あるときだけ、1.6.1 までと 1.6.2 からで当たり判定が違う */
export function usesScaledBullets(stage: SimStage): boolean {
  const scaled = (ms: Emitter[] | null | undefined) => (ms ?? []).some((m) => (m.sz !== undefined && m.sz !== 100) || m.gz !== undefined);
  return scaled(stage.emitters) || (stage.waves ?? []).some((w) => scaled(w.emitters));
}

/** かする距離の2乗(アプリの Bullet.grazeDistanceSquared と同じ)。ふつうの弾は 18px、巨大弾や広さのある弾は当たる広さ + 12.5px */
const GRAZE_MARGIN = 12.5;
export function grazeDistanceSquared(b: Bullet, legacyHit = false): number {
  const radius = b.radius ?? 0;
  if ((b.sc ?? 1) === 1 && b.script !== GIANT_SCRIPT && radius === 0 && (b.look ?? 0) < FIRST_SPECIAL_LOOK) { const r = HIT_R + GRAZE_MARGIN; return r * r; }
  const r = Math.sqrt(hitDistanceSquared(b, legacyHit)) + GRAZE_MARGIN;
  return r * r;
}

/**
 * 1 ステップずつ進められるゲーム計算。`simulate` はこれを最後まで回すだけ。
 * `swipe: true` はスワイプ弾幕用(ライフ 1・自機はショットを撃たない・ボスの場面は「ダメージ勝負」と同じ扱い)
 */
export function createSim(stage: SimStage, shotType: ShotType = "standard", observe?: StepObserver, opts: SwipeOptions = {}) {
  const swipe = opts.swipe === true;
  const legacyHit = opts.legacyHit === true;
  const legacy162 = opts.legacy162 === true;
  const specs = specsOf(stage);
  if (swipe) for (const sp of specs) if (sp.boss) sp.damage = true;
  let wi = 0;
  const spec = () => specs[wi]!;
  const lifeMode: LifeMode = swipe ? "lives" : (stage.lifeMode ?? "lives");
  const range = lifeMode === "lives" ? LIVES_RANGE : HP_RANGE;
  const lifeMax = swipe ? 1 : clamp(stage.lifeCount ?? 1, range[0], range[1]);
  let lifeLeft = lifeMax;
  let hp = specs[0]!.hp;
  let damage = 0;
  let defeats = 0;
  const shotDef = SHOTS[shotType];
  const salt = stageSeed(stage);
  const rng = mulberry(salt);
  const month = opts.month ?? 0;
  /** ランダムの狙い方の、発射台ごとの乱数(場面の始めに作り直す。アプリの resetAimRng と同じ) */
  const aimRngOf = (): Rng[] => spec().emitters.map((_, idx) => {
    const h = new Fnv();
    h.addInt32(salt); h.addInt32(month); h.addInt32(wi); h.addInt32(idx);
    return mulberry(h.value);
  });
  let next = specs[0]!.emitters.map((m) => m.s);
  let shotCount = specs[0]!.emitters.map(() => 0);
  /** 倒せる雑魚の残りの体力(発射台ごと。いない・倒せないものは 0) */
  const mookHPOf = (sp: Spec): number[] => sp.emitters.map((m) => (sp.breakable && hasMook(m, sp.boss) ? sp.mookHits : 0));
  let mookHP = mookHPOf(specs[0]!);
  /** 自機を追う発射台の横のずれ(px。1.5.4。アプリの Simulation.chaseDX と同じ)。場面の始めに 0 */
  let chaseDX: number[] = specs[0]!.emitters.map(() => 0);
  /** ついていく衛星(1.6.3)のための、発射台(ボス)の1ステップ前の位置(アプリの anchorPrev と同じ) */
  let anchorPrev: ({ x: number; y: number } | null)[] = specs[0]!.emitters.map(() => null);
  /** 発射台 idx の、いまの位置(アプリの Simulation.emitterPoint と同じ) */
  const emitterPoint = (idx: number): { x: number; y: number } => movedPoint(spec().emitters[idx]!, t - waveStart, chaseDX[idx] ?? 0);
  let aimRng: Rng[] = aimRngOf();
  let bullets: Bullet[] = [];
  let shots: Shot[] = [];
  let tick = 0, t = -READY, waveStart = 0;
  let px = W / 2, py = H * 0.85;
  let holdUntil = holdInPhase(specs[0]!, 1);
  let phase = 1, banner = 0, flash = 0, cooldown = 0, shieldUntil = 0;
  let outcome: Outcome = "playing";
  let invincible = false, countsGrazes = true, grazeCount = 0;
  let grazedThisStep: Bullet[] = [];
  /** 竜王の状態(アプリの Simulation.dragon と同じ) */
  let dragon = newDragon();
  const isDragon = () => spec().boss && spec().look === DRAGON_LOOK;
  /** 段階ごとの動き(1.5.1): 動きが変わったときの、前の動きと、変わった時刻(場面の経過秒)。null は移っている途中でない(アプリと同じ) */
  let moveFrom: number | null = null, moveChangeT = 0, moveFromPhase = 1;
  /** いまの段階で撃ってよくなった時刻(1.7.0。アプリの phaseReadyT と同じ) */
  let phaseReadyT = 0;
  /** 自機を追うボス(1.6.0)の、中心からの横のずれ(px。アプリの Simulation.bossChaseDX と同じ)。場面の始めに 0 */
  let bossChaseDX = 0;
  /** 動き move のボスの位置(アプリの Simulation.bossPosition(character:move:...) と同じ) */
  const posFor = (sp: Spec, move: number, wt: number, home: { x: number; y: number }): { x: number; y: number } => {
    const cdx = move === BOSS_MOVE_CHASE ? bossChaseDX : 0;
    if (!isCharacterLook(sp.look)) {
      const p0 = bossPoint(move, wt);
      const p = { x: p0.x + cdx, y: p0.y };
      if (home.x === 0 && home.y === 0) return p;
      return { x: Math.min(Math.max(p.x + home.x, 24), W - 24), y: Math.min(Math.max(p.y + home.y, 24), H * 0.5) };
    }
    // キャラクターのボス: 動きの指定がなければ定位置のゆれ。指定があれば、図形のボスと同じ動きを、キャラクターの高さで
    let base: { x: number; y: number };
    if (move === 0) base = { x: W / 2 + Math.sin(wt * 60 * 0.012) * (isGiantLook(sp.look) ? 12 : 30), y: (sp.look === SHEEP_LOOK ? 120 : 128) + Math.sin(wt * 60 * 0.02) * 5 };
    else { const q = bossPoint(move, wt); base = { x: q.x + cdx, y: q.y + CHARACTER_MOVE_Y_OFFSET }; }
    return move === 0 && home.x === 0 && home.y === 0 ? base
      : { x: Math.min(Math.max(base.x + home.x, 40), W - 40), y: Math.min(Math.max(base.y + home.y, 60), H * 0.5) };
  };
  /** 本体のずれを足す前の、ボスの位置。段階ごとの動きの切り替えは、なめらかに移る(アプリの Simulation.bossBase と同じ) */
  const bossBaseOf = (sp: Spec): { x: number; y: number } => {
    const waveT = t - waveStart, wt = Math.max(0, waveT);
    let p = posFor(sp, moveInPhase(sp, phase), wt, homeInPhase(sp, phase));
    if (moveFrom !== null) {
      const u = (waveT - moveChangeT) / MOVE_BLEND_SECONDS;
      if (u < 1) {
        const q = posFor(sp, moveFrom, wt, homeInPhase(sp, moveFromPhase));
        const k = u <= 0 ? 0 : u * u * (3 - 2 * u);
        p = { x: q.x + (p.x - q.x) * k, y: q.y + (p.y - q.y) * k };
      }
    }
    return p;
  };
  const dragonBase = (): { x: number; y: number } => bossBaseOf(spec());
  const denv: DragonEnv = {
    get d() { return dragon; },
    rng: () => rng(),
    px: () => px, py: () => py,
    setPlayer: (x, y) => { px = x; py = y; },
    bullets: () => bullets,
    setBullets: (b) => { bullets = b as Bullet[]; },
    base: dragonBase,
    get scale() { return characterScaleOf(spec().size); },
    maxBullets: MAX_BULLETS,
  } as DragonEnv;
  /** いまの段階の姿(アプリの dragonForm) */
  const dragonForm = (): number => {
    const f = spec().forms;
    if (f && phase - 1 < f.length && phase >= 1) return Math.min(Math.max(f[phase - 1]!, 0), 3);
    const aw = spec().awaken;
    return spec().boss && aw !== undefined && phase >= aw ? 1 : 0;
  };
  /** 竜王の攻撃(範囲・本体・竜巻・大火球)に当たったとき。終わったら true(アプリの dragonHit) */
  const dragonHit = (bind: number, kill: boolean): boolean => {
    if (invincible || tick < shieldUntil || dragon.inv > 0) return false;
    dragon.inv = DRAGON_INV;
    if (bind > 0) dragon.bind = Math.max(dragon.bind, bind);
    lifeLeft = kill ? 0 : lifeLeft - 1;
    if (lifeLeft <= 0) { outcome = "hit"; return true; }
    if (lifeMode === "lives") shieldUntil = tick + Math.round(LIFE_SHIELD_SECONDS / STEP);
    return false;
  };

  /** いまの段階。HP(ダメージ勝負は時間)を段階の数で等分する(アプリの phaseOf と同じ。3段階はこれまでと同じ) */
  const phaseOf = (waveT: number) => {
    const sp = spec();
    const n = sp.phases;
    if (sp.damage) {
      const f = Math.max(0, waveT) / sp.limit;
      for (let j = 1; j < n; j++) if (f < j / n) return j;
      return n;
    }
    const r = hp / Math.max(1, sp.hp);
    for (let j = 1; j < n; j++) if (r > (n - j) / n) return j;
    return n;
  };

  /** 落ちてくる1UP(拾うか、画面の下へ出るまで残る) */
  let oneUpItem: { x: number; y: number } | null = null;
  /** 1UP を取った: ライフ制は+1(最大5)、HP 制は3回復(最大まで)。アプリの gainLife と同じ */
  const gainLife = () => {
    lifeLeft = lifeMode === "lives" ? Math.min(lifeLeft + 1, LIVES_RANGE[1]) : Math.min(lifeLeft + ONE_UP_HEAL, lifeMax);
  };

  /** 自機の弾が、倒せる雑魚に当たったか。当たったら体力を減らして true(アプリの hitMook と同じ) */
  const hitMook = (s: Shot): boolean => {
    const sp = spec();
    if (!sp.breakable || sp.mooks === undefined) return false;
    const r = MOOK_RADII[Math.min(Math.max(sp.mooks, 0), 2)]!;
    for (let idx = 0; idx < sp.emitters.length; idx++) {
      if (!(mookHP[idx]! > 0)) continue;
      const q = emitterPoint(idx);
      const dx = s.x - q.x, dy = s.y - q.y;
      if (dx * dx + dy * dy < r * r) { mookHP[idx]! -= 1; return true; }
    }
    return false;
  };
  const mookDestroyed = (idx: number): boolean => {
    const sp = spec();
    return sp.breakable && sp.mooks !== undefined && (mookHP[idx] ?? 0) <= 0 && hasMook(sp.emitters[idx]!, sp.boss);
  };

  /** 次の場面へ: 画面の弾と自機の弾を消し、切り替えの間(自機は動ける)のあとに新しい場面が始まる */
  const advanceWave = (dt: number) => {
    wi += 1;
    abortDragon(dragon);
    waveStart = t + INTERMISSION;
    bullets = [];
    shots = [];
    next = spec().emitters.map((m) => m.s);
    shotCount = spec().emitters.map(() => 0);
    mookHP = mookHPOf(spec());
    chaseDX = spec().emitters.map(() => 0);
    anchorPrev = spec().emitters.map(() => null);
    aimRng = aimRngOf();
    hp = spec().hp;
    phase = 1; banner = 0; flash = 0; cooldown = 0; moveFrom = null; moveFromPhase = 1; phaseReadyT = 0; bossChaseDX = 0;
    holdUntil = holdInPhase(spec(), 1);
    shieldUntil = Math.max(shieldUntil, tick + Math.round(INTERMISSION / dt));
  };

  /** 発射台 idx を、狙い方に合わせて撃つ(アプリの Simulation.fire と同じ)。自機狙いは自機を、固定は真下を、ランダムはばらばらの場所を狙う */
  const fire = (m: Emitter, idx: number, cx0: number, cy0: number, awakened: boolean, s: number) => {
    const before = bullets.length;
    // 発射位置のランダムなずれ(1.5.1。アプリの Simulation.emitAimed と同じ)。位置を使わないパターンは、ずらさない
    let cx = cx0, cy = cy0;
    if (m.jr !== undefined && !POSITIONLESS.includes(m.t)) {
      const o = jitterOffset(m, shotCount[idx]!, m.jr);
      cx += o.dx; cy += o.dy;
    }
    fireAimed(m, idx, cx, cy, awakened, s);
    // 1.6.3: 曲がり具合・円の広さ・はじける数(アプリの emitAimed と同じ順)
    if (m.cv !== undefined) {
      const k = m.cv / 100;
      for (let j = before; j < bullets.length; j++) { if (bullets[j]!.script === BOOMERANG_SCRIPT) bullets[j]!.turn *= k; }
    }
    if (m.ow !== undefined) {
      const k = m.ow / 100;
      for (let j = before; j < bullets.length; j++) {
        const b = bullets[j]!;
        if (b.script === BOOMERANG_SCRIPT) {
          b.x = cx + (b.x - cx) * k; b.y = cy + (b.y - cy) * k;
          b.turn /= k;
        } else if (b.script === WHIRL_SCRIPT) {
          b.u3 = (b.u3 ?? 0) * k;
          b.x = (b.u0 ?? 0) + Math.cos(b.u2 ?? 0) * b.u3; b.y = (b.u1 ?? 0) + Math.sin(b.u2 ?? 0) * b.u3;
        }
      }
    }
    if (m.bk !== undefined) {
      for (let j = before; j < bullets.length; j++) { const sc = bullets[j]!.script; if (sc === 2 || sc === MINE_SCRIPT || sc === PROXIMITY_SCRIPT) bullets[j]!.bk = m.bk; }
    }
    // 光線の予告・照射の秒数(1.5.2)。狙いを合わせる時間(u0)も、予告と同じ割合(アプリと同じ)
    if (m.bc !== undefined || m.bf !== undefined) {
      for (let j = before; j < bullets.length; j++) {
        const b = bullets[j]!;
        if (b.script !== BEAM_SCRIPT) continue;
        if (m.bc !== undefined) { b.bc = m.bc; if (b.u0) b.u0 *= m.bc / BEAM_CHARGE; }
        if (m.bf !== undefined) b.homeLeft = m.bf;
      }
    }
    // 光線の太さ(1.7.0。アプリと同じ)
    if (m.bw !== undefined) {
      const k = m.bw / 100;
      for (let j = before; j < bullets.length; j++) { const b = bullets[j]!; if (b.script === BEAM_SCRIPT) b.radius = ((b.radius ?? 0) > 0 ? b.radius! : Math.sqrt(BEAM_HIT_R2)) * k; }
    }
    // 弾の大きさ・画面の外でも消さない(1.5.1)。撃った弾にだけ付ける(アプリと同じ)
    if (m.sz !== undefined || m.om === 1) {
      const sc = (m.sz ?? 100) / 100, wide = m.om === 1;
      for (let j = before; j < bullets.length; j++) { bullets[j]!.sc = sc; bullets[j]!.wc = wide; }
    }
    // 下の端でもはね返る・回復の弾・だんだん大きく/小さく(1.6.0。アプリと同じ)
    if (m.bb === 1) for (let j = before; j < bullets.length; j++) { if (bullets[j]!.bounces > 0) bullets[j]!.fb = true; }
    if (m.ub === 1) for (let j = before; j < bullets.length; j++) { if (bullets[j]!.bounces > 0) bullets[j]!.cb = true; }
    if (m.hl === 1) for (let j = before; j < bullets.length; j++) { if (canHeal(bullets[j]!)) bullets[j]!.hl = true; }
    if (m.gz !== undefined) {
      const to = m.gz / 100, secs = m.gt ?? GROW_TIME_DEFAULT;
      for (let j = before; j < bullets.length; j++) {
        const rate = (to - (bullets[j]!.sc ?? 1)) / secs;
        if (rate !== 0) { bullets[j]!.sr = rate; bullets[j]!.st = to; }
      }
    }
    // 逆再生(1.5.4): 画面の端から発射台へ戻ってくる弾にする(アプリと同じ)
    if (m.rv === 1) {
      const cache = new Map<readonly number[], readonly number[]>();
      const rev = (pts: readonly number[]) => { let c = cache.get(pts); if (!c) { c = reversedPath(pts); cache.set(pts, c); } return c; };
      for (let j = before; j < bullets.length; j++) reverseFlight(bullets[j]!, rev);
    }
    // ほかの発射台を載せる(1.7.0): 飛んでいく弾にだけ、発射台の番号を付ける
    if (m.cr === undefined && spec().emitters.some((e) => e.cr === idx + 1)) for (let j = before; j < bullets.length; j++) { if (canCarryRider(bullets[j]!)) bullets[j]!.ca = idx; }
    // 衛星がついていく(1.6.3): まわっている弾に、発射台の番号を付ける(アプリの Simulation.fire と同じ)
    if (m.fo === 1) for (let j = before; j < bullets.length; j++) { if (bullets[j]!.script === BOOMERANG_SCRIPT) bullets[j]!.an = idx; }
  };
  const fireAimed = (m: Emitter, idx: number, cx: number, cy: number, awakened: boolean, s: number) => {
    if (m.aim === 1) {
      emit(m, shotCount[idx]!, cx, cy, cx, Math.max(H * 0.85, cy + 40), rng, bullets, awakened, s);
    } else if (m.aim === 2) {
      const r = aimRng[idx]!;
      const tx = W * (0.1 + 0.8 * r()), ty = H * (0.5 + 0.45 * r());
      emit(m, shotCount[idx]!, cx, cy, tx, ty, r, bullets, awakened, s);
    } else {
      emit(m, shotCount[idx]!, cx, cy, px, py, rng, bullets, awakened, s);
    }
  };

  /** 弾に載った発射台(1.7.0)を撃つ(アプリの Simulation.fireRiders と同じ順) */
  const fireRiders = (sp: Spec, waveT: number, dt: number): void => {
    if (!sp.emitters.some((m) => m.cr !== undefined)) return;
    const n = bullets.length;
    let used = 0;
    for (let i = 0; i < n; i++) {
      const b = bullets[i]!;
      if (b.ca === undefined) continue;
      const before = b.ra ?? 0, now = before + dt;
      b.ra = now;
      const x = b.x, y = b.y;
      if (isDormant(b) || x < 0 || x > W || y < 0 || y > H) continue;
      used += 1;
      if (used > MAX_CARRIERS) continue;
      for (let idx = 0; idx < sp.emitters.length; idx++) {
        const m = sp.emitters[idx]!;
        if (m.cr !== b.ca + 1) continue;
        if (sp.boss) { if (!firesInPhase(m.ph, phase) || banner > 0 || waitsForStart(m, waveT)) continue; }
        else if (waveT < m.s || waveT >= Math.min(m.e, sp.limit)) continue;
        const iv = Math.max(0.05, m.i);
        if (Math.floor(now / iv) <= Math.floor(before / iv)) continue;
        if (burstResume(m, waveT) !== null) continue;
        const b0 = bullets.length;
        fire(m, idx, x, y, sp.boss && sp.awaken !== undefined && phase >= sp.awaken, sp.boss ? salt : 0);
        if (m.sh) for (let j = b0; j < bullets.length; j++) bullets[j]!.look = m.sh;
        shotCount[idx]!++;
      }
    }
  };
  /** ボス戦の撃ち始め(bs。1.7.0)を待っているか */
  const waitsForStart = (m: Emitter, waveT: number): boolean => m.bs !== undefined && waveT < phaseReadyT + m.bs;

  /** 1 ステップ(1/120 秒)進める。dx0, dy0 は 0.25 論理px 単位。終了後は何もしない */
  const step = (dx0: number, dy0: number): void => {
    if (outcome !== "playing") return;
    grazedThisStep = [];
    const dt = STEP;
    tick += 1;
    t += dt;
    // 竜王のバインド中は、動けない(入力を使わない)
    const pxBefore = px, pyBefore = py;
    if (dragon.bind === 0) {
      px = clamp(px + dx0 * MOVE_UNIT, 6, W - 6);
      py = clamp(py + dy0 * MOVE_UNIT, 6, H - 6);
    }
    if (isDragon() && (dragon.windX !== 0 || dragon.windY !== 0 || dragon.pull !== 0)) dragonPushPlayer(denv);
    // 落ちてくる1UP: 自機が触れたら取る。画面の下へ出たら消える(アプリと同じ)
    if (oneUpItem) {
      const item = { x: oneUpItem.x, y: oneUpItem.y + ONE_UP_FALL * dt };
      const ix = item.x - px, iy = item.y - py;
      if (ix * ix + iy * iy < ONE_UP_RADIUS * ONE_UP_RADIUS) { oneUpItem = null; gainLife(); }
      else oneUpItem = item.y > H + 20 ? null : item;
    }

    const sp = spec();
    const waveT = t - waveStart;
    // 自機を追う発射台(1.5.4): 自機が動いたあとに近づける(雑魚の当たり判定・発射より前。アプリと同じ)
    if (waveT >= 0) {
      for (let idx = 0; idx < sp.emitters.length; idx++) {
        const m = sp.emitters[idx]!;
        if (m.mv !== 6) continue;
        const w = m.mw ?? MOVE_WIDTH_DEFAULT;
        const want = Math.min(w, Math.max(-w, px - m.x * W));
        const lim = 4 * w / (m.mt ?? MOVE_PERIOD_DEFAULT) * dt;
        chaseDX[idx]! += Math.min(lim, Math.max(-lim, want - chaseDX[idx]!));
      }
    }
    // 自機を追うボス(1.6.0): いまの動き(移っている途中なら前の動きも)が「自機を追う」なら、自機の真上へ近づける(アプリと同じ)
    if (sp.boss && waveT >= 0 && (moveInPhase(sp, phase) === BOSS_MOVE_CHASE || moveFrom === BOSS_MOVE_CHASE)) {
      const home = W * 0.5 + homeInPhase(sp, phase).x;
      const want = Math.min(BOSS_CHASE_RANGE, Math.max(-BOSS_CHASE_RANGE, px - home));
      const lim = BOSS_CHASE_SPEED * dt;
      bossChaseDX += Math.min(lim, Math.max(-lim, want - bossChaseDX));
    }
    // 衛星がついていく(1.6.3): 発射台(ボスの位置から撃つものはボス)が前のステップから動いたぶんだけ、まわっている衛星を動かす(アプリの followAnchors と同じ)
    if (waveT >= 0 && sp.emitters.some((m) => m.fo === 1)) {
      if (anchorPrev.length !== sp.emitters.length) anchorPrev = sp.emitters.map(() => null);
      const delta = new Map<number, { dx: number; dy: number }>();
      for (let idx = 0; idx < sp.emitters.length; idx++) {
        const m = sp.emitters[idx]!;
        if (m.fo !== 1) continue;
        let q: { x: number; y: number };
        if (sp.boss && m.p !== 1) {
          q = bossBaseOf(sp);
          if (isGiantLook(sp.look) && (dragon.boffX !== 0 || dragon.boffY !== 0)) q = { x: q.x + dragon.boffX, y: q.y + dragon.boffY };
        } else q = emitterPoint(idx);
        const prev = anchorPrev[idx];
        if (prev) delta.set(idx, { dx: q.x - prev.x, dy: q.y - prev.y });
        anchorPrev[idx] = q;
      }
      if (delta.size > 0) {
        for (const b of bullets) {
          if (b.an === undefined || b.script !== BOOMERANG_SCRIPT || !(b.homeLeft > 0)) continue;
          const d = delta.get(b.an);
          if (d) { b.x += d.dx; b.y += d.dy; }
        }
      }
    }
    const angel = isCharacterLook(sp.look);
    let bp = sp.boss ? bossBaseOf(sp) : { x: 0, y: 0 };
    // 竜王は、技で本体が動く(アプリの bossPosition と同じく、ずれを足す)
    if (sp.boss && isGiantLook(sp.look) && (dragon.boffX !== 0 || dragon.boffY !== 0)) bp = { x: bp.x + dragon.boffX, y: bp.y + dragon.boffY };
    const bx = !sp.boss ? 0 : bp.x;
    const by = !sp.boss ? 0 : bp.y;
    const charScale = angel ? characterScaleOf(sp.size) : 1;
    const bossRadius = angel ? (sp.look === DRAGON_LOOK ? DRAGON_RADIUS : sp.look === SHEEP_LOOK ? SHEEP_RADIUS : FALLEN_ANGEL_RADIUS) * charScale : bossRadiusOf(sp.size);
    if (sp.boss) {
      const ph = phaseOf(waveT);
      if (ph !== phase) {
        // 段階ごとの動き: 動きが変わるなら、前の動きから移り始める(アプリと同じ)
        const oldMove = moveInPhase(sp, phase), newMove = moveInPhase(sp, ph);
        const h0 = homeInPhase(sp, phase), h1 = homeInPhase(sp, ph);
        if (oldMove !== newMove || h0.x !== h1.x || h0.y !== h1.y) { moveFrom = oldMove; moveFromPhase = phase; moveChangeT = waveT; }
        phase = ph;
        // 耐久の段階: 名前の帯のあとから数える(アプリと同じ)
        holdUntil = Math.max(0, waveT) + (ph > 1 ? PHASE_BANNER_SECONDS : 0) + holdInPhase(sp, ph);
        if (ph > 1) {
          // 段階が変わっても弾を消さない(1.6.0)。竜王の弾は消す(アプリと同じ)
          if (!sp.keepBullets || isGiantLook(sp.look)) bullets = [];
          banner = PHASE_BANNER_SECONDS; abortDragon(dragon);
        }
      }
      // 耐久の段階: ボスに攻撃は効かない。時間がたったら、次の段階の始まりの HP まで減らす(最後の段階なら 0 = 倒した)
      const holding = holdInPhase(sp, phase) > 0;
      const floor = holding ? 0 : hpFloor(sp, phase);
      if (holding && waveT >= holdUntil) hp = hpAtStart(sp, phase + 1);
      if (banner > 0) banner -= dt;
      cooldown -= dt;
      if (!swipe && waveT >= 0 && cooldown <= 0) {
        cooldown = shotDef.interval;
        for (const v of shotDef.volley) shots.push({ x: px + v.dx, y: py - 10, vx: v.vx, damage: v.damage, vy: -600 });
      }
      let w = 0;
      for (let i = 0; i < shots.length; i++) {
        const s = shots[i]!;
        // 竜王の星喰い: 自機の弾は口へ吸い込まれて、食べられる(ボスに届かない)
        if (dragon.absorbing && dragonAbsorb(denv, s)) continue;
        s.x += s.vx * dt;
        s.y += s.vy * dt;
        if (s.y < -10 || s.x < -10 || s.x > W + 10) continue;
        if (hitMook(s)) continue;
        const dx = s.x - bx, dy = s.y - by;
        if (!dragon.absorbing && dx * dx + dy * dy < bossRadius ** 2) {
          // 耐久の段階・段階が変わった直後の名前の帯の間(1.6.3。アプリと同じ): 弾は消えるだけ
          if (holding || (!legacy162 && banner > 0 && !sp.damage)) continue;
          damage += s.damage;
          if (!sp.damage) hp = Math.max(floor, hp - s.damage);
          flash = 0.06; continue;
        }
        shots[w++] = s;
      }
      shots.length = w;
      if (flash > 0) flash -= dt;
      if (!sp.damage && hp <= 0) {
        defeats += 1;
        // 次の場面がある場合だけ、1UP(自動はその場で、拾う形はボスの位置から落とす)
        if (wi + 1 < specs.length) {
          if (sp.oneUp === 2) gainLife(); else if (sp.oneUp === 1) oneUpItem = { x: bx, y: by };
        }
        if (wi + 1 < specs.length) advanceWave(dt); else outcome = "cleared";
        return;
      }
      // ボスの体に触れたら、弾と同じくダメージ(作者がオンにしたときだけ)。ライフ制でも HP 制でも少しの間無敵(アプリの Simulation と同じ)
      if (sp.bodyHit && waveT >= 0 && !(invincible || tick < shieldUntil)) {
        const dx = px - bx, dy = py - by;
        const r = bossRadius + HIT_R;
        if (dx * dx + dy * dy < r * r) {
          lifeLeft -= 1;
          if (lifeLeft <= 0) { outcome = "hit"; return; }
          shieldUntil = tick + Math.round(LIFE_SHIELD_SECONDS / dt);
        }
      }
    }

    // 耐久: 倒せる雑魚がいるときだけ、自機が撃つ(雑魚にだけ当たる)
    if (!sp.boss && sp.breakable && sp.mooks !== undefined) {
      cooldown -= dt;
      if (!swipe && waveT >= 0 && cooldown <= 0) {
        cooldown = shotDef.interval;
        for (const v of shotDef.volley) shots.push({ x: px + v.dx, y: py - 10, vx: v.vx, damage: v.damage, vy: -600 });
      }
      let w = 0;
      for (let i = 0; i < shots.length; i++) {
        const s = shots[i]!;
        s.x += s.vx * dt;
        s.y += s.vy * dt;
        if (s.y < -10 || s.x < -10 || s.x > W + 10) continue;
        if (hitMook(s)) continue;
        shots[w++] = s;
      }
      shots.length = w;
      // 雑魚を全部倒したら次の場面へ(最後の場面ならクリア)。アプリと同じ
      if (sp.mooksClear && sp.emitters.every((m, idx) => !hasMook(m, false) || mookDestroyed(idx))) {
        if (wi + 1 < specs.length) advanceWave(dt); else outcome = "cleared";
        return;
      }
    }

    if (waveT >= 0) {
      // キャラクターのボスの大きさに合わせて、技の出る場所を広げる・縮める(撃ち終わったら戻す)
      try {
        if (sp.boss) setAnchorScale(charScale);
        // 竜王の自由な技は、いまの段階の姿で強さが変わる(アプリと同じ)
        if (sp.boss && sp.look === DRAGON_LOOK) setDragonLv(dragonForm());
        // 竜王の技は 1 つずつ。時間が来ている技のうち、いちばん長く待っているもの(next が小さい。同じなら前のもの)を出す(アプリと同じ)
        if (sp.boss && banner > 0) phaseReadyT = waveT;
        let dragonPick = -1;
        const sheepBoss = sp.look === SHEEP_LOOK;
        if (sp.boss && banner <= 0 && isGiantLook(sp.look) && dragon.stage === DStage.Idle) {
          sp.emitters.forEach((m, idx) => {
            if ((sheepBoss ? sheepMoveIndex(m.t) : dragonMoveIndex(m.t)) < 0 || mookDestroyed(idx) || !firesInPhase(m.ph, phase) || waitsForStart(m, waveT) || !(waveT >= next[idx]!)) return;
            if (dragonPick < 0 || next[idx]! < next[dragonPick]!) dragonPick = idx;
          });
        }
        sp.emitters.forEach((m, idx) => {
          if (mookDestroyed(idx)) return;
          if (m.cr !== undefined) return;   // 弾に載った発射台(1.7.0)は、下の fireRiders で撃つ
          if (sp.boss) {
            if (!firesInPhase(m.ph, phase) || banner > 0 || waitsForStart(m, waveT)) { next[idx] = waveT; return; }
            const dm = dragonMoveIndex(m.t), sm = sheepMoveIndex(m.t);
            if (dm >= 0 || sm >= 0) {
              // 竜王・羊王の技: 本体が動くので 1 つずつ。ほかの技の途中なら、終わるまで待つ(アプリと同じ)
              if (idx === dragonPick) {
                if (dm >= 0) dragonStart(dragon, dm, dragonForm()); else sheepStart(denv, sm, dragonForm());
                shotCount[idx]!++;
                next[idx] = waveT + Math.max(0.05, m.i);
              }
              return;
            }
            while (waveT >= next[idx]!) {
              // 撃つ・止めるをくり返す(1.6.0): 止める時間なら、次に撃ち始める時刻へ(アプリと同じ)
              const resume = burstResume(m, next[idx]!);
              if (resume !== null) { next[idx] = resume; continue; }
              const before = bullets.length;
              const q = m.p === 1 ? emitterPoint(idx) : { x: bx, y: by };
              fire(m, idx, m.t === "rain" ? 0 : q.x, q.y,
                sp.boss && sp.awaken !== undefined && phase >= sp.awaken, salt);
              // 弾の形(くの字・丸)を選んだ発射台は、出た弾の見た目を上書きする(当たる距離も見た目で決まる。アプリと同じ)
              if (m.sh) for (let j = before; j < bullets.length; j++) bullets[j]!.look = m.sh;
              shotCount[idx]!++;
              next[idx]! += Math.max(0.05, m.i);
            }
          } else {
            const end = Math.min(m.e, sp.limit);
            while (waveT >= next[idx]! && next[idx]! < end) {
              const resume = burstResume(m, next[idx]!);
              if (resume !== null) { next[idx] = resume; continue; }
              const before = bullets.length;
              const q = emitterPoint(idx);
              fire(m, idx, q.x, q.y, false, 0);   // 耐えきる場面は、これまでどおり salt を使わない
              if (m.sh) for (let j = before; j < bullets.length; j++) bullets[j]!.look = m.sh;
              shotCount[idx]!++;
              next[idx]! += Math.max(0.05, m.i);
            }
          }
        });
        fireRiders(sp, waveT, dt);
      } finally {
        // 途中で例外が出ても、次の計算に持ち越さない
        setAnchorScale(1);
        setDragonLv(0);
      }
    }

    if (isDragon() && waveT >= 0) {
      // 竜王は 60Hz(偶数ステップ)で進める。本体の当たり判定は、毎ステップ体に重ねる
      if (tick % 2 === 0) dragonFrame(denv);
      const b0 = dragonBase();
      const bpx = b0.x + dragon.boffX, bpy = b0.y + dragon.boffY;
      const bx2 = dragon.boffX === 0 && dragon.boffY === 0 ? b0.x : bpx, by2 = dragon.boffX === 0 && dragon.boffY === 0 ? b0.y : bpy;
      const sc = characterScaleOf(sp.size);
      for (const q of bullets) if (q.script === DRAGON_BODY) { q.x = bx2; q.y = by2 + 10 * sc; }
    } else if (sp.boss && sp.look === SHEEP_LOOK && waveT >= 0) {
      // 羊王も 60Hz(偶数ステップ)で進める。夢の時間・餅・独楽・本体の当たり判定は、毎ステップ合わせる(アプリの sheepStep)
      sheepStep(denv, tick, px - pxBefore, py - pyBefore);
    }

    let w = 0;
    let died = false;
    const born: Bullet[] = [];
    for (let i = 0; i < bullets.length; i++) {
      const b = bullets[i]!;
      // 逆再生の弾(1.5.4): 発射台へまっすぐ戻る(描いた軌道は逆にたどる)。戻り着いたら消える(アプリの Bullet.advance と同じ)
      let rvm: "alive" | null = null;
      if (b.rl !== undefined && b.rl > 0) {
        b.rl -= dt;
        if (b.rl <= 0) continue;
        b.age += dt;
        if (b.follow) {
          const f = b.follow;
          const p = pathPosition(f.pts, b.age * f.scale);
          b.x = f.ox + f.cs * p.x - f.sn * p.y;
          b.y = f.oy + f.sn * p.x + f.cs * p.y;
        } else { b.x += b.vx * dt; b.y += b.vy * dt; }
        rvm = "alive";
      }
      const dm2 = rvm ?? (b.script >= 60 ? stepSheepBullet(b, dt, px, py) : b.script >= 30 ? stepDragonBullet(b, dt) : null);
      if (dm2 === "gone") continue;
      if (dm2 === "alive" && (isDragonPersistent(b) || isSheepPersistent(b))) {
        if (growScale(b, dt)) continue;
        // 竜王の本体・竜巻・大火球: 当たっても消えない(アプリと同じ)
        if (b.script !== DRAGON_BODY && (b.x < -60 || b.x > W + 60 || b.y < -80 || b.y > H + 60)) continue;
        const ex = b.x - px, ey = b.y - py;
        // 柵を跳び越えている子羊は、当たらない
        if (ex * ex + ey * ey < hitDistanceSquared(b, legacyHit) && !lambInAir(b)) {
          if (dragonHit(b.script === DRAGON_TORNADO ? Math.trunc(b.homeLeft) : 0, false)) { died = true; break; }
        }
        bullets[w++] = b;
        continue;
      }
      const bm = dm2 ?? stepBossScript(b, dt, px, py) ?? stepPack3(b, dt) ?? stepPack4(b, dt, px, py);
      if (bm === "gone") continue;
      if (bm === "burst") {
        for (const c of (b.script === PROXIMITY_SCRIPT ? proximityChildren(b, b.bk) : branchChildren(b))) {
          if (w + born.length + (bullets.length - i - 1) >= MAX_BULLETS) break;
          born.push(b.script === PROXIMITY_SCRIPT ? inherit(b, c as Bullet, legacy162) : c as Bullet);
        }
        continue;
      }
      if (bm === "alive") {
        // 専用の弾の動き(上で進めた)
      } else if (b.script === BEAM_SCRIPT) {
        // チャージビーム: 動かない。ためて、撃って、消える。当たっても光線は消えない。なぎ払いは、撃っている間だけ首を振る
        b.age += dt;
        if (b.age >= (b.bc ?? BEAM_CHARGE) + (b.homeLeft > 0 ? b.homeLeft : BEAM_FIRE)) continue;
        if (growScale(b, dt)) continue;
        if ((b.u0 ?? 0) > 0 && b.age < (b.u0 ?? 0)) lockBeam(b, px, py);
        if (b.turn !== 0 && b.age >= (b.bc ?? BEAM_CHARGE)) {
          const na = Math.atan2(b.vy, b.vx) + b.turn * dt;
          b.vx = Math.cos(na); b.vy = Math.sin(na);
        }
        // スライドレーザー(パック4): 撃っている間、横に動く(gravity が横の速さ。アプリと同じ)
        if (b.gravity && b.age >= (b.bc ?? BEAM_CHARGE)) b.x += b.gravity * dt;
        if (beamHits(b, px, py) && !(invincible || tick < shieldUntil)) {
          b.bounces = 0;
          lifeLeft -= 1;
          if (lifeLeft <= 0) { outcome = "hit"; died = true; break; }
          if (lifeMode === "lives") shieldUntil = tick + Math.round(LIFE_SHIELD_SECONDS / dt);
        }
        bullets[w++] = b;
        continue;
      }
      if (bm !== "alive" && b.script === BLAST_SCRIPT) {
        // 爆風: 動かない。予告(fuse 秒)のあと、少しの間だけ当たって消える。当たっても消えない(1回だけ)
        b.age += dt;
        if (b.age >= (b.fuse ?? 0) + BLAST_ACTIVE) continue;
        if (growScale(b, dt)) continue;
        if (blastHits(b, px, py) && !(invincible || tick < shieldUntil)) {
          b.bounces = 0;
          lifeLeft -= 1;
          if (lifeLeft <= 0) { outcome = "hit"; died = true; break; }
          if (lifeMode === "lives") shieldUntil = tick + Math.round(LIFE_SHIELD_SECONDS / dt);
        }
        bullets[w++] = b;
        continue;
      }
      if (bm === "alive") {
        // 専用の弾の動き(上で進めた)
      } else if (b.script === FEATHER_SCRIPT) {
        // 羽: 減速して止まり、そのあと左右に揺れながら、だんだん速く落ちる
        b.age += dt;
        if (b.age < FEATHER_DECEL_SECONDS) { b.vx *= FEATHER_DECAY; b.vy *= FEATHER_DECAY; }
        else {
          if ((b.u0 ?? 0) === 0) { b.u0 = 1; b.vx = 0; b.vy = 12; }
          b.vy = Math.min(b.vy + 180 * dt, b.maxSpeed);
          b.vx = Math.sin((b.age * 60 + (b.fuse ?? 0)) * 0.07) * 54;
        }
        b.x += b.vx * dt; b.y += b.vy * dt;
      } else if (b.script === SHARD_SCRIPT) {
        // 破片: 光輪から輪の形に広がり、回って、時間が来た順に自機へ突進する
        b.age += dt;
        if (b.age >= b.homeLeft) {
          const a = Math.atan2(py - b.y, px - b.x);
          b.vx = Math.cos(a) * (b.u3 ?? 0); b.vy = Math.sin(a) * (b.u3 ?? 0);
          b.script = 0; b.turn = 0; b.homeLeft = 0; b.maxSpeed = 0;
        } else {
          const q = 1 - Math.min(1, b.age / 0.4);
          const e = 1 - q * q * q;
          const ang = (b.u2 ?? 0) + b.turn * Math.max(0, b.age - 0.4);
          b.x = (b.u0 ?? 0) + Math.cos(ang) * b.maxSpeed * e;
          b.y = (b.u1 ?? 0) + Math.sin(ang) * b.maxSpeed * e * 0.8;
        }
      } else if (b.script === FOLD_SCRIPT) {
        // 御札: 決まった時間で直角に折れる(覚醒すると、もう一度逆に折れてジグザグになる)
        b.age += dt;
        if (b.homeLeft === 0 && b.age >= (b.u0 ?? 0)) {
          const sp = Math.sqrt(b.vx * b.vx + b.vy * b.vy) * (b.u3 ?? 1);
          const na = Math.atan2(b.vy, b.vx) + (b.u1 ?? 0);
          b.vx = Math.cos(na) * sp; b.vy = Math.sin(na) * sp;
          b.homeLeft = 1;
        } else if (b.homeLeft === 1 && (b.u2 ?? 0) > 0 && b.age >= (b.u2 ?? 0)) {
          const sp = Math.sqrt(b.vx * b.vx + b.vy * b.vy);
          const na = Math.atan2(b.vy, b.vx) - (b.u1 ?? 0);
          b.vx = Math.cos(na) * sp; b.vy = Math.sin(na) * sp;
          b.homeLeft = 2;
        }
        b.x += b.vx * dt; b.y += b.vy * dt;
      } else if (b.script === SWAY_SCRIPT) {
        // 揺れる弾: 横に揺れながら、まっすぐ落ちる
        b.age += dt;
        const sw = (b.u0 ?? 0) + b.age * 60 * (b.u1 ?? 0);
        if (b.u3 === 1) b.vy = Math.cos(sw) * (b.u2 ?? 0);
        else if (b.u3 === 2) b.vx = Math.cos(sw) * (b.u2 ?? 0);
        else b.vx = Math.sin(sw) * (b.u2 ?? 0);
        b.x += b.vx * dt; b.y += b.vy * dt;
      } else if (b.script === RING_SCRIPT) {
        // 閉じてくる輪: 中心へ向かって縮む(回る輪もある)。中心に着いたら消える
        b.age += dt;
        if (b.age >= (b.fuse ?? 0)) continue;
        const rad = RING_START_RADIUS - (b.u3 ?? 0) * b.age;
        const ang = (b.u2 ?? 0) + b.turn * b.age;
        b.x = (b.u0 ?? 0) + Math.cos(ang) * rad;
        b.y = (b.u1 ?? 0) + Math.sin(ang) * rad;
      } else if (b.script === MINE_SCRIPT) {
        // 地雷: 決まった時間だけ進んで止まり、時間が来たら爆風と弾の輪になって消える
        b.age += dt;
        if (b.age >= (b.fuse ?? 0)) {
          const speed = Math.sqrt(b.vx * b.vx + b.vy * b.vy);
          const base = Math.atan2(b.vy, b.vx);
          const frags: Bullet[] = [{ x: b.x, y: b.y, vx: 0, vy: 0, color: b.color, turn: 0, homeLeft: 0, accel: 0, maxSpeed: 0, bounces: 1, script: BLAST_SCRIPT, age: 0, radius: MINE_BLAST_RADIUS, fuse: 0 }];
          const nRing = b.bk ?? MINE_RING;
          for (let j = 0; j < nRing; j++) {
            const a = base + (j * 2 * Math.PI) / nRing;
            frags.push(inherit(b, { x: b.x, y: b.y, vx: Math.cos(a) * speed, vy: Math.sin(a) * speed, color: b.color, turn: 0, homeLeft: 0, accel: 0, maxSpeed: 0, bounces: 0, script: 0, age: 0 }, legacy162));
          }
          const room = Math.max(0, MAX_BULLETS - (w + born.length + (bullets.length - i - 1)));
          for (const f of frags.slice(0, room)) born.push(f);
          continue;
        }
        if (b.age < b.homeLeft) { b.x += b.vx * dt; b.y += b.vy * dt; }
      } else if (b.script === WEAVE_SCRIPT || b.script === ZIGZAG_SCRIPT) {
        const speed = Math.sqrt(b.vx * b.vx + b.vy * b.vy);
        if (b.script === WEAVE_SCRIPT) {
          // 蛇行: なめらかに曲がり続け、決まった時間ごとに曲がる向きを逆にする
          if (b.homeLeft <= 0) { b.turn = -b.turn; b.homeLeft += b.fuse ?? 0; }
          const na = Math.atan2(b.vy, b.vx) + b.turn * dt;
          b.vx = Math.cos(na) * speed; b.vy = Math.sin(na) * speed;
          b.homeLeft -= dt;
        } else {
          // ジグザグ: 決まった時間ごとに、カクッと向きを折る(次は逆に)
          b.homeLeft -= dt;
          if (b.homeLeft <= 0) {
            const na = Math.atan2(b.vy, b.vx) + b.turn;
            b.vx = Math.cos(na) * speed; b.vy = Math.sin(na) * speed;
            b.turn = -b.turn;
            b.homeLeft += b.fuse ?? 0;
          }
        }
        b.x += b.vx * dt; b.y += b.vy * dt;
        wallBounce(b);
      } else if (b.script === BOOMERANG_SCRIPT) {
        // ブーメラン: 決まった時間だけ、同じ速さのまま向きを回して、弧を描いて戻ってくる
        if (b.homeLeft > 0) {
          const na = Math.atan2(b.vy, b.vx) + b.turn * dt;
          const speed = Math.sqrt(b.vx * b.vx + b.vy * b.vy);
          b.vx = Math.cos(na) * speed;
          b.vy = Math.sin(na) * speed;
          b.homeLeft -= dt;
        }
        b.x += b.vx * dt; b.y += b.vy * dt;
        wallBounce(b);
      } else if (b.follow) {
        // 描いた軌道の上を、時間に沿って進む
        const f = b.follow;
        b.age += dt;
        const p = pathPosition(f.pts, b.age * f.scale);
        b.x = f.ox + f.cs * p.x - f.sn * p.y;
        b.y = f.oy + f.sn * p.x + f.cs * p.y;
      } else {
      let frozen = false;
      if (b.script !== 0) {
        b.age += dt;
        if (b.script === 1) {
          if (b.age >= STOPGO_MOVE + STOPGO_HOLD) {
            const speed = Math.sqrt(b.vx * b.vx + b.vy * b.vy) * STOPGO_BOOST;
            const a = Math.atan2(py - b.y, px - b.x);
            b.vx = Math.cos(a) * speed; b.vy = Math.sin(a) * speed;
            b.script = 0;
          } else if (b.age >= STOPGO_MOVE) frozen = true;
        } else if (b.script === 2) {
          if (b.age >= SPLIT_AFTER) {
            const speed = Math.sqrt(b.vx * b.vx + b.vy * b.vy) * SPLIT_SPEED;
            const base = Math.atan2(b.vy, b.vx);
            const nSplit = b.bk ?? SPLIT_COUNT;
            for (let j = 0; j < nSplit; j++) {
              if (w + born.length + (bullets.length - i - 1) >= MAX_BULLETS) break;
              const a = base + (j * 2 * Math.PI) / nSplit;
              born.push(inherit(b, { x: b.x, y: b.y, vx: Math.cos(a) * speed, vy: Math.sin(a) * speed, color: b.color, turn: 0, homeLeft: 0, accel: 0, maxSpeed: 0, bounces: 0, script: 0, age: 0 }, legacy162));
            }
            continue;
          }
        } else if (b.script === 3) {
          if (b.age >= TIMED_HOLD) b.script = 0; else frozen = true;
        }   // 巨大弾など、時間で動きが変わらない印は、ここでは何もしない
      }
      if (b.homeLeft > 0) {
        const want = Math.atan2(py - b.y, px - b.x);
        const cur = Math.atan2(b.vy, b.vx);
        let diff = want - cur;
        while (diff > Math.PI) diff -= 2 * Math.PI;
        while (diff < -Math.PI) diff += 2 * Math.PI;
        const maxTurn = b.turn * dt;
        const na = cur + Math.min(maxTurn, Math.max(-maxTurn, diff));
        const speed = Math.sqrt(b.vx * b.vx + b.vy * b.vy);
        b.vx = Math.cos(na) * speed;
        b.vy = Math.sin(na) * speed;
        b.homeLeft -= dt;
      }
      if (b.accel !== 0) {
        const speed = Math.sqrt(b.vx * b.vx + b.vy * b.vy);
        if (speed < b.maxSpeed) {
          const g = Math.min(1 + b.accel * dt, b.maxSpeed / speed);
          b.vx *= g; b.vy *= g;
        }
      }
      if (b.gravity) b.vy += b.gravity * dt;
      if (b.grow) b.radius = Math.min(b.growMax ?? 0, (b.radius ?? 0) + b.grow * dt);
      if (!frozen) { b.x += b.vx * dt; b.y += b.vy * dt; }
      wallBounce(b);
      }
      if (growScale(b, dt)) continue;
      if (isDormant(b)) { bullets[w++] = b; continue; }
      // 竜王の自由な技の弾は、画面の外で待つ・曲がって入ってくる間は消さない(アプリと同じ)
      const cull = offscreenMargin(b);
      if (b.script !== RING_SCRIPT && (b.x < -cull || b.x > W + cull || b.y < -cull || b.y > H + cull)) continue;
      // 昼の弾・夜の弾(羊王の「正夢・逆夢」): いまの時間と違う色は、当たらない(かすりにも数えない)
      if (b.script === SHEEP_POL && Math.trunc(b.u0 ?? 0) !== dragon.sheep.phase) { bullets[w++] = b; continue; }
      const dx = b.x - px, dy = b.y - py;
      if (b.hl) {
        // 回復の弾(1.6.0): 触れたら消えて回復する(最初の数まで)。かすりには数えない(アプリと同じ)
        if (dx * dx + dy * dy < hitDistanceSquared(b, legacyHit)) { lifeLeft = Math.min(lifeLeft + 1, Math.max(lifeMax, lifeLeft)); continue; }
        bullets[w++] = b;
        continue;
      }
      if (dx * dx + dy * dy < hitDistanceSquared(b, legacyHit)) {
        if (invincible || tick < shieldUntil) continue;
        lifeLeft -= 1;
        if (lifeLeft <= 0) { outcome = "hit"; died = true; break; }   // その場で終了(弾の並びはそのまま)
        if (lifeMode === "lives") shieldUntil = tick + Math.round(LIFE_SHIELD_SECONDS / dt);
        continue;   // 当たった弾は消える
      }
      if (countsGrazes && !b.grazed && dx * dx + dy * dy < grazeDistanceSquared(b, legacyHit)) {
        b.grazed = true;
        grazeCount += 1;
        grazedThisStep.push(b);
      }
      bullets[w++] = b;
    }
    if (died) return;
    bullets.length = w;
    for (const nb of born) bullets.push(nb);
    // 竜王の範囲攻撃
    if (dragon.zones.length > 0) {
      for (const z of dragon.zones) if (zoneHits(z, px, py) && dragonHit(z.bind, z.kill)) return;
    }
    // 羊王の、のびた餅
    if (dragon.sheep.pairs.length > 0 && strandHits(denv) && dragonHit(0, false)) return;
    observe?.(tick, bullets, { x: px, y: py });
    if (waveT >= sp.limit) {
      if (wi + 1 < specs.length) {
        // 連戦の途中: ボスの場面は、時間切れで失敗。生き残る場面は、クリアして次へ
        if ((sp.boss && !sp.damage) || sp.mooksClear) outcome = "timeUp"; else advanceWave(dt);
      } else {
        outcome = (sp.boss && !sp.damage) || sp.mooksClear ? "timeUp" : "cleared";
      }
    }
  };

  const result = (): SimResult => {
    const h = new Fnv();
    const f64 = new Float64Array(1), u32 = new Uint32Array(f64.buffer);
    for (const b of bullets) {
      for (const q of [b.x, b.y]) {
        f64[0] = q;
        // リトルエンディアン: 下位32bit → 上位32bit の順に1バイトずつ
        for (const word of [u32[0]!, u32[1]!]) for (let s = 0; s < 32; s += 8) h.addByte((word >>> s) & 0xff);
      }
    }
    const c = new Fnv();
    for (const b of bullets) for (const q of [b.x, b.y]) c.addInt32(Math.round(q * 1000));
    return { outcome, tick, hp, damage, lifeLeft, wave: wi, defeats, bulletCount: bullets.length, bulletHash: h.value, bulletHashCoarse: c.value };
  };

  // --- スワイプ弾幕用(仕様書 3.2 章)。本編では使わない
  /** 自機を置く(画面の端から 6px の内側に収める) */
  const place = (x: number, y: number) => { px = clamp(x, 6, W - 6); py = clamp(y, 6, H - 6); };
  /** 弾も時間も止めたまま、自機だけ動かす(クリップの「GO」の間) */
  const nudgePlayer = (dx: number, dy: number) => place(px + dx * MOVE_UNIT, py + dy * MOVE_UNIT);
  /** 次の steps ステップの間、被弾しない(バリア) */
  const giveShield = (steps: number) => { shieldUntil = Math.max(shieldUntil, tick + steps + 1); };
  const clearBullets = () => { bullets = []; };
  /** 自機を動かさず、無敵で、かすりも数えずに target ステップ目まで進める */
  const fastForward = (target: number) => {
    const was = [invincible, countsGrazes] as const;
    invincible = true; countsGrazes = false;
    while (outcome === "playing" && tick < target) step(0, 0);
    invincible = was[0]; countsGrazes = was[1];
  };

  /** 状態を丸ごと控える/戻す(ボットが先読みするため)。控えは入れ替わらない値のコピー */
  type Snap = { wi: number; lifeLeft: number; hp: number; damage: number; defeats: number; next: number[]; shotCount: number[]; mookHP: number[]; bullets: Bullet[]; shots: Shot[]; tick: number; t: number; waveStart: number; px: number; py: number; phase: number; banner: number; flash: number; cooldown: number; shieldUntil: number; outcome: Outcome; grazeCount: number; rng: number; dragon: ReturnType<typeof newDragon>; moveFrom: number | null; moveChangeT: number; holdUntil: number; bossChaseDX: number; moveFromPhase: number; phaseReadyT: number };
  const snapshot = (): Snap => ({ wi, lifeLeft, hp, damage, defeats, next: [...next], shotCount: [...shotCount], mookHP: [...mookHP], bullets: bullets.map((b) => ({ ...b })), shots: shots.map((x) => ({ ...x })), tick, t, waveStart, px, py, phase, banner, flash, cooldown, shieldUntil, outcome, grazeCount, rng: rng.state, dragon: cloneDragon(dragon), moveFrom, moveChangeT, holdUntil, bossChaseDX, moveFromPhase, phaseReadyT });
  const restore = (c: Snap) => {
    wi = c.wi; lifeLeft = c.lifeLeft; hp = c.hp; damage = c.damage; defeats = c.defeats; next = [...c.next]; shotCount = [...c.shotCount]; mookHP = [...c.mookHP];
    bullets = c.bullets.map((b) => ({ ...b })); shots = c.shots.map((x) => ({ ...x }));
    tick = c.tick; t = c.t; waveStart = c.waveStart; px = c.px; py = c.py; phase = c.phase; banner = c.banner; flash = c.flash; cooldown = c.cooldown;
    shieldUntil = c.shieldUntil; outcome = c.outcome; grazeCount = c.grazeCount; rng.state = c.rng; grazedThisStep = []; dragon = cloneDragon(c.dragon); moveFrom = c.moveFrom; moveChangeT = c.moveChangeT; holdUntil = c.holdUntil; bossChaseDX = c.bossChaseDX; moveFromPhase = c.moveFromPhase; phaseReadyT = c.phaseReadyT;
  };

  return {
    snapshot, restore, step, result, place, nudgePlayer, giveShield, clearBullets, fastForward,
    get tick() { return tick; },
    get outcome() { return outcome; },
    get bullets(): readonly Bullet[] { return bullets; },
    get player() { return { x: px, y: py }; },
    get grazeCount() { return grazeCount; },
    get grazedThisStep(): readonly Bullet[] { return grazedThisStep; },
    setInvincible(v: boolean) { invincible = v; },
    setCountsGrazes(v: boolean) { countsGrazes = v; },
    get isIntermission() { return wi > 0 && t - waveStart < 0; },
    get waveLimitTicks() { return (timeLimitSec(stage.mode, stage.durationSec) + 3) * 120 + 144; },
  };
}

export function simulate(stage: SimStage, moves: ArrayLike<number>, moveCount: number, shotType: ShotType = "standard", observe?: StepObserver, month = 0, legacyHit = false, legacy162 = false): SimResult {
  const sim = createSim(stage, shotType, observe, { month, legacyHit, legacy162 });
  const limit = sim.waveLimitTicks;
  while (sim.outcome === "playing" && sim.tick < limit) {
    const k = sim.tick;
    sim.step(k < moveCount ? moves[k * 2]! : 0, k < moveCount ? moves[k * 2 + 1]! : 0);
  }
  return sim.result();
}

/**
 * 送られてきた操作記録を確かめる。いまの当たり判定でクリアになればそれを、ならなければ 1.6.1 までの当たり判定でも試す
 * (アプリの更新は人によって時期が違うので、どちらの版で遊んだ記録も受け付ける)。大きさを変えた弾がないステージは1回だけ
 */
export function simulateReplay(stage: SimStage, moves: ArrayLike<number>, moveCount: number, shotType: ShotType = "standard", month = 0): SimResult {
  const now = simulate(stage, moves, moveCount, shotType, undefined, month);
  if (now.outcome === "cleared") return now;
  // 1.6.2 までのアプリ(はじけた弾が大きさを引き継がない・段階の名前の帯の間もボスに攻撃が効く)
  if (changedIn163(stage)) {
    const v162 = simulate(stage, moves, moveCount, shotType, undefined, month, false, true);
    if (v162.outcome === "cleared") return v162;
  }
  if (!usesScaledBullets(stage)) return now;
  // 1.6.1 までのアプリ(大きさを変えた弾の当たり判定も違う)
  const old = simulate(stage, moves, moveCount, shotType, undefined, month, true, true);
  return old.outcome === "cleared" ? old : now;
}

/** 1.6.3 で計算が変わったステージか: 大きさを変えた弾がはじける・段階が2つ以上のボス(ダメージ勝負は除く)。古いアプリの記録は、1.6.2 までの計算でも確かめる */
export function changedIn163(stage: SimStage): boolean {
  return specsOf(stage).some((sp) => (sp.boss && !sp.damage && sp.phases > 1)
    || sp.emitters.some((m) => ((m.sz !== undefined && m.sz !== 100) || m.gz !== undefined) && (BURST_SIZE_PATTERNS as readonly string[]).includes(m.t)));
}
/** はじけて弾を出すパターン(はじけた弾が大きさを引き継ぐようになったもの)。発射台の設定で決められる BURST_PATTERNS と同じ */
const BURST_SIZE_PATTERNS = ["split", "shatterRing", "splitCurtain", "mine", "proximity"] as const;

/** 月の番号(UTC の 西暦×12 + 月-1)。アプリの Simulation.month(of:) と同じ */
export function monthOf(ms: number): number {
  const d = new Date(ms);
  return d.getUTCFullYear() * 12 + d.getUTCMonth();
}

/** ランダムの狙い方(aim === 2)の発射台があるか(あれば、記録の再生に遊んだ月が要る) */
export function usesMonth(stage: SimStage): boolean {
  return specsOf(stage).some((sp) => sp.emitters.some((m) => m.aim === 2));
}

/**
 * アプリから届いた「遊んだ月」を確かめる。ランダムの発射台がないステージは 0(月は関係しない)。
 * 届いた月が now から数えて allowBack か月前〜今月の範囲になければ null(並びの選り好みを防ぐ)
 */
export function playedMonth(stage: SimStage, raw: unknown, now: number, allowBack: number): number | null {
  if (!usesMonth(stage)) return 0;
  const cur = monthOf(now);
  if (typeof raw !== "number" || !Number.isInteger(raw) || raw > cur || raw < cur - allowBack) return null;
  return raw;
}

/** 月が変わった直後に、先月の並びを受け付ける時間(6 時間。月をまたいで遊んでいた人のため) */
export const MONTH_GRACE_MS = 6 * 3600_000;

/**
 * playedMonth の厳しい版。今月か、月が変わってから graceMs のあいだだけ先月を受け付ける。
 * 先月を 1 か月じゅう受け付けると、端末の時計を戻して、やさしいほうの並びを選べてしまうため
 */
export function recentMonth(stage: SimStage, raw: unknown, now: number, graceMs = MONTH_GRACE_MS): number | null {
  if (!usesMonth(stage)) return 0;
  const cur = monthOf(now);
  if (typeof raw !== "number" || !Number.isInteger(raw)) return null;
  if (raw === cur) return raw;
  if (raw === cur - 1 && monthOf(now - graceMs) === cur - 1) return raw;
  return null;
}

/** アプリが送ってくる操作記録(Base64 → [先頭1バイト: 0=そのまま/1=圧縮] → (回数, dx, dy) の繰り返し)を、1ステップずつの [dx, dy, ...] に戻す */
export function decodeReplay(encoded: string, maxSteps: number): { moves: Int8Array; steps: number } | null {
  let data: Buffer;
  try { data = Buffer.from(encoded, "base64"); } catch { return null; }
  if (data.length < 4) return null;
  const flag = data[0];
  let rle: Buffer;
  try {
    if (flag === 1) rle = inflateRawSync(data.subarray(1), { maxOutputLength: maxSteps * 3 + 3 });
    else if (flag === 0) rle = data.subarray(1);
    else return null;
  } catch { return null; }
  if (rle.length % 3 !== 0) return null;
  const out = new Int8Array(maxSteps * 2);
  let steps = 0;
  for (let i = 0; i < rle.length; i += 3) {
    const n = rle[i]!;
    if (n === 0) return null;
    const dx = (rle[i + 1]! << 24) >> 24, dy = (rle[i + 2]! << 24) >> 24;
    if (steps + n > maxSteps) return null;
    for (let k = 0; k < n; k++) { out[steps * 2] = dx; out[steps * 2 + 1] = dy; steps++; }
  }
  return { moves: out, steps };
}
