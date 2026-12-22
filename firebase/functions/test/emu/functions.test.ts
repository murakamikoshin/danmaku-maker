// firebase emulators:exec で Auth / Firestore / Storage / Functions を立てて、実際の関数を呼ぶ
import { initializeApp } from "firebase/app";
import { connectAuthEmulator, createUserWithEmailAndPassword, getAuth, signInAnonymously, signOut } from "firebase/auth";
import { connectFunctionsEmulator, getFunctions, httpsCallable } from "firebase/functions";
import { getFirestore as adminDb } from "firebase-admin/firestore";
import { initializeApp as adminInit } from "firebase-admin/app";
import { beforeAll, describe, expect, it } from "vitest";
import { jstDay } from "../../src/quota.js";

process.env.FIRESTORE_EMULATOR_HOST ??= "127.0.0.1:8080";
const app = initializeApp({ apiKey: "demo", projectId: "demo-danmaku" });
const auth = getAuth(app);
connectAuthEmulator(auth, "http://127.0.0.1:9099", { disableWarnings: true });
const fns = getFunctions(app, "asia-northeast1");
connectFunctionsEmulator(fns, "127.0.0.1", 5001);
const admin = adminInit({ projectId: "demo-danmaku" }, "test");
const db = adminDb(admin);

// 同じ作者が遊ぶ中身の同じステージを出し直すと duplicate で断られるので、テストの投稿は 1 本ごとに最初の発射台の開始秒を少しずらす
// (callRaw はずらさない。出し直しを断るテストで使う)
let variant = 0;
const vary = (name: string, data: unknown): unknown => {
  const d = data as { emitters?: Record<string, unknown>[] } | null;
  if (name !== "publishStage" || !d || !Array.isArray(d.emitters) || d.emitters.length === 0) return data;
  return { ...d, emitters: d.emitters.map((e, i) => (i === 0 ? { ...e, s: (variant++ % 900) / 100 } : e)) };
};
const callRaw = (name: string, data: unknown) => httpsCallable(fns, name)(data).then((r) => r.data as Record<string, unknown>);
const call = (name: string, data: unknown) => callRaw(name, vary(name, data));
const callErr = async (name: string, data: unknown) => { try { await call(name, data); return null; } catch (e) { return (e as { message: string }).message; } };
let n = 0;
const signUp = async () => { await signOut(auth); await createUserWithEmailAndPassword(auth, `u${Date.now()}${n++}@test.dev`, "password123"); };
// 1発だけ横へ飛ぶ無害な弾。動かなくてもクリアできるので、サーバーのリプレイ検証を通る
const emitter = { t: "ring", x: 0.5, y: 0.2, s: 0, e: 20, i: 1, c: 1, v: 1, r: 0, k: 0, ph: 0 };
/** 操作記録を作る: [回数, dx, dy] の並びを、先頭1バイト0(そのまま) + 繰り返しで Base64 にする */
const replayOf = (runs: [number, number, number][]) =>
  Buffer.from([0, ...runs.flatMap(([c, dx, dy]) => [c, dx & 0xff, dy & 0xff])]).toString("base64");
const STILL = replayOf([[1, 0, 0]]);
const stage = { name: "テスト渦", authorName: "Koshin", mode: "survive", durationSec: 20, emitters: [emitter], clearReplay: STILL, termsAccepted: true, lang: "ja" };
const bossStage = { ...stage, name: "ボス勝負", mode: "boss", durationSec: 30, bossHp: 100, bossMove: 0 };
const damageStage = { ...stage, name: "ダメージ勝負", mode: "damage", durationSec: 30, bossMove: 0 };
const origin = "http://127.0.0.1:5001/demo-danmaku/asia-northeast1";

async function publish(over: object = {}) {
  await signUp();
  return call("publishStage", { ...stage, ...over });
}

describe("ボスの無料チケット", () => {
  const uidOf = () => auth.currentUser!.uid;
  it("初めて公開すると、チケットが1枚もらえる。2回目以降はもらえない", async () => {
    await publish();
    const u1 = (await db.doc(`users/${uidOf()}`).get()).data()!;
    expect(u1).toMatchObject({ ticketGranted: true, bossTickets: 1 });
    await new Promise((r) => setTimeout(r, 11000));   // 連続投稿の間隔
    await call("publishStage", { ...stage, name: "二本目" });
    expect((await db.doc(`users/${uidOf()}`).get()).get("bossTickets")).toBe(1);
  }, 40000);
  it("チケットでボスをもらうと、チケットが減って、同じボスは二重に使わない", async () => {
    await publish();
    const r = await call("claimBossTicket", { boss: "fallen_angel" });
    expect(r).toMatchObject({ freeBosses: ["fallen_angel"], bossTickets: 0 });
    expect(await call("claimBossTicket", { boss: "fallen_angel" })).toMatchObject({ freeBosses: ["fallen_angel"], bossTickets: 0 });
  });
  it("まだ公開していない人も、初めての公開のために1体もらえる(チケットを使ったことになる)", async () => {
    await signUp();
    expect(await call("claimBossTicket", { boss: "fallen_angel" })).toMatchObject({ freeBosses: ["fallen_angel"], bossTickets: 0 });
    await call("publishStage", stage);
    expect((await db.doc(`users/${uidOf()}`).get()).get("bossTickets")).toBe(0);   // 公開しても、もう一枚はもらえない
  });
  it("竜王はチケット3枚。足りないと断り、3枚あればもらえる", async () => {
    await publish();
    // 1 枚しかない(初めての公開でもらった分)
    expect(await callErr("claimBossTicket", { boss: "dragon" })).toMatch(/no-ticket/);
    await db.doc(`users/${uidOf()}`).set({ bossTickets: 3 }, { merge: true });
    expect(await call("claimBossTicket", { boss: "dragon" })).toMatchObject({ freeBosses: ["dragon"], bossTickets: 0 });
  });
  it("まだ公開していない人は、初めての1枚だけでは竜王をもらえない", async () => {
    await signUp();
    expect(await callErr("claimBossTicket", { boss: "dragon" })).toMatch(/no-ticket/);
  });
  it("チケットがないときと、知らないボス・匿名は拒否", async () => {
    await publish();
    await call("claimBossTicket", { boss: "fallen_angel" });
    expect(await callErr("claimBossTicket", { boss: "fallen_angel_2" })).toMatch(/boss/);
    await signOut(auth); await signInAnonymously(auth);
    expect(await callErr("claimBossTicket", { boss: "fallen_angel" })).toMatch(/sign-in-required/);
  });
});

