/**
 * 羊王(bossLook 15)だけの状態。アプリの DanmakuCore/Sheep.swift の SheepState と同じ(見た目だけのものは持たない)。
 * dragon.ts(DragonState の中に持つ)と sheep.ts の両方から使うので、別のファイルに分けてある。
 */
export interface SheepPair {
  id: number; up: boolean; stage: number; i: number;
  hlx: number; hly: number; hrx: number; hry: number;
  d: number; tx: number; ty: number; tilt: number; sink: number; sp: number; lmax: number; fly: number;
  ax: number; ay: number; bx: number; by: number; avx: number; avy: number; bvx: number; bvy: number;
  a: number; len: number;
}
export interface SheepTop { x: number; y: number; vx: number; vy: number; r: number; life: number; dead: boolean }
export interface SheepSlip { f: number; lane: number }
export interface SheepDawn { th: number; al: number; pivX: number; pivY: number; ph0: number }
export interface SheepState {
  /** 昼(0)か夜(1)か */
  phase: number; flipIn: number;
  dreaming: boolean; dreamBank: number; dreamStep: number; dreamAcc: number; dreamFrames: number;
  bscale: number;
  pairs: SheepPair[]; nextPairID: number;
  tops: SheepTop[];
  slips: SheepSlip[] | null;
  rainLeft: number; rainGap: number; rainWait: number;
  dawn: SheepDawn | null;
  /** 技の進み(アプリの DragonState の c0〜c3・d0〜d6 と同じ使い方) */
  c0: number; c1: number; c2: number; c3: number;
  d0: number; d1: number; d2: number; d3: number; d4: number; d5: number; d6: number;
}
export const newSheep = (): SheepState => ({
  phase: 0, flipIn: 0, dreaming: false, dreamBank: 0, dreamStep: 0, dreamAcc: 0, dreamFrames: 0, bscale: 1,
  pairs: [], nextPairID: 1, tops: [], slips: null, rainLeft: 0, rainGap: 1, rainWait: 0, dawn: null,
  c0: 0, c1: 0, c2: 0, c3: 0, d0: 0, d1: 0, d2: 0, d3: 0, d4: 0, d5: 0, d6: 0,
});
export const cloneSheep = (s: SheepState): SheepState => ({
  ...s, pairs: s.pairs.map((p) => ({ ...p })), tops: s.tops.map((t) => ({ ...t })),
  slips: s.slips ? s.slips.map((q) => ({ ...q })) : null, dawn: s.dawn ? { ...s.dawn } : null,
});
