import { createSim, mulberry, type SimStage } from "./fullsim.js";
import { generateStage, GEN_MAX_HARD } from "./swipegen.js";
import type { Emitter, Pattern } from "./validate.js";

/**
 * ランク戦(リアルタイム対戦)のステージと、勝ち負けの決め方。アプリの RankedStage の移植。
 * 種から、だんだん激しくなる 180 秒の耐久を作る(15 秒の区切り 12 個に、スワイプ弾幕のランダム生成を難しくしながら並べる)。
 * 計算の順番を変えない(アプリと 1 ビットも違わないこと)。
 */
export const RANKED_SEGMENT_SEC = 15;
export const RANKED_SEGMENTS = 12;
export const RANKED_DURATION = RANKED_SEGMENT_SEC * RANKED_SEGMENTS;

export const rankedHard = (k: number): number => Math.min(GEN_MAX_HARD, 300 + k * 63);
export const rankedSegmentSeed = (seed: number, k: number): number => ((seed >>> 0) + Math.imul(k, 0x9e3779b1)) >>> 0;

// ---- ボスの乱入(アプリの RankedStage.invasions と同じ計算・同じ並び) ----
export const INVASION_SEGMENTS = [4, 8];
export const INVASION_SHOT_DELAY = 1.5;
export const INVASION_SHOT_END = 9;
export const INVASION_RESUME = 9.5;
/** [技, 間隔, 数, 速さ, r]。ボスごと(堕天使・九尾の巫女・雪の女王・死神・深海の魔女・機神・金魚姫) */
export const INVASION_MOVES: readonly (readonly (readonly [Pattern, number, number, number, number])[])[] = [
  [["angelTwin", 0.1, 4, 2.3, 10], ["angelFeather", 0.5, 7, 3.8, 0]],
  [["kitsuneBarrier", 0.65, 12, 2.0, 0], ["kitsuneSunshower", 0.05, 8, 2.2, 0], ["kitsuneTorii", 0.45, 22, 1.4, 60]],
  [["iceCage", 0.85, 6, 2.0, 0], ["iceIcicles", 0.85, 6, 1.0, 0], ["iceMirror", 0.35, 5, 3.0, 0]],
  [["reaperRiver", 0.15, 5, 2.4, 0]],
  [["witchBubbles", 0.75, 4, 1.2, 0], ["witchTentacles", 0.05, 8, 2.0, 0], ["witchMaelstrom", 0.05, 5, 1.9, 0]],
  [["mechGatling", 0.05, 2, 3.4, 0], ["mechGrid", 0.4, 6, 2.4, 0], ["mechOverload", 0.3, 24, 1.2, 0]],
  [["hireYoyo", 1.2, 6, 2.2, 0], ["hireHanabi", 0.6, 1, 4.0, 0], ["hireRipple", 0.5, 14, 1.5, 0]],
];

export function rankedInvasions(seed: number): Emitter[] {
  const rng = mulberry(((seed >>> 0) ^ 0x1b0b55ed) >>> 0);
  const pick = (n: number): number => Math.min(n - 1, Math.floor(rng() * n));
  const n = INVASION_MOVES.length;
  const first = pick(n);
  const second = (first + 1 + pick(n - 1)) % n;
  return [first, second].map((b, j) => {
    const moves = INVASION_MOVES[b]!;
    const [t, i, c, v, r] = moves[pick(moves.length)]!;
    const start = INVASION_SEGMENTS[j]! * RANKED_SEGMENT_SEC;
    return { t, x: 0.5, y: 0.2, s: start + INVASION_SHOT_DELAY, e: start + INVASION_SHOT_END, i, c, v, r, k: 0, ph: 0, aim: 1 } as Emitter;
  });
}

/** ステージの作り方の版。2 = 乱入なし(1.5.2 まで)、3 = ボスの乱入あり(1.5.3 から)、4 = 「四隅から」を弱めた(1.6.0 から)。サーバーは全部を計算できる */
export type RankedVersion = 2 | 3 | 4;
export function rankedStage(seed: number, version: RankedVersion = 4): SimStage {
  const invaded = version >= 3;
  const emitters: Emitter[] = [];
  for (let k = 0; k < RANKED_SEGMENTS; k++) {
    const part = generateStage(rankedSegmentSeed(seed, k), rankedHard(k), version >= 4 ? 2 : 1);
    const start = k * RANKED_SEGMENT_SEC;
    // 自機狙いをやめて、固定の向きに撃つ(二人とも同じ弾をよける。アプリの RankedStage と同じ)
    // 乱入の間は、ふだんの弾幕を休む
    const from = invaded && INVASION_SEGMENTS.includes(k) ? start + INVASION_RESUME : 0;
    for (const e of part.emitters) emitters.push({ ...e, s: Math.max(e.s + start, from), e: start + RANKED_SEGMENT_SEC, aim: 1 } as Emitter);
  }
  if (invaded) emitters.push(...rankedInvasions(seed));
  return { mode: "survive", durationSec: RANKED_DURATION, emitters, lifeMode: "lives", lifeCount: 1 };
}

export interface RankedScore {
  ticks: number;
  grazes: number;
  /** 当たる前に記録が尽きた(相手が先に落ちて勝ちで止めた・降参した)。ボットの相手には使わない */
  stopped?: boolean;
}

/** 操作の記録([dx, dy, ...])から結果を計算する。記録が尽きたら、その場で落ちたものとする */
export function rankedScore(seed: number, moves: ArrayLike<number>, moveCount: number, version: RankedVersion = 4): RankedScore {
  const sim = createSim(rankedStage(seed, version), "standard");
  const limit = (RANKED_DURATION + 3) * 120 + 144;
  while (sim.outcome === "playing" && sim.tick < limit) {
    const k = sim.tick;
    if (k >= moveCount) break;
    sim.step(moves[k * 2]!, moves[k * 2 + 1]!);
  }
  return { ticks: sim.tick, grazes: sim.grazeCount, ...(sim.outcome === "playing" && sim.tick < RANKED_DURATION * 120 ? { stopped: true } : {}) };
}

/** 1 = a の勝ち、-1 = b の勝ち、0 = 引き分け */
export function rankedCompare(a: RankedScore, b: RankedScore): number {
  if (a.ticks !== b.ticks) return a.ticks > b.ticks ? 1 : -1;
  if (a.grazes !== b.grazes) return a.grazes > b.grazes ? 1 : -1;
  return 0;
}

// ---- レート(Elo 方式) ----
export const RATING_START = 1000;
/** 最初の 10 戦は大きく動かす */
export const ratingK = (games: number): number => (games < 10 ? 48 : 32);
/** 勝ち = 1、引き分け = 0.5、負け = 0。ボット相手は増減を半分にする。整数に丸める */
export function ratingDelta(mine: number, theirs: number, result: 1 | 0.5 | 0, games: number, vsBot: boolean): number {
  const expected = 1 / (1 + Math.pow(10, (theirs - mine) / 400));
  const d = ratingK(games) * (result - expected) * (vsBot ? 0.5 : 1);
  return Math.round(d);
}

/** レートの帯から、ランクを決める */
export const RANKS = ["bronze", "silver", "gold", "platinum", "diamond", "master"] as const;
export type Rank = (typeof RANKS)[number];
export function rankOf(rating: number): Rank {
  if (rating >= 1600) return "master";
  if (rating >= 1450) return "diamond";
  if (rating >= 1300) return "platinum";
  if (rating >= 1150) return "gold";
  if (rating >= 1000) return "silver";
  return "bronze";
}