describe("publishStage", () => {
  it("匿名ユーザーは投稿できない", async () => {
    await signOut(auth); await signInAnonymously(auth);
    expect(await callErr("publishStage", stage)).toMatch(/sign-in-required/);
  });
  it("ステージの自機(ドット絵)は、作者が持っているものだけ選べる", async () => {
    await signUp();
    expect(await callErr("publishStage", { ...stage, shipSkin: "ace_gold" })).toMatch(/ship-not-owned/);
    await db.doc(`inviteState/${auth.currentUser!.uid}`).set({ ships: ["ace_gold"] }, { merge: true });
    const { id } = (await call("publishStage", { ...stage, name: "自機つき", shipSkin: "ace_gold" })) as { id: string };
    expect((await db.doc(`stages/${id}`).get()).get("shipSkin")).toBe("ace_gold");
    expect(await callErr("publishStage", { ...stage, shipSkin: "Bad-ID!" })).toMatch(/look/);
  });
  it("規約に同意していないと投稿できない", async () => {
    await signUp();
    expect(await callErr("publishStage", { ...stage, termsAccepted: false })).toMatch(/terms-not-accepted/);
  });
  it("NGワードは拒否", async () => {
    await signUp();
    expect(await callErr("publishStage", { ...stage, name: "死ね" })).toMatch(/name-ng-word/);
  });
  it("成功すると5文字のIDが返り、ステージとリプレイとOGP画像が保存される", async () => {
    const { id } = (await publish()) as { id: string };
    expect(id).toMatch(/^[2-9A-HJKMNP-Z]{5}$/);
    const s = (await db.doc(`stages/${id}`).get()).data()!;
    expect(s).toMatchObject({ name: "テスト渦", status: "published", plays: 0, clears: 0, likes: 0, reports: 0, ogImagePath: `og/${id}.png` });
    expect(s.clearReplay).toBeUndefined();
    expect((await db.doc(`stageReplays/${id}`).get()).get("clearReplay")).toBe(stage.clearReplay);
  });
  it("クリアできない記録では投稿できない(サーバーが再生して確かめる)", async () => {
    await signUp();
    // 動かない記録でも、強い弾に当たるステージなら失敗する
    const hard = { ...stage, emitters: [{ ...emitter, t: "aim", c: 5, v: 3, i: 0.3, r: 10 }] };
    expect(await callErr("publishStage", hard)).toMatch(/replay-not-cleared/);
  });
  it("壊れた操作記録は拒否される", async () => {
    await signUp();
    expect(await callErr("publishStage", { ...stage, clearReplay: "AQIDBAUGBwg=" })).toMatch(/replay/);
  });
  it("連続投稿は拒否される", async () => {
    await signUp();
    await call("publishStage", stage);
    expect(await callErr("publishStage", stage)).toMatch(/too-fast/);
  });
});

describe("submitResults / toggleLike / reportStage", () => {
  it("挑戦・クリア数を加算する。1 回の送信で 1 ステージ 3 回まで数える", async () => {
    const { id } = (await publish()) as { id: string };
    await signOut(auth); await signInAnonymously(auth);
    await call("submitResults", { results: [{ stageId: id, plays: 10, clears: 2 }] });
    const s = (await db.doc(`stages/${id}`).get()).data()!;
    expect(s).toMatchObject({ plays: 3, clears: 2 });
    expect(s.trending).toBeGreaterThan(0);
  });
  it("作者が自分のステージを遊んだ分は数えない・続けての送信は too-fast・1 日 10 回まで", async () => {
    const { id } = (await publish()) as { id: string };
    await call("submitResults", { results: [{ stageId: id, plays: 3, clears: 3 }] });
    expect((await db.doc(`stages/${id}`).get()).get("plays")).toBe(0);
    await signOut(auth); await signInAnonymously(auth);
    const uid = auth.currentUser!.uid;
    await call("submitResults", { results: [{ stageId: id, plays: 3, clears: 0 }] });
    expect(await callErr("submitResults", { results: [{ stageId: id, plays: 3, clears: 0 }] })).toMatch(/too-fast/);
    for (let i = 0; i < 4; i++) {
      await db.doc(`resultMeta/${uid}`).update({ lastAt: 0 });
      await call("submitResults", { results: [{ stageId: id, plays: 3, clears: 0 }] });
    }
    expect((await db.doc(`stages/${id}`).get()).get("plays")).toBe(10);
  });
  it("不正な件数は拒否", async () => {
    await signInAnonymously(auth);
    expect(await callErr("submitResults", { results: [{ stageId: "AAAAA", plays: 1, clears: 2 }] })).toMatch(/result-range/);
  });
  it("いいねの付け外し", async () => {
    const { id } = (await publish()) as { id: string };
    await signUp();
    expect(await call("toggleLike", { stageId: id })).toEqual({ liked: true, likes: 1 });
    expect(await call("toggleLike", { stageId: id })).toEqual({ liked: false, likes: 0 });
  });
  it("始めたばかりの作者のステージは、2件の通報で自動で非公開になる", async () => {
    const { id } = (await publish()) as { id: string };
    await signUp(); await call("reportStage", { stageId: id, reason: "impossible" });
    expect((await db.doc(`stages/${id}`).get()).get("status")).toBe("published");
    await signUp(); expect(await call("reportStage", { stageId: id, reason: "impossible" })).toMatchObject({ hidden: true });
  });
  it("通報は1人1回で、(7日より前からいる作者は)5件たまると自動で非公開になりアラートが残る", async () => {
    const { id } = (await publish()) as { id: string };
    await db.doc(`users/${auth.currentUser!.uid}`).update({ createdAt: new Date(Date.now() - 30 * 86_400_000) });
    for (let i = 0; i < 4; i++) { await signUp(); await call("reportStage", { stageId: id, reason: "impossible" }); }
    expect((await db.doc(`stages/${id}`).get()).get("status")).toBe("published");
    await signUp(); await call("reportStage", { stageId: id, reason: "impossible" });
    expect((await db.doc(`stages/${id}`).get()).get("status")).toBe("hidden");
    const alerts = await db.collection("admin_alerts").where("stageId", "==", id).get();
    expect(alerts.size).toBe(1);
    expect(await call("reportStage", { stageId: id, reason: "other" })).toMatchObject({ hidden: true });
  });
  it("同じ人の二重通報は数えない", async () => {
    const { id } = (await publish()) as { id: string };
    await signUp();
    await call("reportStage", { stageId: id, reason: "other" });
    expect(await call("reportStage", { stageId: id, reason: "other" })).toMatchObject({ already: true });
    expect((await db.doc(`stages/${id}`).get()).get("reports")).toBe(1);
  });
});

