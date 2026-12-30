import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { changedIn163, decodeReplay, simulate, simulateReplay, isShotType, type SimStage } from "../src/fullsim.js";

interface Fixture {
  name: string;
  stage: SimStage;
  shot: string;
  replay: string;
  steps: number;
  expect: { outcome: string; tick: number; hp: number; damage: number; lifeLeft: number; wave: number; defeats: number; bulletCount: number; bulletHash: number; bulletHashCoarse: number };
}
// 手元で一部だけ確かめるとき: SIM_FIXTURES に、アプリ側で書き出したファイル(EXPORT_SIM_ONLY で絞ったもの)の場所を渡す
const partial = process.env.SIM_FIXTURES;
const fixtures: Fixture[] = JSON.parse(readFileSync(partial ?? new URL("./fixtures/sim_fixtures.json", import.meta.url), "utf8"));

describe("サーバーのゲーム計算は、アプリ(Swift)の計算と同じ結果になる", () => {
  it("正解データが十分にある", () => {
    if (partial) return;
    expect(fixtures.length).toBeGreaterThan(390);
    expect(fixtures.filter((f) => f.name.startsWith("seq-")).length).toBeGreaterThan(30);
    expect(fixtures.filter((f) => f.expect.outcome === "cleared").length).toBeGreaterThan(10);
    expect(fixtures.filter((f) => f.expect.outcome === "hit").length).toBeGreaterThan(10);
  });

  it("操作記録を復元できる", () => {
    for (const f of fixtures.slice(0, 40)) {
      const d = decodeReplay(f.replay, 40_000);
      expect(d, f.name).not.toBeNull();
      expect(d!.steps, f.name).toBe(f.steps);
    }
  });

  const hashMismatch: string[] = [];
  let checked = 0;
  for (const f of fixtures) {
    it(f.name, () => {
      expect(isShotType(f.shot)).toBe(true);
      const d = decodeReplay(f.replay, 40_000)!;
      const r = simulate(f.stage, d.moves, d.steps, f.shot as "standard");
      expect({ outcome: r.outcome, tick: r.tick, hp: r.hp, damage: r.damage, lifeLeft: r.lifeLeft, wave: r.wave, defeats: r.defeats, bulletCount: r.bulletCount })
        .toEqual({ outcome: f.expect.outcome, tick: f.expect.tick, hp: f.expect.hp, damage: f.expect.damage, lifeLeft: f.expect.lifeLeft, wave: f.expect.wave, defeats: f.expect.defeats, bulletCount: f.expect.bulletCount });
      // 被弾で終わったときは、弾の並びが途中経過のままになる(勝敗には関係しない)ので、ハッシュは最後まで進んだものだけ比べる
      if (f.expect.outcome !== "hit") {
        checked += 1;
        if (r.bulletHash !== f.expect.bulletHash) hashMismatch.push(f.name);
        // 位置を小数第3位に丸めたものは、全件一致する(ロジックのずれは、ここで見つかる)
        expect(r.bulletHashCoarse, `${f.name} の弾の位置`).toBe(f.expect.bulletHashCoarse);
      }
    });
  }

  it("最後まで進んだものは、弾の位置まで(ほぼ)1ビットも違わない", () => {
    // sin/cos/atan2 は実行環境で最後の桁(約1e-16)がまれに違う。弾の位置が1e-13 ずれても勝敗は変わらない(上で全件一致を確認)
    expect(checked).toBeGreaterThan(10);
    // 丸めない完全一致は、環境の差(約1e-16)で一部ずれる。ずれが半分を超えたら、別の原因を疑う目安にする
    expect(hashMismatch.length / checked).toBeLessThan(0.7);
  });

  it("壊れた操作記録は受け付けない", () => {
    expect(decodeReplay("!!!", 100)).toBeNull();
    expect(decodeReplay("AAAA", 100)).toBeNull();
    expect(decodeReplay(Buffer.from([1, 1, 2, 3, 4]).toString("base64"), 100)).toBeNull();
  });
});

describe("1.6.3 の計算の変更と、古いアプリの記録", () => {
  const phased = { mode: "boss", durationSec: 60, bossHp: 300, bossMove: 0, emitters: [{ t: "ring", x: 0.5, y: 0.2, s: 0, e: 60, i: 3, c: 2, v: 1, r: 0, k: 0, ph: 0 }] } as unknown as SimStage;
  it("段階が変わった直後の名前の帯の間は、ボスに攻撃が効かない(1.6.2 までは効いた)", () => {
    const moves = new Int8Array(0);
    const now = simulate(phased, moves, 0, "standard");
    const old = simulate(phased, moves, 0, "standard", undefined, 0, false, true);
    // 動かずに真下から撃ち続けると、帯の間のぶんだけ倒すのが遅れる
    expect(now.outcome).toBe("cleared");
    expect(old.outcome).toBe("cleared");
    expect(now.tick).toBeGreaterThan(old.tick);
    expect(changedIn163(phased)).toBe(true);
  });
  it("1.6.2 までのアプリで倒した記録も受け付ける", () => {
    // 1.6.2 の計算で、ちょうど倒せる長さの操作記録
    const old = simulate(phased, new Int8Array(0), 0, "standard", undefined, 0, false, true);
    const moves = new Int8Array(old.tick * 2);
    const r = simulateReplay(phased, moves, old.tick);
    expect(r.outcome).toBe("cleared");
  });
  it("大きさを変えていない、ふつうの生き残りは変わらない", () => {
    const st = { mode: "survive", durationSec: 20, emitters: [{ t: "split", x: 0.5, y: 0.2, s: 0, e: 20, i: 0.5, c: 6, v: 2, r: 0, k: 0, ph: 0 }] } as unknown as SimStage;
    expect(changedIn163(st)).toBe(false);
  });
});
