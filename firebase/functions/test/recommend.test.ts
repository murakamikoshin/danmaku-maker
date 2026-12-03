// おすすめ(1.5.4): 点数と言語のまとまり
import { describe, expect, it } from "vitest";
import { REC_FRESH_WINDOW_MS, REC_NEW_BONUS, REC_NEW_HALF_LIFE_MS, createdMillis, freshBonus, langGroup, recScore } from "../src/recommend.js";

const DAY = 24 * 3600 * 1000;
const now = Date.UTC(2026, 11, 3);

describe("おすすめの点数", () => {
  it("出したては新着の点だけ(10点)", () => {
    expect(recScore(0, 0, now, now)).toBe(REC_NEW_BONUS);
  });
  it("新着の点は3日で半分、14日で0", () => {
    expect(freshBonus(now - REC_NEW_HALF_LIFE_MS, now)).toBeCloseTo(5, 6);
    expect(freshBonus(now - 6 * DAY, now)).toBeCloseTo(2.5, 6);
    expect(freshBonus(now - REC_FRESH_WINDOW_MS, now)).toBe(0);
    expect(freshBonus(now + DAY, now)).toBe(REC_NEW_BONUS);   // 時計のずれで未来でも、増えすぎない
  });
  it("いいね4・遊ばれた数2の重み(log2)", () => {
    const old = now - 30 * DAY;
    expect(recScore(1, 0, old, now)).toBe(4);
    expect(recScore(3, 0, old, now)).toBe(8);
    expect(recScore(0, 3, old, now)).toBe(4);
    expect(recScore(7, 15, old, now)).toBe(12 + 8);
  });
  it("新しいステージは、いいねの少ない昔のステージより上、名作よりは下", () => {
    const fresh = recScore(0, 2, now - DAY, now);
    expect(fresh).toBeGreaterThan(recScore(1, 10, now - 60 * DAY, now));
    expect(fresh).toBeLessThan(recScore(30, 300, now - 60 * DAY, now));
  });
  it("おかしな数でも点数は0以上", () => {
    expect(recScore(-5, Number.NaN, now - 30 * DAY, now)).toBe(0);
  });
});

describe("言語のまとまり", () => {
  it("先頭2文字。und・なし・おかしな値は日本語", () => {
    expect(langGroup("en")).toBe("en");
    expect(langGroup("zh")).toBe("zh");
    expect(langGroup("pt-BR")).toBe("pt");
    expect(langGroup("IT")).toBe("it");
    expect(langGroup("und")).toBe("ja");
    expect(langGroup(undefined)).toBe("ja");
    expect(langGroup("")).toBe("ja");
    expect(langGroup("1x")).toBe("ja");
    expect(langGroup(42)).toBe("ja");
  });
  it("投稿の時刻は Timestamp・数・なし(なしは新着扱い)", () => {
    expect(createdMillis({ toMillis: () => 123 }, now)).toBe(123);
    expect(createdMillis(456, now)).toBe(456);
    expect(createdMillis(undefined, now)).toBe(now);
  });
});