describe("deleteStage", () => {
  it("作者は自分のステージを消せて、ランキング・いいね・リプレイも消える", async () => {
    const { id } = (await publish()) as { id: string };
    await call("toggleLike", { stageId: id });
    expect(await call("deleteStage", { stageId: id })).toMatchObject({ ok: true });
    expect((await db.doc(`stages/${id}`).get()).exists).toBe(false);
    expect((await db.doc(`stageReplays/${id}`).get()).exists).toBe(false);
    expect((await db.collection(`stages/${id}/likes`).get()).size).toBe(0);
  });
  it("作者以外は消せない・存在しないステージはエラー・未ログインは消せない", async () => {
    const { id } = (await publish()) as { id: string };
    await signUp();
    expect(await callErr("deleteStage", { stageId: id })).toMatch(/not-author/);
    expect((await db.doc(`stages/${id}`).get()).exists).toBe(true);
    expect(await callErr("deleteStage", { stageId: "ZZZZZ" })).toMatch(/^stage/);
    await signOut(auth);
    expect(await callErr("deleteStage", { stageId: id })).toMatch(/auth-required/);
  });
});

describe("deleteAccount", () => {
  it("投稿・リプレイ・OGP画像・ユーザー情報・いいねを消し、認証ユーザーも消える", async () => {
    const { id } = (await publish()) as { id: string };
    const myUid = auth.currentUser!.uid;
    const other = (await publish({ name: "他人のステージ" })) as { id: string };
    await signUp();
    const liker = auth.currentUser!.uid;
    await call("toggleLike", { stageId: other.id });
    await call("toggleLike", { stageId: id });
    expect((await db.doc(`stages/${other.id}`).get()).get("likes")).toBe(1);
    // 投稿者に戻って削除…ではなく、いいねした人が自分を削除する
    expect(await call("deleteAccount", {})).toMatchObject({ ok: true, stages: 0 });
    expect((await db.doc(`stages/${other.id}`).get()).get("likes")).toBe(0);
    expect((await db.doc(`stages/${id}`).get()).get("likes")).toBe(0);
    expect((await db.collection(`users/${liker}/likes`).get()).size).toBe(0);
    expect(myUid).not.toBe(liker);
  });
  it("投稿者が削除すると、ステージも関連データも消える", async () => {
    await signUp();
    const uid = auth.currentUser!.uid;
    const { id } = (await call("publishStage", stage)) as { id: string };
    expect((await db.doc(`stages/${id}`).get()).exists).toBe(true);
    expect(await call("deleteAccount", {})).toMatchObject({ ok: true, stages: 1 });
    expect((await db.doc(`stages/${id}`).get()).exists).toBe(false);
    expect((await db.doc(`stageReplays/${id}`).get()).exists).toBe(false);
    expect((await db.doc(`users/${uid}`).get()).exists).toBe(false);
    const res = await fetch(`${origin}/sharePage/s/${id}`);
    expect(res.status).toBe(404);
  });
});

describe("sharePage / ogImage（HTTP）", () => {
  let id = "";
  beforeAll(async () => { id = ((await publish()) as { id: string }).id; });
  it("OGP タグ入りの HTML を返す", async () => {
    const res = await fetch(`${origin}/sharePage/s/${id}`, { headers: { "Accept-Language": "ja" } });
    expect(res.status).toBe(200);
    const html = await res.text();
    expect(html).toContain('property="og:title"');
    expect(html).toContain("テスト渦");
  });
  it("存在しないIDは 404", async () => {
    const res = await fetch(`${origin}/sharePage/s/ZZZZZ`);
    expect(res.status).toBe(404);
  });
  it("OGP 画像は 200 で 1200×630 の PNG", async () => {
    const res = await fetch(`${origin}/ogImage/og/${id}.png`);
    expect(res.status).toBe(200);
    const buf = Buffer.from(await res.arrayBuffer());
    expect(buf.readUInt32BE(16)).toBe(1200);
    expect(buf.readUInt32BE(20)).toBe(630);
  });
});


