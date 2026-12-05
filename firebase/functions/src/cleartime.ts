/**
 * クリアタイムの比べ方(1/100 秒)。アプリの ClearTime(DanmakuCore/Sources/DanmakuCore/TiedRanks.swift)と同じ計算。
 * 記録はステップ数(1/120 秒)で、開始前の「よーい」(1.2 秒 = 144 ステップ)の分も入っている。
 * 表示は 1/100 秒なので、見た目が同じタイムは同じ順位にする。
 */
export const READY_STEPS = 144;

/** 1/100 秒の数(四捨五入。整数だけで計算) */
export function clearCentis(ticks: number): number {
  const k = Math.max(0, ticks - READY_STEPS);
  return Math.floor((k * 100 + 60) / 120);
}

/** この記録と同じ表示になる、いちばん速いステップ数。これより小さい記録だけが「上」 */
export function firstTickOfSameTime(ticks: number): number {
  const c = clearCentis(ticks);
  if (c === 0) return 0;
  return Math.ceil((120 * c - 60) / 100) + READY_STEPS;
}
