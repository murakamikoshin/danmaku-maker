import { describe, expect, it } from "vitest";
import { BULLET_BODY_R, grazeDistanceSquared, hitDistanceSquared, lookHitDistance } from "../src/fullsim.js";

// アプリの SpecialBulletLookTests と同じ値(ボス専用の弾の当たる半径)
const base = { x: 0, y: 0, vx: 0, vy: 0, color: 0, turn: 0, homeLeft: 0, accel: 0, maxSpeed: 0, bounces: 0, script: 0, age: 0 };
const code = (kind: number, aw = false) => 16 + kind * 2 + (aw ? 1 : 0);

describe("ボス専用の弾の当たる半径", () => {
  it("標準・くの字・丸は 5.5px のまま", () => {
    for (const look of [undefined, 0, 1, 2]) expect(hitDistanceSquared({ ...base, look })).toBe(30.25);
  });
  it("種類ごとの半径 + 自機 2.5px", () => {
    expect(hitDistanceSquared({ ...base, look: code(0) })).toBeCloseTo(5.5 ** 2, 9);   // 狐火
    expect(hitDistanceSquared({ ...base, look: code(2) })).toBeCloseTo(25, 9);          // 夜光虫
    expect(hitDistanceSquared({ ...base, look: code(7, true) })).toBeCloseTo(4.5 ** 2, 9); // 砲弾
    expect(hitDistanceSquared({ ...base, look: code(4) })).toBeCloseTo(8.5 ** 2, 9);    // 墨
    expect(grazeDistanceSquared({ ...base, look: code(4) })).toBeCloseTo(21 ** 2, 9);
    expect(grazeDistanceSquared({ ...base, look: code(0) })).toBeCloseTo(18 ** 2, 9);
  });
  it("範囲外の番号は標準扱い", () => {
    // 表の次の番号(弾の種類が増えても、いつも範囲外になるように、表の長さから作る)
    expect(lookHitDistance(16 + BULLET_BODY_R.length * 2)).toBeUndefined();
    expect(lookHitDistance(16 + BULLET_BODY_R.length * 2 - 1)).toBeDefined();
    // 弾の大きさ(1.6.2): 倍率が掛かるのは弾の半径だけ。自機の半径 2.5 は変わらない。1.6.1 までの計算も、古い記録の確認用に残す
    expect(Math.sqrt(hitDistanceSquared({ ...base, sc: 0.2 }))).toBeCloseTo(3 * 0.2 + 2.5, 9);
    expect(Math.sqrt(hitDistanceSquared({ ...base, sc: 3 }))).toBeCloseTo(3 * 3 + 2.5, 9);
    expect(Math.sqrt(hitDistanceSquared({ ...base, sc: 3 }, true))).toBeCloseTo(16.5, 9);
    expect(hitDistanceSquared({ ...base, radius: 8, look: code(3) })).toBeCloseTo(13.5 ** 2, 9);
  });
});