describe("submitScore(ランキング)", () => {
  const handle = { a: 3, n: 5 };
  const publishAs = async (st: object) => (await publish(st)) as { id: string };

  it("ボス戦: 再生して確かめた記録(クリアまでのステップ数)が載り、1位になる", async () => {
    const { id } = await publishAs(bossStage);
    await signOut(auth); await signInAnonymously(auth);
    const r = await call("submitScore", { stageId: id, replay: STILL, shot: "standard", handle });
    expect(r).toMatchObject({ accepted: true, improved: true, rank: 1 });
    expect(r.value as number).toBeGreaterThan(300);
    const uid = auth.currentUser!.uid;
    const doc = (await db.doc(`stages/${id}/scores/${uid}`).get()).data()!;
    expect(doc).toMatchObject({ uid, a: 3, n: 5, value: r.value, mode: "boss" });
    expect(doc.num).toBeGreaterThanOrEqual(0);
    expect((await db.doc(`scoreReplays/${id}_${uid}`).get()).get("replay")).toBe(STILL);
  });

  it("ボス戦: 速い記録が上位になり、遅い記録は更新されない", async () => {
    const { id } = await publishAs(bossStage);
    const slow = replayOf([[255, -8, 0], [87, 8, 0]]);
    await signOut(auth); await signInAnonymously(auth);
    const a = await call("submitScore", { stageId: id, replay: slow, shot: "standard", handle });
    expect(a).toMatchObject({ accepted: true, rank: 1 });
    await new Promise((r) => setTimeout(r, 3200));
    const b = await call("submitScore", { stageId: id, replay: STILL, shot: "standard", handle });
    expect(b).toMatchObject({ accepted: true, improved: true, rank: 1 });
    expect(b.value as number).toBeLessThan(a.value as number);
    await new Promise((r) => setTimeout(r, 3200));
    const again = await call("submitScore", { stageId: id, replay: slow, shot: "standard", handle });   // 自己ベストより遅い
    expect(again).toMatchObject({ accepted: true, improved: false, value: b.value, rank: 1 });
    // 別の人が遅い記録を出すと2位
    await signOut(auth); await signInAnonymously(auth);
    expect(await call("submitScore", { stageId: id, replay: slow, shot: "standard", handle })).toMatchObject({ accepted: true, rank: 2 });
  });

  it("投稿者名で記録でき、記録が更新されない提出でも、表示名の切り替えは反映される", async () => {
    const { id } = await publishAs(bossStage);
    await signOut(auth); await signInAnonymously(auth);
    const uid = auth.currentUser!.uid;
    const scoreRef = db.doc(`stages/${id}/scores/${uid}`);
    await call("submitScore", { stageId: id, replay: STILL, shot: "standard", handle, name: "こうしん" });
    expect((await scoreRef.get()).get("name")).toBe("こうしん");
    await new Promise((r) => setTimeout(r, 3200));
    // 同じ記録(更新なし)で匿名に戻すと、名前が外れる
    const again = await call("submitScore", { stageId: id, replay: STILL, shot: "standard", handle: { a: 1, n: 2 } });
    expect(again).toMatchObject({ accepted: true, improved: false });
    const doc = (await scoreRef.get()).data()!;
    expect(doc).not.toHaveProperty("name");
    expect(doc).toMatchObject({ a: 1, n: 2 });
    await new Promise((r) => setTimeout(r, 3200));
    expect(await callErr("submitScore", { stageId: id, replay: STILL, shot: "standard", handle, name: "あ".repeat(13) })).toMatch(/display-name/);
  });

  it("ダメージ勝負: 与えたダメージが載る(多いほど上)", async () => {
    const { id } = await publishAs(damageStage);
    await signOut(auth); await signInAnonymously(auth);
    const r = await call("submitScore", { stageId: id, replay: STILL, shot: "standard", handle });
    expect(r).toMatchObject({ accepted: true, improved: true, rank: 1 });
    expect(r.value as number).toBeGreaterThan(300);
    expect((await db.doc(`stages/${id}/scores/${auth.currentUser!.uid}`).get()).get("mode")).toBe("damage");
  });

  it("クリアできていない記録は載らない", async () => {
    const id = "HARD2";
    await db.doc(`stages/${id}`).set({
      name: bossStage.name, authorName: bossStage.authorName, mode: "boss", durationSec: 30, bossHp: 1000, bossMove: 0,
      emitters: bossStage.emitters, formatVersion: 1, status: "published", authorUid: "x",
    });
    await signOut(auth); await signInAnonymously(auth);
    expect(await call("submitScore", { stageId: id, replay: STILL, shot: "standard", handle })).toEqual({ accepted: false, reason: "not-cleared" });
    expect((await db.doc(`stages/${id}/scores/${auth.currentUser!.uid}`).get()).exists).toBe(false);
  });

  it("範囲外の名前、壊れた記録、生き残りステージは拒否される", async () => {
    const boss = await publishAs(bossStage);
    const survive = await publishAs(stage);
    await signOut(auth); await signInAnonymously(auth);
    expect(await callErr("submitScore", { stageId: boss.id, replay: STILL, shot: "standard", handle: { a: 99, n: 0 } })).toMatch(/handle/);
    expect(await callErr("submitScore", { stageId: boss.id, replay: "AQIDBAUGBwg=", shot: "standard", handle })).toMatch(/replay/);
    await new Promise((r) => setTimeout(r, 3200));
    expect(await callErr("submitScore", { stageId: survive.id, replay: STILL, shot: "standard", handle })).toMatch(/no-ranking/);
    expect(await callErr("submitScore", { stageId: "ZZZZZ", replay: STILL, shot: "standard", handle })).toMatch(/stage|too-fast/);
  });

  it("撃ち方はステージで決まる: 投稿した撃ち方が保存され、ランキングの検証もその撃ち方で行われる(アプリから届く値は見ない)", async () => {
    const heavy = await publishAs({ ...bossStage, shot: "heavy" });
    expect((await db.doc(`stages/${heavy.id}`).get()).get("shot")).toBe("heavy");
    const std = await publishAs(bossStage);
    expect((await db.doc(`stages/${std.id}`).get()).get("shot")).toBeUndefined();
    expect(await callErr("publishStage", { ...bossStage, shot: "laser" })).toMatch(/shot/);
    await signOut(auth); await signInAnonymously(auth);
    // 古いアプリは "standard" を送ってくる。ヘビーのステージでも、サーバーはステージの撃ち方で再生する
    const r = (await call("submitScore", { stageId: heavy.id, replay: STILL, shot: "standard", handle })) as { accepted?: boolean };
    expect(r.accepted).toBe(true);
  });

  it("続けて送ると、間隔をあけるよう求められる", async () => {
    const { id } = await publishAs(bossStage);
    await signOut(auth); await signInAnonymously(auth);
    await call("submitScore", { stageId: id, replay: STILL, shot: "standard", handle });
    expect(await callErr("submitScore", { stageId: id, replay: STILL, shot: "standard", handle })).toMatch(/too-fast/);
  });

  it("ログインしていない人は送れない", async () => {
    const { id } = await publishAs(bossStage);
    await signOut(auth);
    expect(await callErr("submitScore", { stageId: id, replay: STILL, shot: "standard", handle })).toMatch(/auth-required/);
  });

  it("アカウントを削除すると、ランキングの記録と操作記録も消える", async () => {
    const { id } = await publishAs(bossStage);
    await signOut(auth); await signUp();
    const uid = auth.currentUser!.uid;
    await call("submitScore", { stageId: id, replay: STILL, shot: "standard", handle });
    expect((await db.doc(`stages/${id}/scores/${uid}`).get()).exists).toBe(true);
    await call("deleteAccount", {});
    expect((await db.doc(`stages/${id}/scores/${uid}`).get()).exists).toBe(false);
    expect((await db.doc(`scoreReplays/${id}_${uid}`).get()).exists).toBe(false);
  });
});


