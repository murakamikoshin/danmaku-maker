// おすすめ(1.5.4): これまでのステージへの書き足し・新着の点の更新と、アプリと同じ読み方(同じ言語 → その他)を、エミュレーターで確かめる
import { getFirestore as adminDb } from "firebase-admin/firestore";
import { initializeApp as adminInit } from "firebase-admin/app";
import { beforeAll, describe, expect, it } from "vitest";
import { backfillRecommend, refreshRecommend, recScore } from "../../src/recommend.js";

process.env.FIRESTORE_EMULATOR_HOST ??= "127.0.0.1:8080";
const db = adminDb(adminInit({ projectId: "demo-danmaku" }, "recommend-admin"));
const DAY = 24 * 3600 * 1000;
const now = Date.now();
const tag = `rec${now}`;

beforeAll(async () => {
  // これまでのステージ(lg・rec なし)。mode にこのテストだけの印を入れて、ほかのテストのステージと混ざらないようにする
  const rows: [string, string | undefined, number, number, number][] = [
    ["a", "ja", 10, 100, 40], ["b", undefined, 0, 0, 40], ["c", "en", 50, 500, 40], ["d", "und", 2, 5, 40],
    ["e", "it", 1, 1, 40], ["f", "ko", 0, 3, 1], ["g", "en", 0, 0, 2],
  ];
  for (const [id, lang, likes, plays, ageDays] of rows) {
    await db.doc(`stages/${tag}${id}`).set({ status: "published", mode: tag, likes, plays, createdAt: new Date(now - ageDays * DAY), ...(lang ? { lang } : {}) });
  }
  await db.doc("meta/recBackfill").delete();
});

describe("おすすめ", () => {
  it("これまでのステージに言語と点数を付け、終わったら何もしない", async () => {
    expect(await backfillRecommend(db, now)).toBeGreaterThanOrEqual(7);
    const a = await db.doc(`stages/${tag}a`).get();
    expect(a.get("lg")).toBe("ja");
    expect(a.get("rec")).toBe(recScore(10, 100, now - 40 * DAY, now));
    expect((await db.doc(`stages/${tag}b`).get()).get("lg")).toBe("ja");   // 言語なし → 日本語
    expect((await db.doc(`stages/${tag}d`).get()).get("lg")).toBe("ja");   // und → 日本語
    expect((await db.doc(`stages/${tag}e`).get()).get("lg")).toBe("it");
    expect(await backfillRecommend(db, now)).toBe(0);
  });

  it("新着の点は、時間がたつと減らし直す(古いステージは書き直さない)", async () => {
    const later = now + 3 * DAY;
    await refreshRecommend(db, later);
    const f = await db.doc(`stages/${tag}f`).get();
    expect(f.get("rec")).toBe(recScore(0, 3, now - DAY, later));
    const a = await db.doc(`stages/${tag}a`).get();
    expect(a.get("rec")).toBe(recScore(10, 100, now - 40 * DAY, now));
  });

  it("アプリの読み方: 同じ言語を点数順 → それ以外を点数順(not-in と rec の並びを組み合わせられる)", async () => {
    const base = db.collection("stages").where("status", "==", "published").where("mode", "==", tag);
    const same = await base.where("lg", "==", "ja").orderBy("rec", "desc").get();
    expect(same.docs.map((d) => d.id.slice(tag.length)).sort()).toEqual(["a", "b", "d"]);
    expect(same.docs.every((d) => d.get("lg") === "ja")).toBe(true);
    const recs = same.docs.map((d) => d.get("rec") as number);
    expect([...recs].sort((x, y) => y - x)).toEqual(recs);
    const rest = await base.where("lg", "not-in", ["ja"]).orderBy("rec", "desc").get();
    expect(rest.docs.map((d) => d.get("lg")).sort()).toEqual(["en", "en", "it", "ko"]);
    const r2 = rest.docs.map((d) => d.get("rec") as number);
    expect([...r2].sort((x, y) => y - x)).toEqual(r2);
    // 対応していない言語(イタリア語)の人: イタリア語 → 英語 → それ以外
    const it1 = await base.where("lg", "==", "it").orderBy("rec", "desc").get();
    expect(it1.docs.map((d) => d.id.slice(tag.length))).toEqual(["e"]);
    const it3 = await base.where("lg", "not-in", ["it", "en"]).orderBy("rec", "desc").get();
    expect(it3.docs.map((d) => d.get("lg")).sort()).toEqual(["ja", "ja", "ja", "ko"]);
  });
});
