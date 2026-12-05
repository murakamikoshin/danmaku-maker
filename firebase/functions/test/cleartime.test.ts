import { describe, expect, it } from "vitest";
import { clearCentis, firstTickOfSameTime, READY_STEPS } from "../src/cleartime.js";

describe("クリアタイムの同率", () => {
  it("1/100 秒の四捨五入(アプリと同じ)", () => {
    expect(clearCentis(0)).toBe(0);
    expect(clearCentis(READY_STEPS + 1)).toBe(1);
    expect(clearCentis(READY_STEPS + 120)).toBe(100);
    expect(clearCentis(READY_STEPS + 12345)).toBe(10288);
  });
  it("見た目が同じタイムのいちばん速いステップ数", () => {
    for (let t = 0; t < 30000; t++) {
      const f = firstTickOfSameTime(t);
      expect(f).toBeLessThanOrEqual(t);
      if (f > 0) {
        expect(clearCentis(f)).toBe(clearCentis(t));
        expect(clearCentis(f - 1)).toBeLessThan(clearCentis(t));
      }
    }
  });
  it("10.03 と 10.03 は同じ順位(上の人数に入らない)", () => {
    const a = READY_STEPS + 1203, b = READY_STEPS + 1204;
    expect(clearCentis(a)).toBe(clearCentis(b));
    expect(a < firstTickOfSameTime(b)).toBe(false);
  });
});