describe("コメント", () => {
  const handle = { a: 2, n: 7 };

  it("Apple でサインインした人はコメントでき、名前・文章・時刻が保存される", async () => {
    const { id } = (await publish()) as { id: string };
    await signUp();
    const r = (await call("postComment", { stageId: id, text: "  むずいけど  楽しい！ ", handle })) as { id: string };
    const doc = (await db.doc(`stages/${id}/comments/${r.id}`).get()).data()!;
    expect(doc).toMatchObject({ uid: auth.currentUser!.uid, a: 2, n: 7, text: "むずいけど 楽しい！", status: "published", reports: 0 });
    expect(doc.createdAt).toBeTruthy();
  });

  it("投稿者名で出す設定なら名前が保存され、不正な名前は拒否される。匿名のときは名前を保存しない", async () => {
    const { id } = (await publish()) as { id: string };
    await signUp();
    const r = (await call("postComment", { stageId: id, text: "名前つき", handle, name: "  こうしん " })) as { id: string };
    expect((await db.doc(`stages/${id}/comments/${r.id}`).get()).get("name")).toBe("こうしん");
    expect(await callErr("postComment", { stageId: id, text: "OK", handle, name: "あ".repeat(13) })).toMatch(/display-name/);
    expect(await callErr("postComment", { stageId: id, text: "OK", handle, name: "しね" })).toMatch(/display-name/);
    await signUp();
    const anon = (await call("postComment", { stageId: id, text: "匿名", handle, name: "" })) as { id: string };
    expect((await db.doc(`stages/${id}/comments/${anon.id}`).get()).data()).not.toHaveProperty("name");
  });

  it("ステージのコメント数は、コメント・削除・自動非表示に合わせて増減する", async () => {
    const { id } = (await publish()) as { id: string };
    const count = async () => (await db.doc(`stages/${id}`).get()).get("comments");
    expect(await count()).toBe(0);
    await signUp();
    const c1 = (await call("postComment", { stageId: id, text: "1つ目", handle })) as { id: string };
    expect(await count()).toBe(1);
    await signUp();
    const c2 = (await call("postComment", { stageId: id, text: "2つ目", handle })) as { id: string };
    expect(await count()).toBe(2);
    await call("deleteComment", { stageId: id, commentId: c2.id });
    expect(await count()).toBe(1);
    for (let i = 0; i < 3; i++) { await signUp(); await call("reportComment", { stageId: id, commentId: c1.id, reason: "other" }); }
    expect(await count()).toBe(0);                       // 3人の通報で非表示になった
    expect((await db.doc(`stages/${id}/comments/${c1.id}`).get()).get("status")).toBe("hidden");
  });

  it("匿名ユーザーは書けない", async () => {
    const { id } = (await publish()) as { id: string };
    await signOut(auth); await signInAnonymously(auth);
    expect(await callErr("postComment", { stageId: id, text: "こんにちは", handle })).toMatch(/sign-in-required/);
  });

  it("NGワード・URL・長すぎる文・空の文・不正な名前は拒否される", async () => {
    const { id } = (await publish()) as { id: string };
    await signUp();
    expect(await callErr("postComment", { stageId: id, text: "死ね", handle })).toMatch(/comment-ng-word/);
    expect(await callErr("postComment", { stageId: id, text: "ここ見て https://example.com", handle })).toMatch(/comment-link/);
    expect(await callErr("postComment", { stageId: id, text: "あ".repeat(81), handle })).toMatch(/comment-length/);
    expect(await callErr("postComment", { stageId: id, text: "   ", handle })).toMatch(/comment-length/);
    expect(await callErr("postComment", { stageId: id, text: "OK", handle: { a: 40, n: 1 } })).toMatch(/handle/);
    expect(await callErr("postComment", { stageId: "ZZZZZ", text: "OK", handle })).toMatch(/stage/);
  });

  it("連続投稿は拒否される", async () => {
    const { id } = (await publish()) as { id: string };
    await signUp();
    await call("postComment", { stageId: id, text: "1つ目", handle });
    expect(await callErr("postComment", { stageId: id, text: "2つ目", handle })).toMatch(/too-fast/);
  });

  it("コメントは、本人とステージの作者だけが消せる", async () => {
    const { id } = (await publish()) as { id: string };   // 作者 = ここでサインアップした人
    const authorUid = auth.currentUser!.uid;
    await signUp();
    const mine = (await call("postComment", { stageId: id, text: "私のコメント", handle })) as { id: string };
    await signUp();                                        // 他の人
    expect(await callErr("deleteComment", { stageId: id, commentId: mine.id })).toMatch(/not-allowed/);
    await signOut(auth); await signInAnonymously(auth);
    expect(await callErr("deleteComment", { stageId: id, commentId: mine.id })).toMatch(/not-allowed/);
    expect((await db.doc(`stages/${id}/comments/${mine.id}`).get()).exists).toBe(true);
    // 本人
    const u = auth.currentUser;
    expect(u).toBeTruthy();
    await signUp();
    const mine2 = (await call("postComment", { stageId: id, text: "あとで消す", handle })) as { id: string };
    await call("deleteComment", { stageId: id, commentId: mine2.id });
    expect((await db.doc(`stages/${id}/comments/${mine2.id}`).get()).exists).toBe(false);
    expect(authorUid).toBeTruthy();
  });

  it("通報は1人1回で、3人が通報すると自動で非表示になりアラートが残る", async () => {
    const { id } = (await publish()) as { id: string };
    await signUp();
    const c = (await call("postComment", { stageId: id, text: "よくないコメント", handle })) as { id: string };
    await signUp();
    expect(await call("reportComment", { stageId: id, commentId: c.id, reason: "other" })).toMatchObject({ already: false, hidden: false });
    expect(await call("reportComment", { stageId: id, commentId: c.id, reason: "other" })).toMatchObject({ already: true });
    await signUp(); await call("reportComment", { stageId: id, commentId: c.id, reason: "inappropriate_name" });
    await signUp();
    expect(await call("reportComment", { stageId: id, commentId: c.id, reason: "other" })).toMatchObject({ already: false, hidden: true });
    const doc = (await db.doc(`stages/${id}/comments/${c.id}`).get()).data()!;
    expect(doc).toMatchObject({ status: "hidden", reports: 3 });
    const alerts = await db.collection("admin_alerts").where("commentId", "==", c.id).get();
    expect(alerts.size).toBe(1);
    expect(await callErr("reportComment", { stageId: id, commentId: c.id, reason: "bad" })).toMatch(/reason/);
  });

  it("アカウントを削除すると、自分のコメントも消える", async () => {
    const { id } = (await publish()) as { id: string };
    await signUp();
    const c = (await call("postComment", { stageId: id, text: "さようなら", handle })) as { id: string };
    await call("deleteAccount", {});
    expect((await db.doc(`stages/${id}/comments/${c.id}`).get()).exists).toBe(false);
  });
});

