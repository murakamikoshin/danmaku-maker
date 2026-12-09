import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { genId, generateStage, parseGenId } from "../src/swipegen.js";

interface Gen { seed: number; hard: number; id: string; stage: { emitters: Record<string, number | string>[] }; version?: 1 | 2 }
const data: { generated: Gen[] } = JSON.parse(readFileSync(new URL("./fixtures/swipe_fixtures.json", import.meta.url), "utf8"));
const norm = (e: Record<string, unknown>) => ({ t: e.t, x: e.x, y: e.y, s: e.s, e: e.e, i: e.i, c: e.c, v: e.v, r: e.r, k: e.k, a: e.a ?? 0 });

describe("ランダム生成ステージは、アプリ(Swift)と同じものができる", () => {
  it("正解データが十分にある", () => {
    expect(data.generated.filter((g) => !g.version).length).toBeGreaterThanOrEqual(30);
    // 版 2(「四隅から」を弱めた)も、四隅を含むものがある
    expect(data.generated.filter((g) => g.version === 2 && g.stage.emitters.some((e) => e.t === "corner")).length).toBeGreaterThan(0);
  });
  for (const g of data.generated) {
    const v = g.version ?? 1;
    it(`版 ${v} 種 ${g.seed} 難しさ ${g.hard}`, () => {
      const s = generateStage(g.seed, g.hard, v);
      expect(s.emitters.map((e) => norm(e as unknown as Record<string, unknown>))).toEqual(g.stage.emitters.map((e) => norm(e)));
      expect(genId(g.seed, g.hard, v)).toBe(g.id);
      expect(parseGenId(g.id)).toEqual({ seed: g.seed, hard: g.hard, version: v });
    });
  }
  it("版 2 の「四隅から」は、四隅それぞれの数が 1/4(2 発以上)。ほかのパターンは版 1 と同じ", () => {
    for (let seed = 1; seed < 400; seed++) {
      const a = generateStage(seed * 2654435761 >>> 0, 900, 1).emitters, b = generateStage(seed * 2654435761 >>> 0, 900, 2).emitters;
      a.forEach((e, i) => expect(b[i]!.c).toBe(e.t === "corner" ? Math.max(2, Math.trunc((e.c + 3) / 4)) : e.c));
    }
    expect(genId(1, 5, 2)).toBe("H00000001005");
  });
  it("おかしな ID は読まない", () => {
    expect(parseGenId("R000")).toBeNull();
    expect(parseGenId("Gzzzzzzzz000")).toBeNull();
    expect(parseGenId("G00000001000")).not.toBeNull();
  });
});

import { botCanClear } from "../src/swipebot.js";
import { GEN_CLIP_AT } from "../src/swipegen.js";
import { GEN_SEEDS } from "../src/swipegen_seeds.js";

describe("確認済みの生成ステージの一覧", () => {
  it("十分な数があり、ばらけていて、重複しない", () => {
    expect(GEN_SEEDS.length).toBeGreaterThan(300);
    expect(new Set(GEN_SEEDS.map(([s, h]) => genId(s, h))).size).toBe(GEN_SEEDS.length);
    const ds = GEN_SEEDS.map((r) => r[2]);
    expect(Math.min(...ds)).toBeLessThan(150);
    expect(Math.max(...ds)).toBeGreaterThan(800);
  });
  it("いくつか取り出して、もう一度ボットでクリアできる", () => {
    for (const i of [0, 97, 211, 333, GEN_SEEDS.length - 1]) {
      const [seed, hard] = GEN_SEEDS[i]!;
      expect(botCanClear(generateStage(seed, hard), GEN_CLIP_AT).ok, `${seed}/${hard}`).toBe(true);
    }
  }, 120_000);
});