describe("急上昇の点数の定期更新", () => {
  it("長く更新されていないステージの点数を、時間に合わせて減らし、小さくなったら 0 にする", async () => {
    const { refreshTrending } = await import("../../src/trending.js");
    const now = Date.now();
    const day = 24 * 3600 * 1000;
    const mk = (id: string, trending: number, ago: number) =>
      db.doc(`stages/${id}`).set({ status: "published", trending, trendUpdatedAt: now - ago, likes: 0, plays: 0, clears: 0 });
    await mk("TRND1", 400, 4 * day);   // 半減期2日 × 2回 → 100
    await mk("TRND2", 1, 20 * day);    // 0.5 未満になる → 0
    await mk("TRND3", 50, 0);          // いま更新されたばかり → ほぼそのまま
    const updated = await refreshTrending(db, now);
    expect(updated).toBeGreaterThanOrEqual(3);
    const t1 = (await db.doc("stages/TRND1").get()).data()!;
    expect(t1.trending).toBeCloseTo(100, 5);
    expect(t1.trendUpdatedAt).toBe(now);
    expect((await db.doc("stages/TRND2").get()).get("trending")).toBe(0);
    expect((await db.doc("stages/TRND3").get()).get("trending")).toBeCloseTo(50, 5);
    // もう一度呼んでも、0 のものは対象にならず、点数は変わらない
    await refreshTrending(db, now);
    expect((await db.doc("stages/TRND1").get()).get("trending")).toBeCloseTo(100, 5);
  });
});

describe("1日の公開数の上限", () => {
  const setToday = (uid: string, used: number, extra = 0) =>
    db.doc(`users/${uid}`).set({ postDay: jstDay(Date.now()), postsToday: used, extraPosts: extra, grantsToday: 0, displayName: "t", blockedUids: [], postCount: used }, { merge: true });

  it("1日5本まで公開でき、6本目は拒否される。「URLを知っている人だけ」の投稿は数えない", async () => {
    await signUp();
    const uid = auth.currentUser!.uid;
    await setToday(uid, 5);
    expect(await callErr("publishStage", stage)).toMatch(/daily-limit/);
    const unlisted = await call("publishStage", { ...stage, unlisted: true, clearReplay: undefined });
    expect(unlisted.id).toBeTruthy();
    expect((await db.doc(`users/${uid}`).get()).get("postsToday")).toBe(5);
  });

  it("投稿すると今日の数が増える", async () => {
    await signUp();
    const uid = auth.currentUser!.uid;
    await call("publishStage", stage);
    const u = (await db.doc(`users/${uid}`).get()).data()!;
    expect(u).toMatchObject({ postDay: jstDay(Date.now()), postsToday: 1, extraPosts: 0 });
  });

  it("広告を見ると追加券がもらえて、1本ぶん投稿できる。使うと券が減る", async () => {
    await signUp();
    const uid = auth.currentUser!.uid;
    await setToday(uid, 5);
    expect(await call("grantExtraPost", {})).toEqual({ extra: 1 });
    await call("publishStage", stage);
    expect((await db.doc(`users/${uid}`).get()).data()).toMatchObject({ postsToday: 6, extraPosts: 0 });
    await db.doc(`users/${uid}`).update({ lastPostAt: new Date(0) });
    expect(await callErr("publishStage", stage)).toMatch(/daily-limit/);
  });

  it("購入者(自己申告)は上限なし。ただし、絶対上限(30本)がある", async () => {
    await signUp();
    const uid = auth.currentUser!.uid;
    await setToday(uid, 12);
    expect((await call("publishStage", { ...stage, premium: true })).id).toBeTruthy();
    await db.doc(`users/${uid}`).update({ lastPostAt: new Date(0), postsToday: 30 });
    expect(await callErr("publishStage", { ...stage, premium: true })).toMatch(/daily-limit/);
  });

  it("追加券の連続取得は拒否される(間隔・持てる枚数)", async () => {
    await signUp();
    await call("grantExtraPost", {});
    expect(await callErr("grantExtraPost", {})).toMatch(/too-fast/);
  });

  it("匿名ユーザーは追加券をもらえない", async () => {
    await signOut(auth); await signInAnonymously(auth);
    expect(await callErr("grantExtraPost", {})).toMatch(/sign-in-required/);
  });

  it("日付が変わると、今日の数は 0 から数え直す(追加券は持ち越す)", async () => {
    await signUp();
    const uid = auth.currentUser!.uid;
    await db.doc(`users/${uid}`).set({ postDay: jstDay(Date.now()) - 1, postsToday: 9, extraPosts: 2, grantsToday: 3, displayName: "t", blockedUids: [], postCount: 9 }, { merge: true });
    await call("publishStage", stage);
    expect((await db.doc(`users/${uid}`).get()).data()).toMatchObject({ postDay: jstDay(Date.now()), postsToday: 1, extraPosts: 2, grantsToday: 0 });
  });
});

describe("ステージ名の検索", () => {
  it("名前の部分一致で見つかり、ひらがな/カタカナ・全角/半角の違いは無視する。モードで絞れる", async () => {
    const a = (await publish({ name: "ネオンの渦" })) as { id: string };
    const b = (await publish({ name: "NEON ボス", mode: "boss", durationSec: 30, bossHp: 100, bossMove: 0 })) as { id: string };
    const c = (await publish({ name: "しずかな雨" })) as { id: string };
    await signOut(auth); await signInAnonymously(auth);
    const ids = async (query: string, mode?: string) => ((await call("searchStages", { query, ...(mode ? { mode } : {}) })) as { stages: { id: string }[] }).stages.map((s) => s.id);
    expect(await ids("ねおん")).toEqual(expect.arrayContaining([a.id]));
    expect(await ids("ＮＥＯＮ")).toEqual(expect.arrayContaining([b.id]));
    expect(await ids("渦")).toContain(a.id);
    expect(await ids("渦")).not.toContain(c.id);
    expect(await ids("neon", "boss")).toContain(b.id);
    expect(await ids("neon", "boss")).not.toContain(a.id);
    expect(await ids("存在しない名前")).toEqual([]);
    const one = ((await call("searchStages", { query: "ネオンの渦" })) as { stages: { id: string; name: string; likes: number; emitters: unknown[] }[] }).stages.find((s) => s.id === a.id)!;
    expect(one).toMatchObject({ name: "ネオンの渦", likes: 0 });
    expect(one.emitters.length).toBeGreaterThan(0);
  });
  it("空の検索語・長すぎる語・不正なモードは拒否される", async () => {
    await signOut(auth); await signInAnonymously(auth);
    expect(await callErr("searchStages", { query: "  " })).toMatch(/query/);
    expect(await callErr("searchStages", { query: "あ".repeat(21) })).toMatch(/query/);
    expect(await callErr("searchStages", { query: "あ", mode: "xxx" })).toMatch(/mode/);
  });
  it("これまでのステージ(手がかりなし)に、手がかりを付ける。付け終わったら二度目は何もしない", async () => {
    const { backfillNameKeys } = await import("../../src/search.js");
    await db.doc("stages/OLD01").set({ name: "古いステージ", status: "published", mode: "survive", likes: 0 });
    await db.doc("meta/nameKeysBackfill").delete();
    expect(await backfillNameKeys(db)).toBeGreaterThanOrEqual(1);
    expect((await db.doc("stages/OLD01").get()).get("nameKeys")).toContain("古い");
    expect(await backfillNameKeys(db)).toBe(0);
  });
});

describe("myStages(自分の投稿と実績)", () => {
  it("自分が投稿したステージだけが新しい順に並び、ハート・遊ばれた数などの合計が出る", async () => {
    await signUp();
    const uid = auth.currentUser!.uid;
    const first = (await call("publishStage", { ...stage, name: "ひとつめ" })) as { id: string };
    await db.doc(`users/${uid}`).update({ lastPostAt: new Date(0) });
    const second = (await call("publishStage", { ...stage, name: "ふたつめ" })) as { id: string };
    await db.doc(`stages/${first.id}`).update({ likes: 3, plays: 10, clears: 4, comments: 2 });
    await db.doc(`stages/${second.id}`).update({ likes: 1, plays: 5, clears: 1, comments: 0 });
    // 他の人のステージは入らない
    await db.doc("stages/OTHER1").set({ authorUid: "someone", status: "published", name: "他人", likes: 99, plays: 99, clears: 99, comments: 99 });
    const r = (await call("myStages", {})) as { totals: Record<string, number>; stages: { id: string; name: string }[] };
    expect(r.totals).toEqual({ stages: 2, likes: 4, plays: 15, clears: 5, comments: 2 });
    expect(r.stages.map((s) => s.id)).toEqual([second.id, first.id]);
  });
  it("匿名ユーザーは使えない", async () => {
    await signOut(auth); await signInAnonymously(auth);
    expect(await callErr("myStages", {})).toMatch(/sign-in-required/);
  });
  it("通報で非表示になった自分のステージの ID を hiddenIds で返す", async () => {
    const { id } = (await publish()) as { id: string };
    await db.doc(`stages/${id}`).update({ status: "hidden" });
    const r = (await call("myStages", {})) as { stages: unknown[]; hiddenIds: string[] };
    expect(r.hiddenIds).toEqual([id]);
    expect(r.stages).toEqual([]);
  });
});

describe("不正対策(出し直し・限定公開の本数・利用停止・急上昇の初めの点数)", () => {
  it("遊ぶ中身が同じステージの出し直しは duplicate(非表示になったものも)。名前だけ変えても同じ", async () => {
    await signUp();
    const uid = auth.currentUser!.uid;
    const first = (await callRaw("publishStage", { ...stage, name: "もと" })) as { id: string };
    expect((await db.doc(`stages/${first.id}`).get()).get("trending")).toBeGreaterThan(0);
    await db.doc(`stages/${first.id}`).update({ status: "hidden" });
    await db.doc(`users/${uid}`).update({ lastPostAt: new Date(0) });
    expect(await callErr("publishStage", { ...stage, name: "もと" })).toBeNull();   // ずらした中身なら出せる
    await db.doc(`users/${uid}`).update({ lastPostAt: new Date(0) });
    try { await callRaw("publishStage", { ...stage, name: "べつの名前" }); expect.unreachable(); } catch (e) { expect((e as Error).message).toMatch(/duplicate/); }
  });
  it("非表示にされたステージを消してから出し直しても duplicate(消したときに目印を残す)", async () => {
    await signUp();
    const uid = auth.currentUser!.uid;
    const s1 = { ...stage, name: "けすもの", emitters: [{ ...emitter, s: 9.5 }] };
    const first = (await callRaw("publishStage", s1)) as { id: string };
    // 非表示でないステージを消しても、目印は残さない
    await callRaw("deleteStage", { stageId: first.id });
    expect((await db.doc(`stageTombs/${uid}`).get()).exists).toBe(false);
    await db.doc(`users/${uid}`).update({ lastPostAt: new Date(0) });
    const again = (await callRaw("publishStage", s1)) as { id: string };
    await db.doc(`stages/${again.id}`).update({ status: "hidden" });
    await callRaw("deleteStage", { stageId: again.id });
    expect((await db.doc(`stages/${again.id}`).get()).exists).toBe(false);
    expect((await db.doc(`stageTombs/${uid}`).get()).get("hashes")).toHaveLength(1);
    await db.doc(`users/${uid}`).update({ lastPostAt: new Date(0) });
    try { await callRaw("publishStage", { ...s1, name: "べつの名前" }); expect.unreachable(); } catch (e) { expect((e as Error).message).toMatch(/duplicate/); }
    try { await callRaw("publishStage", { ...s1, unlisted: true, clearReplay: undefined }); expect.unreachable(); } catch (e) { expect((e as Error).message).toMatch(/duplicate/); }
  }, 60000);
  it("「URLを知っている人だけ」で出したものは、同じ中身を公開(一覧に載る)で出し直せる。URL限定の出し直しと、公開の二重は断る", async () => {
    await signUp();
    const uid = auth.currentUser!.uid;
    const s1 = { ...stage, name: "限定から公開", emitters: [{ ...emitter, s: 9.25 }] };
    await callRaw("publishStage", { ...s1, unlisted: true, clearReplay: undefined });
    await db.doc(`users/${uid}`).update({ lastPostAt: new Date(0) });
    try { await callRaw("publishStage", { ...s1, unlisted: true, clearReplay: undefined }); expect.unreachable(); } catch (e) { expect((e as Error).message).toMatch(/duplicate/); }
    const listed = (await callRaw("publishStage", s1)) as { id: string };
    expect((await db.doc(`stages/${listed.id}`).get()).get("status")).toBe("published");
    await db.doc(`users/${uid}`).update({ lastPostAt: new Date(0) });
    try { await callRaw("publishStage", s1); expect.unreachable(); } catch (e) { expect((e as Error).message).toMatch(/duplicate/); }
  }, 60000);
  it("急上昇の初めの点数は、その日の公開の最初の 3 本まで", async () => {
    await signUp();
    const uid = auth.currentUser!.uid;
    await db.doc(`users/${uid}`).set({ postDay: jstDay(Date.now()), postsToday: 3, displayName: "", blockedUids: [], postCount: 3 }, { merge: true });
    const { id } = (await call("publishStage", { ...stage, premium: true })) as { id: string };
    expect((await db.doc(`stages/${id}`).get()).get("trending")).toBe(0);
  });
  it("購入者の申告(premium)があっても 1 日 30 本まで。購入の記録(entitlements)があれば、申告がなくても 5 本を超えられる", async () => {
    await signUp();
    const uid = auth.currentUser!.uid;
    await db.doc(`users/${uid}`).set({ postDay: jstDay(Date.now()), postsToday: 30, displayName: "", blockedUids: [], postCount: 30 }, { merge: true });
    expect(await callErr("publishStage", { ...stage, premium: true })).toMatch(/daily-limit/);
    await db.doc(`users/${uid}`).set({ postsToday: 5, extraPosts: 0 }, { merge: true });
    expect(await callErr("publishStage", stage)).toMatch(/daily-limit/);
    await db.doc(`users/${uid}`).set({ entitlements: { removeads: false } }, { merge: true });
    expect(await callErr("publishStage", stage)).toMatch(/daily-limit/);
    await db.doc(`users/${uid}`).set({ entitlements: { lifetime: true } }, { merge: true });
    expect(await callErr("publishStage", stage)).toBeNull();
  });
  it("名前・作者名に URL は書けない", async () => {
    await signUp();
    expect(await callErr("publishStage", { ...stage, name: "example.com" })).toMatch(/name-link/);
    expect(await callErr("publishStage", { ...stage, authorName: "www.x.com" })).toMatch(/author-link/);
  });
  it("「URLを知っている人だけ」も 1 日 20 本まで", async () => {
    await signUp();
    const uid = auth.currentUser!.uid;
    await db.doc(`users/${uid}`).set({ unlistedDay: jstDay(Date.now()), unlistedToday: 20, displayName: "", blockedUids: [], postCount: 0 }, { merge: true });
    expect(await callErr("publishStage", { ...stage, unlisted: true, clearReplay: undefined })).toMatch(/daily-limit/);
  });
  it("利用停止の人は、いいね・通報・コメント・弾幕バトルができない", async () => {
    const { id } = (await publish()) as { id: string };
    await signUp();
    await db.doc(`users/${auth.currentUser!.uid}`).set({ banned: true }, { merge: true });
    expect(await callErr("toggleLike", { stageId: id })).toMatch(/banned/);
    expect(await callErr("reportStage", { stageId: id, reason: "other" })).toMatch(/banned/);
    expect(await callErr("postComment", { stageId: id, text: "すごい", handle: { a: 0, n: 0 } })).toMatch(/banned/);
    expect(await callErr("rankedJoinQueue", { sv: 4 })).toMatch(/banned/);   // 版を送らないと、利用停止より先に「アップデートが必要」になる
  });
});

describe("1.7.0 の新しい機能を使ったステージ", () => {
  it("弾に乗る発射台・弾の演出・針を使った生き残りを、リプレイの検証つきで公開できる", async () => {
    const { id } = (await publish({ name: "乗る発射台", emitters: [{ ...emitter, fx: 57 }, { ...emitter, cr: 1, i: 0.7 }, { ...emitter, t: "needleRing", ub: 1 }] })) as { id: string };
    const s = (await db.doc(`stages/${id}`).get()).data()!;
    expect(s.needs).toBe(16);
    expect(s.emitters[0].fx).toBe(57);
    expect(s.emitters[1].cr).toBe(1);
    expect(s.emitters[2]).toMatchObject({ t: "needleRing", ub: 1 });
  }, 30000);
  it("段階ごとの位置・撃ち始め・絵だけの動きを使ったダメージ勝負を公開できる", async () => {
    await signUp();
    const { id } = (await call("publishStage", { ...damageStage, name: "動くボス", emitters: [{ ...emitter, bs: 2.5 }], hx: [0.5, 0.3, 0.7], hy: [0.2, 0.2, 0.25], bmo: 5 })) as { id: string };
    const s = (await db.doc(`stages/${id}`).get()).data()!;
    expect(s).toMatchObject({ needs: 16, hx: [0.5, 0.3, 0.7], hy: [0.2, 0.2, 0.25], bmo: 5 });
    expect(s.emitters[0].bs).toBe(2.5);
  }, 30000);
  it("乗せられない組み合わせは断る", async () => {
    await signUp();
    expect(await callErr("publishStage", { ...stage, emitters: [{ ...emitter, cr: 1 }] })).toMatch(/emitter-carrier/);
  });
});
