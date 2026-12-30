import { describe, expect, it } from "vitest";
import { awardsFor, bestCrownTitle, crownOfTitle, goldShipsFor, rewardShipOrder } from "../src/titles.js";
import { beamHits, bossPoint, blastHits, burstResume, monthOf, MONTH_GRACE_MS, playedMonth, recentMonth, usesMonth } from "../src/fullsim.js";
import { crossedMilestone, pushLang, pushText, tokyoMonth, PUSH_KINDS, OPT_IN_KINDS, NOEL_2026_TEXTS, notifyNoel2026 } from "../src/notify.js";
import { containsNgWord } from "../src/ngwords/index.js";
import { ID_ALPHABET, isValidShortId, newShortId, normalizeShortId } from "../src/shortId.js";
import { firesInPhase, hasLink, validateComment, validateDisplayName, validatePublish } from "../src/validate.js";
import { addTomb, applyDailyCap, contentHash, initialTrend, isDuplicatePost, MAX_TOMBS, NEW_STAGE_TREND, NEW_STAGE_TREND_PER_DAY, parseResults, readDaily, reportThreshold, RESULT_PLAYS_PER_CALL, RESULT_PLAYS_PER_DAY, RESULT_STAGES_PER_DAY, UNLISTED_DAILY_POSTS, unlistedUsedToday } from "../src/abuse.js";
import { afterGrant, afterPost, checkPost, FREE_DAILY_POSTS, HARD_DAILY_POSTS, jstDay, MAX_EXTRA_TICKETS, readQuota } from "../src/quota.js";
import { pathPosition, validatePath } from "../src/custompath.js";
import { matchesQuery, nameKeys, normalizeName, queryGram, searchKeys } from "../src/search.js";
import { ogpSvg, renderOgp, OGP_HEIGHT, OGP_WIDTH } from "../src/ogp.js";
import { snapshot } from "../src/sim.js";
import { PALETTE, THEME_PALETTES } from "../src/palette.js";
import { inviteStageUrl, isInviteCode, pickLang, renderSharePage } from "../src/share.js";
import { shareIdFromPath } from "../src/shortId.js";

const em = (o: object = {}) => ({ t: "ring", x: 0.5, y: 0.2, s: 0, e: 20, i: 1, c: 16, v: 2, r: 6, k: 0, ph: 0, ...o });
const good = (o: object = {}) => ({
  name: "はじめての渦", authorName: "Koshin", mode: "survive", durationSec: 20, emitters: [em()], clearReplay: "AQIDBAUGBwg=", ...o,
});

describe("validatePublish", () => {
  it("正しい入力を通し、小数を2桁に揃える", () => {
    const r = validatePublish(good({ emitters: [em({ x: 0.333333, v: 1.999 })] }));
    expect(r.ok).toBe(true);
    if (r.ok) { expect(r.stage.emitters[0]!.x).toBe(0.33); expect(r.stage.emitters[0]!.v).toBe(2); }
  });
  it.each([
    ["名前が空", { name: "  " }, "name-length"],
    ["名前が21文字", { name: "あ".repeat(21) }, "name-length"],
    ["作者名が13文字", { authorName: "a".repeat(13) }, "author-length"],
    ["モード不正", { mode: "hard" }, "mode"],
    ["時間が選択肢外", { durationSec: 25 }, "duration"],
    ["発射台なし", { emitters: [] }, "emitter-count"],
    ["発射台41個(1.6.3 から、買えば 40 個まで)", { emitters: Array.from({ length: 41 }, () => em()) }, "emitter-count"],
    ["パターン不正", { emitters: [em({ t: "laser" })] }, "emitter-pattern"],
    ["弾数73(1.6.3 から上限は 72)", { emitters: [em({ c: 73 })] }, "emitter-range"],
    ["縦の位置が画面の外", { emitters: [em({ y: 1.05 })] }, "emitter-range"],
    ["弾数が小数", { emitters: [em({ c: 3.5 })] }, "emitter-range"],
    ["速さ0.05(1.5.4 から下限は 0.1)", { emitters: [em({ v: 0.05 })] }, "emitter-range"],
    ["間隔0.01", { emitters: [em({ i: 0.01 })] }, "emitter-range"],
    ["NaN", { emitters: [em({ x: Number.NaN })] }, "emitter-range"],
    ["開始が時間以降", { emitters: [em({ s: 20 })] }, "emitter-timing"],
    ["終了が開始以前", { emitters: [em({ s: 5, e: 5 })] }, "emitter-timing"],
    ["リプレイなし", { clearReplay: undefined }, "replay"],
    ["リプレイが不正文字", { clearReplay: "!!!!!!!!!!" }, "replay"],
    ["名前にNGワード", { name: "死ね" }, "name-ng-word"],
    ["作者名にNGワード", { authorName: "fuck" }, "author-ng-word"],
  ])("%s は拒否", (_n, patch, error) => {
    const r = validatePublish(good(patch));
    expect(r).toEqual({ ok: false, error });
  });
  it("URLを知っている人だけの投稿(unlisted)は、クリア記録がなくても通る", () => {
    const r = validatePublish(good({ clearReplay: undefined, unlisted: true }));
    expect(r.ok).toBe(true);
    if (r.ok) expect(r.clearReplay).toBeNull();
  });
  it("unlisted でなければ、クリア記録なしは拒否のまま", () => {
    expect(validatePublish(good({ clearReplay: undefined, unlisted: false }))).toEqual({ ok: false, error: "replay" });
  });
  it("ボス: HP は 100〜1000 の 10 刻み(1.6.0 から。50 刻みでない値を使うステージは needs: 14)", () => {
    const boss = { mode: "boss", durationSec: 60, bossMove: 1 };
    const hp400 = validatePublish(good({ ...boss, bossHp: 400 }));
    expect(hp400.ok && (hp400.stage.needs ?? 1) < 14).toBe(true);
    const hp420 = validatePublish(good({ ...boss, bossHp: 420 }));
    expect(hp420.ok && [hp420.stage.bossHp, hp420.stage.needs]).toEqual([420, 14]);
    expect(validatePublish(good({ ...boss, bossHp: 425 }))).toEqual({ ok: false, error: "boss-hp" });
    expect(validatePublish(good({ ...boss, bossHp: 50 }))).toEqual({ ok: false, error: "boss-hp" });
    // ボスの動きは 0〜12(12 = 自機を追う、1.6.0 から)。13 以上・負・小数・文字は拒否
    for (const mv of [3, 4, 5, 6, 7, 8, 9, 10, 11, 12]) expect(validatePublish(good({ ...boss, bossHp: 400, bossMove: mv })).ok).toBe(true);
    for (const bad of [13, 14, -1, 1.5, "2"]) expect(validatePublish(good({ ...boss, bossHp: 400, bossMove: bad }))).toEqual({ ok: false, error: "boss-move" });
  });
  it("オブジェクト以外は拒否", () => {
    expect(validatePublish(null)).toEqual({ ok: false, error: "invalid-data" });
    expect(validatePublish("x")).toEqual({ ok: false, error: "invalid-data" });
  });
});

describe("NGワード", () => {
  it.each(["死ね", "シネ", "し ね", "ＦＵＣＫ", "f u c k", "fvck".replace("v", "u"), "h1tler", "http://example.com", "line:abc", "まんこ"])("%s を検出", (w) => {
    expect(containsNgWord(w)).toBe(true);
  });
  it.each(["はじめての渦", "Classic Pass", "Assassin Dash", "Scunthorpe", "地獄の花火大会", "Spiral 3", "ボスを倒せ"])("%s は通す", (w) => {
    expect(containsNgWord(w)).toBe(false);
  });
});

describe("短縮ID", () => {
  it("紛らわしい文字を含まない", () => {
    for (const c of "01OIL") expect(ID_ALPHABET).not.toContain(c);
    expect(ID_ALPHABET.length).toBe(31);
  });
  it("5文字で、使える文字だけ", () => {
    for (let i = 0; i < 500; i++) { const id = newShortId(); expect(id).toHaveLength(5); expect(isValidShortId(id)).toBe(true); }
  });
  it("検証と正規化", () => {
    expect(isValidShortId("K7X2P")).toBe(true);
    expect(isValidShortId("K7X2")).toBe(false);
    expect(isValidShortId("K7X20")).toBe(false);
    expect(normalizeShortId(" k7x2p ")).toBe("K7X2P");
  });
});

describe("OGP 画像", () => {
  const stage = (validatePublish(good({ name: "地獄の渦 Inferno" })) as { ok: true; stage: never }).stage;
  it("SVG に発射台と弾が入る", () => {
    const svg = ogpSvg(stage, "K7X2P");
    expect(svg).toContain("K7X2P");
    expect(svg).toContain("<circle");
  });
  it("弾の位置を返す", () => {
    expect(snapshot(stage).bullets.length).toBeGreaterThan(10);
  });
  it("PNG は 1200×630", () => {
    const png = renderOgp(stage, "K7X2P");
    expect(png.subarray(1, 4).toString()).toBe("PNG");
    expect(png.readUInt32BE(16)).toBe(OGP_WIDTH);
    expect(png.readUInt32BE(20)).toBe(OGP_HEIGHT);
  });
  it("ボス戦もPNGにできる", () => {
    const b = (validatePublish(good({ mode: "boss", durationSec: 60, bossHp: 400, bossMove: 1 })) as { ok: true; stage: never }).stage;
    expect(renderOgp(b, "ABCDE").length).toBeGreaterThan(1000);
  });
});

describe("共有ページ", () => {
  const stage = { name: "<b>渦</b>", authorName: "A&B", mode: "survive" as const, durationSec: 20, bossHp: null, plays: 10, clears: 4, likes: 2 };
  it("OGP タグと、HTML エスケープ", () => {
    const { status, html } = renderSharePage({ id: "K7X2P", stage, lang: "ja", origin: "https://ex.test", appStoreUrl: "https://apps.apple.com/x", openUrl: "danmakumaker://s/K7X2P", appId: "123" });
    expect(status).toBe(200);
    for (const tag of ['property="og:title"', 'property="og:description"', 'property="og:image" content="https://ex.test/og/K7X2P.png"', 'name="twitter:card" content="summary_large_image"']) expect(html).toContain(tag);
    expect(html).not.toContain("<b>渦</b>");
    expect(html).toContain("&lt;b&gt;渦&lt;/b&gt;");
    expect(html).toContain("40%");
    expect(html).toContain('<html lang="ja">');
  });
  it("英語", () => {
    const { html } = renderSharePage({ id: "K7X2P", stage, lang: "en", origin: "https://ex.test", appStoreUrl: "u", openUrl: "o", appId: "1" });
    expect(html).toContain('<html lang="en">');
    expect(html).toContain("Clear rate");
  });
  it("ステージIDの表示と、アプリで開くボタン・帯", () => {
    const { html } = renderSharePage({ id: "K7X2P", stage, lang: "ja", origin: "https://ex.test", appStoreUrl: "https://apps.apple.com/x", openUrl: "danmakumaker://s/K7X2P", appId: "123" });
    expect(html).toContain('<b id="sid">K7X2P</b>');
    expect(html).toContain("ステージID");
    // アプリ専用の URL で開く(Universal Links は同じサイトの中や転送では働かない)
    expect(html).toContain('class="btn primary" href="danmakumaker://s/K7X2P">アプリで遊ぶ');
    expect(html).toContain('class="btn sub" href="https://apps.apple.com/x"');
    // Safari の「開く」の帯。開くと共有ページの URL がアプリに渡り、今の版のアプリでもそのステージが開く
    expect(html).toContain('<meta name="apple-itunes-app" content="app-id=123, app-argument=https://ex.test/s/K7X2P">');
  });
  it("クリア条件ごとに札の色が違う(ダメージ勝負はボスと別の色)", () => {
    const badge = (mode: "survive" | "boss" | "damage" | "sequence") =>
      renderSharePage({ id: "K7X2P", stage: { ...stage, mode, bossHp: 100 }, lang: "ja", origin: "https://ex.test", appStoreUrl: "u", openUrl: "o", appId: "1" }).html.match(/<span class="badge ?([a-z]*)">/)?.[1];
    expect(badge("survive")).toBe("");
    expect(badge("boss")).toBe("boss");
    expect(badge("damage")).toBe("damage");
    expect(badge("sequence")).toBe("sequence");
  });
  it("招待コードつきの共有リンク: App Store ボタンを招待リンク経由にする", () => {
    expect(isInviteCode("ABCD2345")).toBe(true);
    for (const bad of ["ABCD234", "ABCD23450", "ABCD2340", "abcd2345", "ABCD-345", ""]) expect(isInviteCode(bad)).toBe(false);
    const u = inviteStageUrl("ABCD2345", "K7X2P");
    expect(u).toBe("https://danmaku-maker.onelink.me/F1m3?deep_link_value=stage&deep_link_sub1=ABCD2345&deep_link_sub2=K7X2P");
    const { html } = renderSharePage({ id: "K7X2P", stage, lang: "ja", origin: "https://ex.test", appStoreUrl: u, openUrl: "o", appId: "1" });
    expect(html).toContain('class="btn sub" href="https://danmaku-maker.onelink.me/F1m3?deep_link_value=stage&amp;deep_link_sub1=ABCD2345&amp;deep_link_sub2=K7X2P"');
  });
  it("存在しないステージは 404", () => {
    const { status, html } = renderSharePage({ id: "ZZZZZ", stage: null, lang: "ja", origin: "https://ex.test", appStoreUrl: "u", openUrl: "o", appId: "1" });
    expect(status).toBe(404);
    expect(html).toContain("見つかりません");
    expect(html).toContain("noindex");
  });
  it("言語の選択", () => {
    expect(pickLang("ja-JP,ja;q=0.9,en;q=0.8")).toBe("ja");
    expect(pickLang("en-US,en;q=0.9")).toBe("en");
    expect(pickLang("fr")).toBe("en");
    expect(pickLang(undefined)).toBe("en");
    expect(pickLang("en", "ja")).toBe("ja");
  });
});


describe("validatePublish: ダメージ勝負・ライフ・新しいパターン", () => {
  it("ダメージ勝負は HP なし・ボスの動きあり", () => {
    const r = validatePublish(good({ mode: "damage", durationSec: 60, bossMove: 2 }));
    expect(r.ok).toBe(true);
    if (r.ok) { expect(r.stage.bossHp).toBeNull(); expect(r.stage.bossMove).toBe(2); }
    expect(validatePublish(good({ mode: "damage", durationSec: 20, bossMove: 0 }))).toEqual({ ok: false, error: "duration" });
    expect(validatePublish(good({ mode: "damage", durationSec: 60 }))).toEqual({ ok: false, error: "boss-move" });
  });
  it("ライフ制・HP制を受け付け、標準(ライフ1)は保存しない", () => {
    const hp = validatePublish(good({ lifeMode: "hp", lifeCount: 10 }));
    expect(hp.ok && hp.stage.lifeMode).toBe("hp");
    expect(hp.ok && hp.stage.lifeCount).toBe(10);
    const lives = validatePublish(good({ lifeMode: "lives", lifeCount: 3 }));
    expect(lives.ok && lives.stage.lifeCount).toBe(3);
    const std = validatePublish(good({ lifeMode: "lives", lifeCount: 1 }));
    expect(std.ok && std.stage.lifeMode).toBeUndefined();
    const none = validatePublish(good());
    expect(none.ok && "lifeMode" in none.stage).toBe(false);
  });
  it.each([
    ["ライフが6", { lifeMode: "lives", lifeCount: 6 }, "life-count"],
    ["HPが2", { lifeMode: "hp", lifeCount: 2 }, "life-count"],
    ["HPが21", { lifeMode: "hp", lifeCount: 21 }, "life-count"],
    ["方式が不正", { lifeMode: "god", lifeCount: 3 }, "life-mode"],
    ["方式なしで数だけ", { lifeCount: 3 }, "life-count"],
    ["小数", { lifeMode: "lives", lifeCount: 2.5 }, "life-count"],
  ])("%s は拒否", (_n, over, err) => {
    expect(validatePublish(good(over))).toEqual({ ok: false, error: err });
  });
  it.each(["sideL", "sideR", "corner"])("新しいパターン %s を受け付ける", (t) => {
    expect(validatePublish(good({ emitters: [em({ t })] })).ok).toBe(true);
  });
  it("OGP 画像の生成も新しいモード・パターンで動く", () => {
    const r = validatePublish(good({ mode: "damage", durationSec: 60, bossMove: 1, emitters: [em({ t: "corner" }), em({ t: "sideL" })] }));
    if (!r.ok) throw new Error("invalid");
    expect(ogpSvg(r.stage, "ABCDE")).toContain("<svg");
  });
});


describe("validateComment", () => {
  it("空白をそろえて通す", () => {
    expect(validateComment("  むずい  けど  好き ")).toEqual({ ok: true, text: "むずい けど 好き" });
    expect(validateComment("あ".repeat(80)).ok).toBe(true);
  });
  it.each([
    ["空", "", "comment-length"],
    ["空白だけ", "  \n ", "comment-length"],
    ["81文字", "あ".repeat(81), "comment-length"],
    ["数字ではない", 123, "comment-length"],
    ["NGワード", "しね", "comment-ng-word"],
    ["URL(https)", "見て https://a.example/x", "comment-link"],
    ["URL(www)", "www.example.com", "comment-link"],
    ["ドメイン", "example.com へどうぞ", "comment-link"],
    ["//", "a//b", "comment-link"],
  ])("%s は拒否", (_n, text, err) => {
    expect(validateComment(text)).toEqual({ ok: false, error: err });
  });
  it("ふつうの文や顔文字は通る", () => {
    expect(validateComment("やっと倒せた！！(^o^) 3.5秒はやい").ok).toBe(true);
  });
  it("改行は残す(1.3.0)。空行は続けて1つまで、最初と最後の空行は消す", () => {
    expect(validateComment("  むずい\n\n\nけど  好き \n\n")).toEqual({ ok: true, text: "むずい\n\nけど 好き" });
    expect(validateComment("\r\n1行目\r\n2行目")).toEqual({ ok: true, text: "1行目\n2行目" });
    expect(validateComment("1\n2\n3\n4\n5").ok).toBe(true);
    expect(validateComment("1\n2\n3\n4\n5\n6")).toEqual({ ok: false, error: "comment-length" });
  });
  it("改行をまたいだ NG ワード・URL も拒否する", () => {
    expect(validateComment("し\nね")).toEqual({ ok: false, error: "comment-ng-word" });
    expect(validateComment("example\n.com")).toEqual({ ok: false, error: "comment-link" });
  });
});

describe("撃つ段階(firesInPhase)", () => {
  it("0 は全部、1〜3 はその段階だけ、12・13・23 は2つの段階", () => {
    const on = (ph: number) => [1, 2, 3].filter((p) => firesInPhase(ph, p));
    expect([0, 1, 2, 3, 12, 13, 23].map(on)).toEqual([[1, 2, 3], [1], [2], [3], [1, 2], [1, 3], [2, 3]]);
  });
});

describe("ステージの説明(desc、1.3.0)", () => {
  it("なし・空は入れない。改行は残し、200文字・10行まで", () => {
    const none = validatePublish(good());
    expect(none.ok && "desc" in none.stage).toBe(false);
    const empty = validatePublish(good({ desc: " \n " }));
    expect(empty.ok && "desc" in empty.stage).toBe(false);
    const d = validatePublish(good({ desc: "  第2段階が\n本番です  " }));
    expect(d.ok && d.stage.desc).toBe("第2段階が\n本番です");
    expect(validatePublish(good({ desc: "あ".repeat(200) })).ok).toBe(true);
    expect(validatePublish(good({ desc: "あ".repeat(201) }))).toEqual({ ok: false, error: "desc-length" });
    expect(validatePublish(good({ desc: Array(11).fill("a").join("\n") }))).toEqual({ ok: false, error: "desc-length" });
    expect(validatePublish(good({ desc: 3 }))).toEqual({ ok: false, error: "desc-length" });
  });
  it("NGワードとURLは拒否", () => {
    expect(validatePublish(good({ desc: "しね" }))).toEqual({ ok: false, error: "desc-ng-word" });
    expect(validatePublish(good({ desc: "https://a.example" }))).toEqual({ ok: false, error: "desc-link" });
    // 名前・作者名・段階の名前にも URL は書けない(全角の点などで書いたものも)
    expect(validatePublish(good({ name: "見てexample.com" }))).toEqual({ ok: false, error: "name-link" });
    expect(validatePublish(good({ name: "www．example．ｓｈｏｐ" }))).toEqual({ ok: false, error: "name-link" });
    expect(validatePublish(good({ authorName: "https://x" }))).toEqual({ ok: false, error: "author-link" });
    expect(validatePublish(good({ authorName: "abc.jp" }))).toEqual({ ok: false, error: "author-link" });
    expect(validatePublish(good({ mode: "boss", durationSec: 60, bossHp: 400, bossMove: 0, phaseInfo: [{ n: "a.com" }, {}, {}] }))).toEqual({ ok: false, error: "phase-link" });
    expect(validatePublish(good({ name: "弾幕1.5倍" })).ok).toBe(true);   // ふつうの点は通る
  });
  it("説明だけでは、必要な版(needs)は上がらない(古いアプリは読み飛ばす)", () => {
    const d = validatePublish(good({ desc: "説明" }));
    expect(d.ok && "needs" in d.stage).toBe(false);
  });
});


describe("validatePublish: 出す場所(p)", () => {
  it("ボス戦では好きな場所を指定でき、標準(0)は保存しない", () => {
    const r = validatePublish(good({ mode: "boss", durationSec: 60, bossHp: 400, bossMove: 1, emitters: [em({ p: 1, x: 0.2, y: 0.5 }), em({ p: 0 }), em()] }));
    expect(r.ok).toBe(true);
    if (r.ok) { expect(r.stage.emitters[0]!.p).toBe(1); expect("p" in r.stage.emitters[1]!).toBe(false); expect("p" in r.stage.emitters[2]!).toBe(false); }
  });
  it("生き残りでは指定できない・範囲外は拒否", () => {
    expect(validatePublish(good({ emitters: [em({ p: 1 })] }))).toEqual({ ok: false, error: "emitter-point" });
    expect(validatePublish(good({ mode: "boss", durationSec: 60, bossHp: 400, bossMove: 1, emitters: [em({ p: 2 })] }))).toEqual({ ok: false, error: "emitter-range" });
  });
  it("時間無制限(0)はボス戦だけ", () => {
    expect(validatePublish(good({ mode: "boss", durationSec: 0, bossHp: 400, bossMove: 1 })).ok).toBe(true);
    expect(validatePublish(good({ mode: "survive", durationSec: 0 }))).toEqual({ ok: false, error: "duration" });
    expect(validatePublish(good({ mode: "damage", durationSec: 0, bossMove: 0 }))).toEqual({ ok: false, error: "duration" });
  });
  it("追尾弾を受け付ける", () => {
    expect(validatePublish(good({ emitters: [em({ t: "homing" })] })).ok).toBe(true);
  });
});


describe("validatePublish: BGM", () => {
  it("選んだ曲を保存し、モードごとの標準と同じ指定は保存しない", () => {
    const r = validatePublish(good({ bgm: 3 }));
    expect(r.ok && r.stage.bgm).toBe(3);
    const std = validatePublish(good({ bgm: 0 }));
    expect(std.ok && "bgm" in std.stage).toBe(false);
    const boss = validatePublish(good({ mode: "boss", durationSec: 60, bossHp: 400, bossMove: 1, bgm: 1 }));
    expect(boss.ok && "bgm" in boss.stage).toBe(false);
    const boss0 = validatePublish(good({ mode: "boss", durationSec: 60, bossHp: 400, bossMove: 1, bgm: 0 }));
    expect(boss0.ok && boss0.stage.bgm).toBe(0);
    expect(validatePublish(good()).ok && "bgm" in (validatePublish(good()) as { stage: object }).stage).toBe(false);
  });
  it("竜王の曲(5・6)は選べる(1.4.0)", () => {
    for (const b of [5, 6]) { const r = validatePublish(good({ bgm: b })); expect(r.ok && r.stage.bgm).toBe(b); }
  });
  it("クリスマスの曲 7 は通す(1.5.0)。needs は付けない(古い版は、いつもの曲で鳴らす)", () => {
    const r = validatePublish(good({ bgm: 7 }));
    expect(r.ok && [r.stage.bgm, r.stage.needs]).toEqual([7, undefined]);
  });
  it.each([[8], [-1], [1.5], ["a"]])("範囲外 %s は拒否", (b) => {
    expect(validatePublish(good({ bgm: b }))).toEqual({ ok: false, error: "bgm" });
  });
});


describe("validatePublish: 見た目と発射位置の予告", () => {
  it("ステージの見た目を保存し、標準(classic)は保存しない", () => {
    const r = validatePublish(good({ themeBullets: "sakura", themeBackground: "ocean", themeShip: "classic" }));
    expect(r.ok && r.stage.themeBullets).toBe("sakura");
    expect(r.ok && r.stage.themeBackground).toBe("ocean");
    expect(r.ok && "themeShip" in r.stage).toBe(false);
    const rw = validatePublish(good({ themeBullets: "gold", themeBackground: "neon", themeShip: "rainbow" }));
    expect(rw.ok && rw.stage.themeBullets).toBe("gold");
    expect(rw.ok && rw.stage.themeShip).toBe("rainbow");
    // クリスマスのテーマ(1.5.0)。needs は付けない(古い版は標準の見た目で読む)
    const xm = validatePublish(good({ themeBullets: "xmas", themeBackground: "xmas" }));
    expect(xm.ok && [xm.stage.themeBullets, xm.stage.themeBackground, xm.stage.needs]).toEqual(["xmas", "xmas", undefined]);
    expect(validatePublish(good({ themeBullets: "galaxy" }))).toEqual({ ok: false, error: "theme" });
    expect(validatePublish(good({ themeShip: 3 }))).toEqual({ ok: false, error: "theme" });
  });
  it("予告を出さない設定は、生き残りだけで、trueだけ保存する", () => {
    const r = validatePublish(good({ hideMarkers: true }));
    expect(r.ok && r.stage.hideMarkers).toBe(true);
    const f = validatePublish(good({ hideMarkers: false }));
    expect(f.ok && "hideMarkers" in f.stage).toBe(false);
    expect(validatePublish(good({ mode: "boss", durationSec: 60, bossHp: 400, bossMove: 0, hideMarkers: true }))).toEqual({ ok: false, error: "markers" });
    expect(validatePublish(good({ hideMarkers: "yes" }))).toEqual({ ok: false, error: "markers" });
  });
  it("OGP 画像が、ステージの見た目の色で描かれる", () => {
    const r = validatePublish(good({ themeBullets: "sakura", themeBackground: "aurora" }));
    if (!r.ok) throw new Error("invalid");
    const svg = ogpSvg(r.stage, "ABCDE");
    expect(svg).toContain("#07120f");
    expect(svg).not.toContain("#0a0818\" stroke");
  });
});


describe("validatePublish: 連戦(場面)", () => {
  const waveSurvive = (o: object = {}) => ({ kind: "survive", durationSec: 20, emitters: [em({ e: 20 })], ...o });
  const waveBoss = (o: object = {}) => ({ kind: "boss", durationSec: 60, bossHp: 400, bossMove: 1, emitters: [em()], ...o });
  const seq = (waves: unknown[], over: object = {}) => ({
    name: "連戦", authorName: "K", mode: "sequence", durationSec: 0, emitters: [], waves, clearReplay: "AQIDBAUGBwg=", ...over,
  });
  const total = (n: number, d: number) => d + 2 * (n - 1);

  it("場面の発射台も40個まで(1.6.3 から。17個以上は needs: 15)。9個以上の場面があれば needs: 6(1.4.1 以降が必要)", () => {
    const ems = (n: number) => Array.from({ length: n }, () => em({ e: 20 }));
    const r = validatePublish(seq([waveSurvive({ emitters: ems(16) }), waveBoss()], { durationSec: total(2, 20 + 60) }));
    expect(r.ok && [r.stage.waves![0]!.emitters.length, r.stage.needs]).toEqual([16, 6]);
    const eight = validatePublish(seq([waveSurvive({ emitters: ems(8) }), waveBoss()], { durationSec: total(2, 20 + 60) }));
    expect(eight.ok && "needs" in eight.stage).toBe(false);
    const many = validatePublish(seq([waveSurvive({ emitters: ems(17) }), waveBoss()], { durationSec: total(2, 20 + 60) }));
    expect(many.ok && many.stage.needs).toBe(15);
    expect(validatePublish(seq([waveSurvive({ emitters: ems(41) })], { durationSec: 20 }))).toEqual({ ok: false, error: "emitter-count" });
  });

  it("ボスに触れるとダメージは、ボスの場面だけ付けられ、そのステージは needs: 3", () => {
    const r = validatePublish(seq([waveSurvive(), waveBoss({ bodyHit: true })], { durationSec: total(2, 20 + 60) }));
    expect(r.ok && [r.stage.waves![1]!.bodyHit, r.stage.needs]).toEqual([true, 3]);
    expect(validatePublish(seq([waveSurvive({ bodyHit: true }), waveBoss()], { durationSec: total(2, 20 + 60) }))).toEqual({ ok: false, error: "wave-look" });
  });

  it("正しい連戦(雑魚 → 中ボス → 大ボス)を通し、合計の時間が一致している", () => {
    const waves = [waveSurvive(), waveBoss({ durationSec: 30, bossHp: 200 }), waveBoss({ durationSec: 90, bossHp: 800, warning: true, defeat: 3 })];
    const r = validatePublish(seq(waves, { durationSec: total(3, 20 + 30 + 90) }));
    expect(r.ok).toBe(true);
    if (r.ok) {
      expect(r.stage.waves).toHaveLength(3);
      expect(r.stage.waves![2]!.warning).toBe(true);
      expect(r.stage.waves![2]!.defeat).toBe(3);
      expect(r.stage.emitters).toEqual([]);
    }
  });
  it("合計の時間が合わない・場面が0または7つ・不正な種類は拒否", () => {
    expect(validatePublish(seq([waveSurvive()], { durationSec: 21 }))).toEqual({ ok: false, error: "duration" });
    expect(validatePublish(seq([]))).toEqual({ ok: false, error: "wave-count" });
    expect(validatePublish(seq(Array.from({ length: 7 }, () => waveSurvive()), { durationSec: 140 + 12 }))).toEqual({ ok: false, error: "wave-count" });
    expect(validatePublish(seq([{ ...waveSurvive(), kind: "x" }], { durationSec: 20 }))).toEqual({ ok: false, error: "wave-kind" });
  });
  it("場面ごとの範囲を検証する(時間・HP・生き残りにHP、警告は、ボスだけ)", () => {
    expect(validatePublish(seq([waveSurvive({ durationSec: 25 })], { durationSec: 25 }))).toEqual({ ok: false, error: "wave-duration" });
    expect(validatePublish(seq([waveBoss({ durationSec: 0 })], { durationSec: 0 }))).toEqual({ ok: false, error: "wave-duration" });
    expect(validatePublish(seq([waveBoss({ bossHp: 425 })], { durationSec: 60 }))).toEqual({ ok: false, error: "wave-boss-hp" });
    expect(validatePublish(seq([waveSurvive({ bossHp: 400 })], { durationSec: 20 }))).toEqual({ ok: false, error: "wave-boss-hp" });
    expect(validatePublish(seq([waveSurvive({ warning: true })], { durationSec: 20 }))).toEqual({ ok: false, error: "wave-warning" });
    expect(validatePublish(seq([waveSurvive({ defeat: 2 })], { durationSec: 20 }))).toEqual({ ok: false, error: "wave-defeat" });
    expect(validatePublish(seq([waveBoss({ defeat: 9 })], { durationSec: 60 }))).toEqual({ ok: false, error: "wave-defeat" });
  });
  it("爆発(標準)の指定は保存しない。生き残りの場面では、好きな場所からの発射は使えない", () => {
    const r = validatePublish(seq([waveBoss({ defeat: 1 })], { durationSec: 60 }));
    expect(r.ok && "defeat" in r.stage.waves![0]!).toBe(false);
    expect(validatePublish(seq([waveSurvive({ emitters: [em({ p: 1 })] })], { durationSec: 20 }))).toEqual({ ok: false, error: "emitter-point" });
    expect(validatePublish(seq([waveBoss({ emitters: [em({ p: 1 })] })], { durationSec: 60 })).ok).toBe(true);
  });
  it("連戦以外に waves をつけたら拒否。連戦の外側の発射台は空であること", () => {
    expect(validatePublish(good({ waves: [waveSurvive()] }))).toEqual({ ok: false, error: "waves" });
    expect(validatePublish(seq([waveSurvive()], { durationSec: 20, emitters: [em()] }))).toEqual({ ok: false, error: "emitter-count" });
  });
  it("ボス戦・ダメージ勝負の警告と、ボス戦の撃破の演出", () => {
    const b = validatePublish(good({ mode: "boss", durationSec: 60, bossHp: 400, bossMove: 1, bossWarning: true, bossDefeat: 4 }));
    expect(b.ok && b.stage.bossWarning).toBe(true);
    expect(b.ok && b.stage.bossDefeat).toBe(4);
    const std = validatePublish(good({ mode: "boss", durationSec: 60, bossHp: 400, bossMove: 1, bossDefeat: 1 }));
    expect(std.ok && "bossDefeat" in std.stage).toBe(false);
    expect(validatePublish(good({ bossWarning: true }))).toEqual({ ok: false, error: "warning" });
    expect(validatePublish(good({ mode: "damage", durationSec: 60, bossMove: 0, bossDefeat: 2 }))).toEqual({ ok: false, error: "defeat" });
  });
  it("連戦のOGP画像と共有ページが作れる", () => {
    const r = validatePublish(seq([waveSurvive(), waveBoss()], { durationSec: total(2, 80) }));
    if (!r.ok) throw new Error("invalid");
    expect(ogpSvg(r.stage, "ABCDE")).toContain("WAVES");
    const html = renderSharePage({ id: "ABCDE", stage: { ...r.stage, plays: 0, clears: 0, likes: 0 } as never, lang: "ja", origin: "https://x.example", appStoreUrl: "https://a.example", openUrl: "o", appId: "1" });
    expect(html.status).toBe(200);
    expect(html.html).toContain("連戦 2場面");
  });
});

describe("撃ち方・ボスの大きさと見た目・雑魚・パターンの回転", () => {
  const boss = (o: object = {}) => good({ mode: "boss", durationSec: 60, bossHp: 300, bossMove: 0, emitters: [em({ ph: 0 })], ...o });

  it("撃ち方はステージに入る。標準は入れない。知らない値は拒否", () => {
    const a = validatePublish(good({ shot: "heavy" }));
    expect(a.ok && a.stage.shot).toBe("heavy");
    const b = validatePublish(good({ shot: "standard" }));
    expect(b.ok && "shot" in b.stage).toBe(false);
    expect(validatePublish(good({ shot: "laser" }))).toEqual({ ok: false, error: "shot" });
  });

  it("発射間隔は15秒まで(以前は2秒まで)。弾の形(くの字=1・丸=2)は見た目だけで、標準(未指定・0)は入れない", () => {
    const at = (o: object) => validatePublish(good({ emitters: [em(o)] }));
    const slow = at({ i: 15 });
    expect(slow.ok && slow.stage.emitters[0]!.i).toBe(15);
    expect(at({ i: 2.5 }).ok).toBe(true);
    for (const bad of [15.01, 16, 0.04, 0]) expect(at({ i: bad })).toEqual({ ok: false, error: "emitter-range" });
    const hook = at({ sh: 1 });
    expect(hook.ok && hook.stage.emitters[0]!.sh).toBe(1);
    const round = at({ sh: 2 });
    expect(round.ok && round.stage.emitters[0]!.sh).toBe(2);
    for (const none of [0, undefined, null]) {
      const r = at({ sh: none });
      expect(r.ok && "sh" in r.stage.emitters[0]!).toBe(false);
    }
    // 3(棒)は 1.4.2 から正しい値
    const bar = at({ sh: 3 });
    expect(bar.ok && bar.stage.emitters[0]!.sh).toBe(3);
    for (const bad of [4, -1, 1.5, "1"]) expect(at({ sh: bad })).toEqual({ ok: false, error: "emitter-range" });
  });

  it("毎日のごほうびの演出は、種類ごとに1つまで受け付け、種類の順に並べる。称号・範囲外・重複は拒否", () => {
    const a = validatePublish(good({ rewardFx: [13, 6] }));   // オーラ(13)・火花(6)
    expect(a.ok && a.stage.rewardFx).toEqual([6, 13]);
    const none = validatePublish(good({ rewardFx: [] }));
    expect(none.ok && "rewardFx" in none.stage).toBe(false);
    const plain = validatePublish(good({}));
    expect(plain.ok && "rewardFx" in plain.stage).toBe(false);
    for (const bad of [[4], [365], [-1], [1.5], ["1"], [5, 10], [0, 1, 2, 3, 8], "abc", 3]) {
      expect(validatePublish(good({ rewardFx: bad }))).toEqual({ ok: false, error: "reward-fx" });
    }
  });

  it("一覧のプレビュー: 開始秒は長さの30%まで(切り捨て)。0と未指定は入れない。「見せない」と同時には指定できない", () => {
    const a = validatePublish(good({ durationSec: 20, previewStart: 6 }));   // 20秒の30% = 6秒
    expect(a.ok && a.stage.previewStart).toBe(6);
    for (const v of [0, undefined, null]) {
      const r = validatePublish(good({ durationSec: 20, previewStart: v }));
      expect(r.ok && "previewStart" in r.stage).toBe(false);
    }
    const c = validatePublish(good({ durationSec: 10, previewStart: 3 }));   // 10秒の30% = 3秒
    expect(c.ok && c.stage.previewStart).toBe(3);
    for (const bad of [7, -1, 1.5, "3", NaN]) {
      expect(validatePublish(good({ durationSec: 20, previewStart: bad }))).toEqual({ ok: false, error: "preview" });
    }
    const n = validatePublish(good({ noPreview: true }));
    expect(n.ok && n.stage.noPreview).toBe(true);
    const off = validatePublish(good({ noPreview: false }));
    expect(off.ok && "noPreview" in off.stage).toBe(false);
    expect(validatePublish(good({ noPreview: "yes" }))).toEqual({ ok: false, error: "preview" });
    expect(validatePublish(good({ noPreview: true, previewStart: 3 }))).toEqual({ ok: false, error: "preview" });
  });

  it("ボスの大きさ(小・大)と見た目を受け付け、標準(中・見た目0)は入れない", () => {
    const a = validatePublish(boss({ bossSize: 0, bossLook: 3, mooks: 2, mookLook: 4 }));
    expect(a.ok && [a.stage.bossSize, a.stage.bossLook, a.stage.mooks, a.stage.mookLook]).toEqual([0, 3, 2, 4]);
    const b = validatePublish(boss({ bossSize: 1, bossLook: 0 }));
    expect(b.ok && ("bossSize" in b.stage || "bossLook" in b.stage)).toBe(false);
  });

  it("ボスのないステージには、ボスの大きさ・見た目は付けられない。範囲外も拒否", () => {
    expect(validatePublish(good({ bossSize: 2 }))).toEqual({ ok: false, error: "look" });
    expect(validatePublish(good({ bossLook: 2 }))).toEqual({ ok: false, error: "look" });
    expect(validatePublish(boss({ bossSize: 3 }))).toEqual({ ok: false, error: "look" });
    expect(validatePublish(boss({ bossLook: 16 }))).toEqual({ ok: false, error: "look" });   // 14 はサンタ娘(1.5.0)、15 は羊王(1.8.0)
    expect(validatePublish(good({ mookLook: 2 }))).toEqual({ ok: false, error: "look" });   // 雑魚を出さないのに、見た目だけは付けられない
    // 買うセットの雑魚の見た目(5〜8。1.5.0)は通す。9 以上は通さない。needs は付けない(古い版は標準の見た目で遊べる)
    const x = validatePublish(boss({ mooks: 1, mookLook: 8 }));
    expect(x.ok && [x.stage.mookLook, x.stage.needs]).toEqual([8, undefined]);
    expect(validatePublish(boss({ mooks: 1, mookLook: 9 }))).toEqual({ ok: false, error: "look" });
  });

  it("雑魚を倒せる設定(1.2.0)は、雑魚を出すときだけ受け付ける。そのステージは 1.2.0 以降が必要", () => {
    const ok = validatePublish(good({ mooks: 1, mooksBreakable: true }));
    expect(ok.ok && [ok.stage.mooksBreakable, ok.stage.needs]).toEqual([true, 2]);
    const off = validatePublish(good({ mooks: 1, mooksBreakable: false }));
    expect(off.ok && ["mooksBreakable" in off.stage, "needs" in off.stage]).toEqual([false, false]);
    expect(validatePublish(good({ mooksBreakable: true }))).toEqual({ ok: false, error: "look" });
    expect(validatePublish(good({ mooks: 1, mooksBreakable: "yes" }))).toEqual({ ok: false, error: "look" });
  });

  it("雑魚を倒すのに当てる回数は 1〜50 の整数。倒せるときだけ。標準の 20 は保存しない", () => {
    const one = validatePublish(good({ mooks: 1, mooksBreakable: true, mookHits: 1 }));
    expect(one.ok && [one.stage.mookHits, one.stage.needs]).toEqual([1, 2]);
    const max = validatePublish(good({ mooks: 1, mooksBreakable: true, mookHits: 50 }));
    expect(max.ok && max.stage.mookHits).toBe(50);
    const std = validatePublish(good({ mooks: 1, mooksBreakable: true, mookHits: 20 }));
    expect(std.ok && "mookHits" in std.stage).toBe(false);
    for (const bad of [0, 51, 2.5, "3"]) {
      expect(validatePublish(good({ mooks: 1, mooksBreakable: true, mookHits: bad }))).toEqual({ ok: false, error: "look" });
    }
    expect(validatePublish(good({ mooks: 1, mookHits: 3 }))).toEqual({ ok: false, error: "look" });   // 倒せないのに回数だけは付けられない
  });

  it("ステージの自機(ドット絵)は ID の形だけ確かめて残す(持っているかは publishStage で確かめる)", () => {
    const ok = validatePublish(good({ shipSkin: "ace_gold" }));
    expect(ok.ok && ok.stage.shipSkin).toBe("ace_gold");
    expect(validatePublish(good({ shipSkin: "Ace Gold" }))).toEqual({ ok: false, error: "look" });
    expect(validatePublish(good({ shipSkin: 3 }))).toEqual({ ok: false, error: "look" });
    const none = validatePublish(good());
    expect(none.ok && "shipSkin" in none.stage).toBe(false);
  });

  it("雑魚を全部倒したらクリア/次へ は、耐える場面で倒せる雑魚がいるときだけ", () => {
    const ok = validatePublish(good({ mooks: 1, mooksBreakable: true, mooksClear: true }));
    expect(ok.ok && [ok.stage.mooksClear, ok.stage.needs]).toEqual([true, 2]);
    const off = validatePublish(good({ mooks: 1, mooksBreakable: true, mooksClear: false }));
    expect(off.ok && "mooksClear" in off.stage).toBe(false);
    expect(validatePublish(good({ mooks: 1, mooksClear: true }))).toEqual({ ok: false, error: "look" });   // 倒せないのに
    expect(validatePublish(good({ mooks: 1, mooksBreakable: true, mooksClear: "yes" }))).toEqual({ ok: false, error: "look" });
  });

  it("キャラクターのボス(堕天使など)も、1.2.0 から動き・位置・大きさ(半径20〜60px)を選べる。そのステージは 1.2.0 以降が必要", () => {
    const a = validatePublish(boss({ bossLook: 5, bossMove: 0 }));
    expect(a.ok && a.stage.bossLook).toBe(5);
    expect(a.ok && "needs" in a.stage).toBe(false);   // 何も変えていない堕天使は、1.1.2 でも遊べる
    const moved = validatePublish(boss({ bossLook: 5, bossMove: 4, bossX: 0.3, bossSize: 52 }));
    expect(moved.ok && [moved.stage.bossMove, moved.stage.bossX, moved.stage.bossSize, moved.stage.needs]).toEqual([4, 0.3, 52, 2]);
    // 標準の大きさ(40)は保存しない
    const std = validatePublish(boss({ bossLook: 5, bossMove: 0, bossSize: 40 }));
    expect(std.ok && "bossSize" in std.stage).toBe(false);
    // キャラクターの大きさは 20〜60 だけ(図形のボスの 0〜2 や、範囲外は不正)
    for (const bad of [2, 19, 61, 44.5]) expect(validatePublish(boss({ bossLook: 5, bossMove: 0, bossSize: bad }))).toEqual({ ok: false, error: "look" });
    expect(validatePublish(boss({ bossLook: 5, bossMove: 13 }))).toEqual({ ok: false, error: "boss-move" });
    expect(validatePublish(good({ bossLook: 5 }))).toEqual({ ok: false, error: "look" });
  });

  it("覚醒する段階(1〜3)は、ボス戦だけ受け付ける。第1段階からの覚醒は 1.6.0 から(needs: 14)", () => {
    const a = validatePublish(boss({ bossLook: 5, bossMove: 0, awaken: 3 }));
    expect(a.ok && a.stage.awaken).toBe(3);
    expect(a.ok && (a.stage.needs ?? 1) < 14).toBe(true);
    const one = validatePublish(boss({ bossLook: 5, bossMove: 0, awaken: 1 }));
    expect(one.ok && [one.stage.awaken, one.stage.needs]).toEqual([1, 14]);
    const b = validatePublish(boss({}));
    expect(b.ok && "awaken" in b.stage).toBe(false);
    for (const bad of [4, 0, "2", 2.5]) expect(validatePublish(boss({ awaken: bad }))).toEqual({ ok: false, error: "look" });
    expect(validatePublish(good({ awaken: 2 }))).toEqual({ ok: false, error: "look" });
  });

  it("堕天使の技は、堕天使(bossLook 5)のボスにだけ置ける", () => {
    const angel = (t: string) => ({ emitters: [em({ t })] });
    for (const t of ["angelTwin", "angelFeather", "angelHalo", "angelCross", "angelParadise"]) {
      const ok = validatePublish(boss({ ...angel(t), bossLook: 5, bossMove: 0 }));
      expect(ok.ok && ok.stage.emitters[0]!.t).toBe(t);
      expect(validatePublish(boss({ ...angel(t), bossLook: 2 }))).toEqual({ ok: false, error: "emitter-pattern" });
      expect(validatePublish(boss(angel(t)))).toEqual({ ok: false, error: "emitter-pattern" });
      expect(validatePublish(good(angel(t)))).toEqual({ ok: false, error: "emitter-pattern" });
    }
    // 連戦では、堕天使の場面にだけ
    const wave = (look: number | undefined, t: string) => ({ kind: "boss", durationSec: 30, bossHp: 100, bossMove: look === 5 ? 0 : 1, emitters: [em({ t })], ...(look !== undefined ? { bossLook: look } : {}) });
    const seq = (waves: unknown[]) => validatePublish({
      name: "連戦", authorName: "K", mode: "sequence", durationSec: 30 * waves.length + 2 * (waves.length - 1), emitters: [], waves, clearReplay: "AQIDBAUGBwg=",
    } as never);
    expect(seq([wave(5, "angelHalo")]).ok).toBe(true);
    expect(seq([wave(undefined, "angelHalo")])).toEqual({ ok: false, error: "emitter-pattern" });
    expect(seq([wave(5, "angelHalo"), wave(3, "angelTwin")])).toEqual({ ok: false, error: "emitter-pattern" });
  });

  it("九尾の巫女の技は、九尾(bossLook 6)のボスにだけ置ける。堕天使の技は九尾に置けない", () => {
    const pat = (t: string) => ({ emitters: [em({ t })] });
    for (const t of ["kitsuneLanterns", "kitsuneBarrier", "kitsuneSunshower", "kitsuneTorii", "kitsuneDance"]) {
      const ok = validatePublish(boss({ ...pat(t), bossLook: 6, bossMove: 0 }));
      expect(ok.ok && ok.stage.emitters[0]!.t).toBe(t);
      expect(validatePublish(boss({ ...pat(t), bossLook: 5, bossMove: 0 }))).toEqual({ ok: false, error: "emitter-pattern" });
      expect(validatePublish(boss({ ...pat(t), bossLook: 2 }))).toEqual({ ok: false, error: "emitter-pattern" });
      expect(validatePublish(boss(pat(t)))).toEqual({ ok: false, error: "emitter-pattern" });
      expect(validatePublish(good(pat(t)))).toEqual({ ok: false, error: "emitter-pattern" });
    }
    expect(validatePublish(boss({ ...pat("angelHalo"), bossLook: 6, bossMove: 0 }))).toEqual({ ok: false, error: "emitter-pattern" });
    // 九尾も、1.2.0 から動きを選べる
    const moved = validatePublish(boss({ ...pat("kitsuneTorii"), bossLook: 6, bossMove: 1 }));
    expect(moved.ok && moved.stage.bossMove).toBe(1);
  });

  it("雪の女王の技は、雪の女王(bossLook 7)のボスにだけ置ける", () => {
    const pat = (t: string) => ({ emitters: [em({ t })] });
    for (const t of ["iceCage", "iceIcicles", "iceBlizzard", "iceFreeze", "iceMirror"]) {
      const ok = validatePublish(boss({ ...pat(t), bossLook: 7, bossMove: 0 }));
      expect(ok.ok && ok.stage.emitters[0]!.t).toBe(t);
      for (const look of [2, 5, 6]) expect(validatePublish(boss({ ...pat(t), bossLook: look, bossMove: look >= 5 ? 0 : 1 }))).toEqual({ ok: false, error: "emitter-pattern" });
      expect(validatePublish(good(pat(t)))).toEqual({ ok: false, error: "emitter-pattern" });
    }
    expect(validatePublish(boss({ ...pat("kitsuneTorii"), bossLook: 7, bossMove: 0 }))).toEqual({ ok: false, error: "emitter-pattern" });
  });

  it("死神の技は、死神(bossLook 8)のボスにだけ置ける", () => {
    const pat = (t: string) => ({ emitters: [em({ t })] });
    for (const t of ["reaperScythe", "reaperSouls", "reaperChains", "reaperDeadline", "reaperRiver"]) {
      const ok = validatePublish(boss({ ...pat(t), bossLook: 8, bossMove: 0 }));
      expect(ok.ok && ok.stage.emitters[0]!.t).toBe(t);
      for (const look of [2, 5, 6, 7]) expect(validatePublish(boss({ ...pat(t), bossLook: look, bossMove: look >= 5 ? 0 : 1 }))).toEqual({ ok: false, error: "emitter-pattern" });
    }
    expect(validatePublish(boss({ ...pat("iceCage"), bossLook: 8, bossMove: 0 }))).toEqual({ ok: false, error: "emitter-pattern" });
  });

  it("深海の魔女の技は、魔女(bossLook 9)のボスにだけ置ける", () => {
    const pat = (t: string) => ({ emitters: [em({ t })] });
    for (const t of ["witchAbyss", "witchBubbles", "witchTentacles", "witchMaelstrom", "witchInk"]) {
      const ok = validatePublish(boss({ ...pat(t), bossLook: 9, bossMove: 0 }));
      expect(ok.ok && ok.stage.emitters[0]!.t).toBe(t);
      for (const look of [2, 5, 6, 7, 8]) expect(validatePublish(boss({ ...pat(t), bossLook: look, bossMove: look >= 5 ? 0 : 1 }))).toEqual({ ok: false, error: "emitter-pattern" });
    }
    expect(validatePublish(boss({ ...pat("reaperScythe"), bossLook: 9, bossMove: 0 }))).toEqual({ ok: false, error: "emitter-pattern" });
  });

  it("機神の技は、機神(bossLook 10)のボスにだけ置ける", () => {
    const pat = (t: string) => ({ emitters: [em({ t })] });
    for (const t of ["mechLockOn", "mechMissiles", "mechGatling", "mechGrid", "mechOverload"]) {
      const ok = validatePublish(boss({ ...pat(t), bossLook: 10, bossMove: 0 }));
      expect(ok.ok && ok.stage.emitters[0]!.t).toBe(t);
      for (const look of [2, 5, 6, 7, 8, 9]) expect(validatePublish(boss({ ...pat(t), bossLook: look, bossMove: look >= 5 ? 0 : 1 }))).toEqual({ ok: false, error: "emitter-pattern" });
    }
    expect(validatePublish(boss({ ...pat("witchInk"), bossLook: 10, bossMove: 0 }))).toEqual({ ok: false, error: "emitter-pattern" });
  });

  it("金魚姫の技は、金魚姫(bossLook 12)のボスにだけ置ける", () => {
    const pat = (t: string) => ({ emitters: [em({ t })] });
    for (const t of ["hireSukui", "hireYoyo", "hireHanabi", "hireRipple", "hireKaiyu"]) {
      const ok = validatePublish(boss({ ...pat(t), bossLook: 12, bossMove: 0 }));
      expect(ok.ok && ok.stage.emitters[0]!.t).toBe(t);
      for (const look of [2, 5, 6, 7, 8, 9, 10, 11]) expect(validatePublish(boss({ ...pat(t), bossLook: look, bossMove: look >= 5 ? 0 : 1 }))).toEqual({ ok: false, error: "emitter-pattern" });
    }
    expect(validatePublish(boss({ ...pat("puniPoyon"), bossLook: 12, bossMove: 0 }))).toEqual({ ok: false, error: "emitter-pattern" });
  });

  it("竜王の技は、竜王(bossLook 13)のボスにだけ置け、竜王のステージは needs: 5(1.4.0 以降が必要)", () => {
    const pat = (t: string) => ({ emitters: [em({ t })] });
    for (const t of ["dragonBreath", "dragonRaid", "dragonGale", "dragonInhale", "dragonGlide", "dragonRoar", "dragonQuake", "dragonTail", "dragonRampage", "dragonEnd"]) {
      const ok = validatePublish(boss({ ...pat(t), bossLook: 13, bossMove: 0 }));
      expect(ok.ok && [ok.stage.emitters[0]!.t, ok.stage.needs]).toEqual([t, 5]);
      for (const look of [2, 5, 11, 12]) expect(validatePublish(boss({ ...pat(t), bossLook: look, bossMove: look >= 5 ? 0 : 1 }))).toEqual({ ok: false, error: "emitter-pattern" });
    }
    expect(validatePublish(boss({ ...pat("hireSukui"), bossLook: 13, bossMove: 0 }))).toEqual({ ok: false, error: "emitter-pattern" });
  });

  it("発射台は16個まで。9個以上は needs: 6(1.4.0 までは9個目から捨てるため)。8個までは needs が上がらない。竜王でも 6", () => {
    const ems = (n: number) => Array.from({ length: n }, () => em());
    const r16 = validatePublish(good({ emitters: ems(16) }));
    expect(r16.ok && [r16.stage.emitters.length, r16.stage.needs]).toEqual([16, 6]);
    const r9 = validatePublish(good({ emitters: ems(9) }));
    expect(r9.ok && r9.stage.needs).toBe(6);
    const r8 = validatePublish(good({ emitters: ems(8) }));
    expect(r8.ok && "needs" in r8.stage).toBe(false);
    const dragon = validatePublish(boss({ emitters: Array.from({ length: 9 }, () => em({ t: "dragonRoar" })), bossLook: 13, bossMove: 0 }));
    expect(dragon.ok && dragon.stage.needs).toBe(6);
  });

  it("竜王の自由な技(1.4.0)も、竜王(bossLook 13)のボスにだけ置け、数・速さ・向き・左右反転はそのまま残る", () => {
    for (const t of ["dragonWings", "dragonGeyser", "dragonClaw", "dragonTwister", "dragonJaws"]) {
      const ok = validatePublish(boss({ emitters: [em({ t, c: 11, v: 3.5, a: 25, mir: 1 })], bossLook: 13, bossMove: 0 }));
      expect(ok.ok && ok.stage.needs).toBe(5);
      const e = ok.ok ? ok.stage.emitters[0]! : undefined;
      expect(e && [e.t, e.c, e.v, e.a, e.mir]).toEqual([t, 11, 3.5, 25, 1]);
      for (const look of [2, 5, 12]) expect(validatePublish(boss({ emitters: [em({ t })], bossLook: look, bossMove: look >= 5 ? 0 : 1 }))).toEqual({ ok: false, error: "emitter-pattern" });
    }
  });

  it("竜王のカットインを出さない設定: 竜王だけに付く(true だけ入れる)。ほかのボスでは捨てる", () => {
    const base = { emitters: [em({ t: "dragonRoar" })], bossLook: 13, bossMove: 0 };
    const off = validatePublish(boss({ ...base, noCutIn: true }));
    expect(off.ok && off.stage.noCutIn).toBe(true);
    const on = validatePublish(boss({ ...base, noCutIn: false }));
    expect(on.ok && "noCutIn" in on.stage).toBe(false);
    const other = validatePublish(boss({ noCutIn: true }));
    expect(other.ok && "noCutIn" in other.stage).toBe(false);
    expect(validatePublish(boss({ ...base, noCutIn: 1 }))).toEqual({ ok: false, error: "look" });
  });

  it("竜王の段階ごとの姿: 段階の数と同じ長さの 0〜3。竜王だけ・覚醒とは一緒に使えない・全部通常は入れない", () => {
    const base = { emitters: [em({ t: "dragonRoar" })], bossLook: 13, bossMove: 0 };
    const ok = validatePublish(boss({ ...base, forms: [0, 1, 3] }));
    expect(ok.ok && ok.stage.forms).toEqual([0, 1, 3]);
    const zero = validatePublish(boss({ ...base, forms: [0, 0, 0] }));
    expect(zero.ok && "forms" in zero.stage).toBe(false);
    expect(validatePublish(boss({ ...base, forms: [0, 1] }))).toEqual({ ok: false, error: "look" });
    expect(validatePublish(boss({ ...base, forms: [0, 1, 4] }))).toEqual({ ok: false, error: "look" });
    expect(validatePublish(boss({ ...base, forms: [0, 1.5, 2] }))).toEqual({ ok: false, error: "look" });
    expect(validatePublish(boss({ ...base, forms: [0, 1, 2], awaken: 2 }))).toEqual({ ok: false, error: "look" });
    expect(validatePublish(boss({ emitters: [em({ t: "ring" })], bossLook: 12, bossMove: 0, forms: [0, 1, 2] }))).toEqual({ ok: false, error: "look" });
    const five = validatePublish(boss({ ...base, phases: 5, forms: [0, 1, 2, 3, 3] }));
    expect(five.ok && five.stage.forms).toEqual([0, 1, 2, 3, 3]);
  });

  it("ぷにまるの技は、ぷにまる(bossLook 11)のボスにだけ置ける", () => {
    const pat = (t: string) => ({ emitters: [em({ t })] });
    for (const t of ["puniPoyon", "puniShower", "puniKorokoro", "puniPurupuru", "puniOsusowake"]) {
      const ok = validatePublish(boss({ ...pat(t), bossLook: 11, bossMove: 0 }));
      expect(ok.ok && ok.stage.emitters[0]!.t).toBe(t);
      for (const look of [2, 5, 6, 7, 8, 9, 10]) expect(validatePublish(boss({ ...pat(t), bossLook: look, bossMove: look >= 5 ? 0 : 1 }))).toEqual({ ok: false, error: "emitter-pattern" });
    }
  });

  it("ボスに触れるとダメージ(1.3.0)は、ボス戦・ダメージ勝負だけ受け付け、そのステージは needs: 3(1.3.0 以降が必要)", () => {
    const ok = validatePublish(boss({ bodyHit: true }));
    expect(ok.ok && [ok.stage.bodyHit, ok.stage.needs]).toEqual([true, 3]);
    const withNewBoss = validatePublish(boss({ emitters: [em({ t: "kitsuneTorii" })], bossLook: 6, bossMove: 0, bodyHit: true }));
    expect(withNewBoss.ok && withNewBoss.stage.needs).toBe(3);
    const off = validatePublish(boss({ bodyHit: false }));
    expect(off.ok && ["bodyHit" in off.stage, "needs" in off.stage]).toEqual([false, false]);
    expect(validatePublish(good({ bodyHit: true }))).toEqual({ ok: false, error: "look" });
    expect(validatePublish(boss({ bodyHit: "yes" }))).toEqual({ ok: false, error: "look" });
  });

  it("撃つ段階を2つ選んだ発射台(12・13・23、1.3.0)は、ボスなら受け付けて needs: 3。ほかの値・耐える場面は拒否", () => {
    for (const ph of [12, 13, 23]) {
      const r = validatePublish(boss({ emitters: [em({ ph })] }));
      expect(r.ok && [r.stage.emitters[0]!.ph, r.stage.needs]).toEqual([ph, 3]);
    }
    const single = validatePublish(boss({ emitters: [em({ ph: 2 })] }));
    expect(single.ok && "needs" in single.stage).toBe(false);
    for (const ph of [4, 11, 21, 123, -1]) expect(validatePublish(boss({ emitters: [em({ ph })] }))).toEqual({ ok: false, error: "emitter-range" });
    expect(validatePublish(good({ emitters: [em({ ph: 12 })] }))).toEqual({ ok: false, error: "emitter-range" });
  });

  it("新しいボス(九尾以降)のステージには、必要な内容のレベル needs: 2 が付き、堕天使までのステージには付かない", () => {
    const a = validatePublish(boss({ emitters: [em({ t: "kitsuneTorii" })], bossLook: 6, bossMove: 0 }));
    expect(a.ok && a.stage.needs).toBe(2);
    const b = validatePublish(boss({ emitters: [em({ t: "angelHalo" })], bossLook: 5, bossMove: 0 }));
    expect(b.ok && "needs" in b.stage).toBe(false);
    const c = validatePublish(boss({}));
    expect(c.ok && "needs" in c.stage).toBe(false);
  });

  it("ボスの大きさ: 0〜2 は小・中・大、10〜44 は半径(px)。小・中・大と同じ半径は戻し、半径を使うステージには needs: 2 が付く", () => {
    const sz = (n: unknown) => validatePublish(boss({ bossSize: n }));
    const r30 = sz(30);
    expect(r30.ok && r30.stage.bossSize).toBe(30);
    expect(r30.ok && r30.stage.needs).toBe(2);
    const r17 = sz(17); expect(r17.ok && r17.stage.bossSize).toBe(0); expect(r17.ok && "needs" in r17.stage).toBe(false);
    const r34 = sz(34); expect(r34.ok && r34.stage.bossSize).toBe(2);
    const r24 = sz(24); expect(r24.ok && "bossSize" in r24.stage).toBe(false);   // 24 は中(標準)
    const r2 = sz(2); expect(r2.ok && r2.stage.bossSize).toBe(2);
    const r44 = sz(44); expect(r44.ok && r44.stage.bossSize).toBe(44);
    for (const bad of [3, 9, 45, -1, 30.5, "30"]) expect(sz(bad)).toEqual({ ok: false, error: "look" });
  });

  it("パターンの回転は -180〜180 度。回せないパターンには付けられない", () => {
    const a = validatePublish(good({ emitters: [em({ a: 45 })] }));
    expect(a.ok && a.stage.emitters[0]!.a).toBe(45);
    const b = validatePublish(good({ emitters: [em({ a: 0 })] }));
    expect(b.ok && "a" in b.stage.emitters[0]!).toBe(false);
    expect(validatePublish(good({ emitters: [em({ a: 200 })] }))).toEqual({ ok: false, error: "emitter-range" });
    expect(validatePublish(good({ emitters: [em({ t: "rain", a: 15 })] }))).toEqual({ ok: false, error: "emitter-range" });
  });
});

describe("validateDisplayName(ランキング・コメントに出す投稿者名)", () => {
  it("未指定・空は匿名(undefined)として受け付ける", () => {
    for (const v of [undefined, null, "", "   "]) expect(validateDisplayName(v)).toEqual({ ok: true, name: undefined });
  });
  it("前後の空白を除き、1〜12文字を受け付ける", () => {
    expect(validateDisplayName("  こうしん ")).toEqual({ ok: true, name: "こうしん" });
    expect(validateDisplayName("あ".repeat(12))).toEqual({ ok: true, name: "あ".repeat(12) });
  });
  it("13文字以上・文字列以外・NGワードは拒否", () => {
    expect(validateDisplayName("あ".repeat(13))).toEqual({ ok: false });
    expect(validateDisplayName(123)).toEqual({ ok: false });
    expect(validateDisplayName("しね")).toEqual({ ok: false });
    // URL も出さない(ランキング・コメント・バトルの相手に見える名前)
    expect(validateDisplayName("example.com")).toEqual({ ok: false });
    expect(validateDisplayName("ｗｗｗ．ab")).toEqual({ ok: false });
    expect(validateDisplayName("Ver1.2")).toEqual({ ok: true, name: "Ver1.2" });
  });
});

describe("quota(1日の公開数の上限)", () => {
  const user = (o: Record<string, unknown>) => ({ get: (k: string) => o[k] });
  const NOW = Date.UTC(2026, 9, 30, 3, 0, 0);   // 日本時間 12:00
  it("日本時間の0時で日付が変わる", () => {
    expect(jstDay(Date.UTC(2026, 9, 30, 14, 59, 59))).toBe(jstDay(Date.UTC(2026, 9, 30, 0, 0, 0)));
    expect(jstDay(Date.UTC(2026, 9, 30, 15, 0, 0))).toBe(jstDay(Date.UTC(2026, 9, 30, 0, 0, 0)) + 1);
  });
  it("無料は5本まで。追加券ぶんだけ増え、使うと減る", () => {
    let q = readQuota(user({}), NOW);
    for (let i = 0; i < FREE_DAILY_POSTS; i++) { expect(checkPost(q, false)).toBe("ok"); q = afterPost(q, false); }
    expect(checkPost(q, false)).toBe("daily-limit");
    q = afterGrant(q)!;
    expect(checkPost(q, false)).toBe("ok");
    q = afterPost(q, false);
    expect(q.extra).toBe(0);
    expect(checkPost(q, false)).toBe("daily-limit");
  });
  it("購入者は券を使わず、絶対上限まで投稿できる", () => {
    let q = readQuota(user({ postDay: jstDay(NOW), postsToday: 8, extraPosts: 3 }), NOW);
    expect(checkPost(q, true)).toBe("ok");
    q = afterPost(q, true);
    expect(q.extra).toBe(3);
    expect(checkPost({ ...q, used: HARD_DAILY_POSTS }, true)).toBe("daily-limit");
  });
  it("日付が変わると今日の数は0、追加券は持ち越す。持てる枚数と今日の取得数に上限がある", () => {
    const q = readQuota(user({ postDay: jstDay(NOW) - 1, postsToday: 7, extraPosts: 2, grantsToday: 20 }), NOW);
    expect(q).toMatchObject({ used: 0, extra: 2, grants: 0 });
    expect(afterGrant({ ...q, extra: MAX_EXTRA_TICKETS })).toBeNull();
    expect(afterGrant({ ...q, grants: 25 })).toBeNull();
    expect(readQuota(user({ extraPosts: 999 }), NOW).extra).toBe(MAX_EXTRA_TICKETS);
    expect(readQuota(user({ postDay: "x", postsToday: "y" }), NOW)).toMatchObject({ used: 0, extra: 0 });
  });
});

describe("custompath(描いた軌道)", () => {
  it("2〜60点、偶数個の数、範囲内だけ受け付け、0.1刻みに丸める", () => {
    expect(validatePath([0, 0, 10.04, -5.05])).toEqual([0, 0, 10, -5.1]);
    expect(validatePath([0, 0])).toBeNull();                       // 1点だけ
    expect(validatePath([0, 0, 1])).toBeNull();                    // 奇数個
    expect(validatePath(Array(122).fill(1))).toBeNull();           // 61点
    expect(validatePath(Array(120).fill(1))).not.toBeNull();       // 60点
    expect(validatePath([0, 0, 601, 0])).toBeNull();
    expect(validatePath([0, 0, NaN, 0])).toBeNull();
    expect(validatePath([0, 0, "1", 0])).toBeNull();
    expect(validatePath("abc")).toBeNull();
    expect(Object.is(validatePath([0, 0, -0.04, 0])![2], 0)).toBe(true);   // -0 にならない
  });
  it("時間に沿って線の上を進み、最後の点を過ぎたら最後の速さで進み続ける", () => {
    const p = [0, 0, 10, 0, 10, 20];   // 0.1秒ごとに右へ10、そのあと下へ20
    expect(pathPosition(p, 0)).toEqual({ x: 0, y: 0 });
    expect(pathPosition(p, 0.05)).toEqual({ x: 5, y: 0 });
    expect(pathPosition(p, 0.1)).toEqual({ x: 10, y: 0 });
    const mid = pathPosition(p, 0.15);
    expect(mid.x).toBeCloseTo(10, 9);
    expect(mid.y).toBeCloseTo(10, 9);
    const late = pathPosition(p, 0.3);                       // 下へ 200px/秒 のまま
    expect(late.x).toBeCloseTo(10, 9);
    expect(late.y).toBeCloseTo(20 + 200 * 0.1, 9);
  });
});

describe("search(ステージ名の検索)", () => {
  it("全角/半角・大文字小文字・カタカナ/ひらがな・空白の違いを無くす", () => {
    expect(normalizeName("ＮＥＯＮ ネオン")).toBe("neonねおん");
    expect(normalizeName("ボス戦")).toBe("ぼす戦");
    expect(normalizeName("Ｒａｉｎ　Ｒａｉｎ")).toBe("rainrain");
  });
  it("名前から、1文字と2文字の手がかりを作る(重複なし)", () => {
    expect(nameKeys("あいあ").sort()).toEqual(["あ", "あい", "い", "いあ"].sort());
    expect(nameKeys("").length).toBe(0);
    expect(nameKeys("あ".repeat(100)).length).toBeLessThanOrEqual(80);
  });
  it("検索語の手がかりは、2文字以上なら先頭の2文字、1文字ならその文字。長すぎる・空は使えない", () => {
    expect(queryGram("ネオンの渦")).toEqual({ norm: "ねおんの渦", gram: "ねお" });
    expect(queryGram("渦")).toEqual({ norm: "渦", gram: "渦" });
    expect(queryGram("  ")).toBeNull();
    expect(queryGram("あ".repeat(21))).toBeNull();
    // 手がかりは、その名前に保存される手がかりに必ず含まれる(部分一致で見つかる)
    expect(nameKeys("きれいなネオンの渦")).toContain(queryGram("ネオン")!.gram);
  });
  it("作者名でも探せる: 手がかりに作者名の分も入り、作者名の部分一致でも当たる", () => {
    const keys = searchKeys("ネオンの渦", "コウシン");
    expect(keys).toContain(queryGram("ネオン")!.gram);
    expect(keys).toContain(queryGram("こうしん")!.gram);
    expect(new Set(keys).size).toBe(keys.length);
    expect(matchesQuery(queryGram("こうしん")!.norm, "ネオンの渦", "コウシン")).toBe(true);
    expect(matchesQuery(queryGram("ネオン")!.norm, "ネオンの渦", "コウシン")).toBe(true);
    expect(matchesQuery(queryGram("たろう")!.norm, "ネオンの渦", "コウシン")).toBe(false);
    // 作者名の手がかりは先頭20文字まで
    expect(searchKeys("", "あ".repeat(10) + "い".repeat(30)).includes("いい")).toBe(true);
    expect(searchKeys("", "あ".repeat(30) + "う").includes("う")).toBe(false);
  });
});

describe("validatePublish(描いた軌道の弾幕)", () => {
  it("custom には軌道が必須で、0.1刻みに丸めて保存される。ほかのパターンに軌道は付けられない", () => {
    const ok = validatePublish(good({ emitters: [em({ t: "custom", path: [0, 0, 10.04, 5.06, 20, 10] })] }));
    expect(ok.ok && ok.stage.emitters[0]!.path).toEqual([0, 0, 10, 5.1, 20, 10]);
    const noPath = validatePublish(good({ emitters: [em({ t: "custom" })] }));
    expect(noPath).toEqual({ ok: false, error: "emitter-path" });
    const onRing = validatePublish(good({ emitters: [em({ t: "ring", path: [0, 0, 1, 1] })] }));
    expect(onRing).toEqual({ ok: false, error: "emitter-path" });
    for (const bad of [[0, 0], [0, 0, 1], [0, 0, 700, 0], [0, 0, "a", 0], Array(122).fill(0)]) {
      expect(validatePublish(good({ emitters: [em({ t: "custom", path: bad })] }))).toEqual({ ok: false, error: "emitter-path" });
    }
  });
  it("広告で解放するパターンも受け付ける", () => {
    for (const t of ["twinRing", "lightRain", "helix", "chargeBeam", "boomerang", "giantOrb", "sweepLaser", "mine", "meteor", "gridLaser", "gravity", "orbit", "snake", "bubble"]) expect(validatePublish(good({ emitters: [em({ t })] })).ok).toBe(true);
  });
});

describe("notify", () => {
  it("お知らせ(events): 月の名前つきの文面・日本時間の月・本人がオンにしたときだけ", () => {
    expect(pushText("ja", "events", "", "11")).toEqual({ title: "ランキング戦が始まりました!", body: "11月のスワイプ弾幕ランキング戦が始まりました!今すぐ参加しよう" });
    expect(pushText("en", "events", "", "11").body).toBe("The November Swipe Danmaku ranking has begun! Join now");
    expect(pushText("de", "events", "", "3").body).toContain("März");
    for (const l of ["ja", "en", "zh-Hans", "zh-Hant", "ko", "es", "fr", "de", "pt-BR", "ru"]) {
      const b = pushText(l, "events", "", "12").body;
      expect(b.length).toBeGreaterThan(10);
      expect(b).not.toContain("undefined");
    }
    // 11/30 15:00 UTC = 12/1 0:00 JST
    expect(tokyoMonth(Date.UTC(2026, 10, 30, 15, 0))).toBe(12);
    expect(tokyoMonth(Date.UTC(2026, 10, 30, 14, 59))).toBe(11);
    expect(PUSH_KINDS).toContain("events");
    expect(OPT_IN_KINDS).toEqual(["events"]);
  });

  it("ノエルのお知らせ: 決めた文面で、2026/12/25 の夜に、1回だけ送る", async () => {
    expect(NOEL_2026_TEXTS.ja).toEqual({ title: "サンタ娘ノエルが登場中！！", body: "12/26(土) 17:00まで！限定キャラをゲットして、ステージを作ろう" });
    expect(new Date(Date.UTC(2026, 11, 26)).getUTCDay()).toBe(6); // 土曜
    let marked = false, reads = 0;
    const query = { where: (f: string, _: string, v: unknown) => { expect([f, v]).toEqual(["events", true]); return query; }, orderBy: () => query, limit: () => query, startAfter: () => query, get: async () => { reads++; return { empty: true, docs: [], size: 0 }; } };
    const db = {
      doc: () => ({ create: async () => { if (marked) throw Object.assign(new Error("exists"), { code: 6 }); marked = true; } }),
      collectionGroup: (n: string) => { expect(n).toBe("pushDevices"); return query; },
    } as unknown as Parameters<typeof notifyNoel2026>[0];
    for (const t of ["2026-12-25T18:00:00+09:00", "2026-12-25T21:00:00+09:00", "2027-12-25T19:00:00+09:00"]) await notifyNoel2026(db, Date.parse(t));
    expect([marked, reads]).toEqual([false, 0]);
    await notifyNoel2026(db, Date.parse("2026-12-25T19:00:01+09:00"));
    expect([marked, reads]).toEqual([true, 1]);
    await notifyNoel2026(db, Date.parse("2026-12-25T19:00:05+09:00"));
    expect(reads).toBe(1);
  });

  it("遊ばれた回数の節目を越えたときだけ返す", () => {
    expect(crossedMilestone(9, 10)).toBe(10);
    expect(crossedMilestone(10, 11)).toBeUndefined();
    expect(crossedMilestone(0, 3)).toBeUndefined();
    expect(crossedMilestone(45, 120)).toBe(100);   // いちどに2つ越えたら、大きいほう
    expect(crossedMilestone(999, 1000)).toBe(1000);
  });

  it("言語は、知らないものは英語、地域付きは近いものにする", () => {
    expect(pushLang("ja")).toBe("ja");
    expect(pushLang("ja-JP")).toBe("ja");
    expect(pushLang("zh-Hant-TW")).toBe("zh-Hant");
    expect(pushLang("zh-CN")).toBe("zh-Hans");
    expect(pushLang("pt-PT")).toBe("pt-BR");
    expect(pushLang("it")).toBe("en");
    expect(pushLang(undefined)).toBe("en");
  });

  it("文面にステージ名とコメントを入れ、長いものは切る", () => {
    expect(pushText("ja", "likes", "花火")).toEqual({ title: "いいねされました", body: "「花火」にいいねが付きました" });
    expect(pushText("en", "plays", "Storm", "100").body).toBe('"Storm" has been played 100 times');
    expect(pushText("ja", "likes", "  ").body).toBe("「名前のないステージ」にいいねが付きました");
    const long = pushText("ja", "comments", "a".repeat(40), "b".repeat(80)).body;
    expect(long).toBe(`「${"a".repeat(30)}…」にコメント: ${"b".repeat(60)}…`);
  });
});

describe("チャージビームの当たり判定", () => {
  const beam = (o: object = {}) => ({ x: 100, y: 100, vx: 0, vy: 1, age: 1.0, bounces: 1, ...o });
  it("撃っている間だけ、光線の太さの内側で当たる", () => {
    expect(beamHits(beam({ age: 0.99 }), 100, 300)).toBe(false);
    expect(beamHits(beam(), 100, 300)).toBe(true);
    expect(beamHits(beam(), 108, 400)).toBe(true);
    expect(beamHits(beam(), 110, 400)).toBe(false);
  });
  it("出る場所より後ろには伸びず、一度当たったビームはもう当たらない", () => {
    expect(beamHits(beam(), 100, 80)).toBe(false);
    expect(beamHits(beam({ bounces: 0 }), 100, 300)).toBe(false);
  });
});

describe("爆風(隕石・地雷)の当たり判定", () => {
  const blast = (o: object = {}) => ({ x: 100, y: 100, age: 1.1, bounces: 1, radius: 34, fuse: 1.1, ...o });
  it("予告のあとだけ、半径の内側で当たり、1回で終わる", () => {
    expect(blastHits(blast({ age: 1.0 }), 100, 100)).toBe(false);
    expect(blastHits(blast(), 130, 100)).toBe(true);
    expect(blastHits(blast(), 145, 100)).toBe(false);
    expect(blastHits(blast({ bounces: 0 }), 100, 100)).toBe(false);
  });
});

describe("友達招待の部品", () => {
  it("招待コードは、小文字・空白・ハイフンを直して読み、紛らわしい文字(0/O/1/I)を含むものは断る", async () => {
    const { normalizeCode, isValidCode } = await import("../src/invite.js");
    expect(normalizeCode(" abcd-efgh ")).toBe("ABCDEFGH");
    expect(isValidCode("ABCDEFGH")).toBe(true);
    for (const bad of ["ABCDEFG", "ABCDEFGHJ", "ABCDEFG0", "ABCDEFGO", "ABCDEFG1", "ABCDEFGI", "", normalizeCode(undefined)]) expect(isValidCode(bad)).toBe(false);
  });
  it("DeviceCheck の署名つきトークンは、ES256 で、鍵 ID とチーム ID が入る", async () => {
    const { generateKeyPairSync, verify } = await import("node:crypto");
    const { deviceCheckJwt } = await import("../src/invite.js");
    const { privateKey, publicKey } = generateKeyPairSync("ec", { namedCurve: "P-256" });
    const pem = privateKey.export({ type: "pkcs8", format: "pem" }).toString();
    const jwt = deviceCheckJwt(pem, "KEY1234567", "TEAM123456", 1_700_000_000);
    const [h, b, sig] = jwt.split(".") as [string, string, string];
    expect(JSON.parse(Buffer.from(h, "base64url").toString())).toEqual({ alg: "ES256", kid: "KEY1234567", typ: "JWT" });
    expect(JSON.parse(Buffer.from(b, "base64url").toString())).toEqual({ iss: "TEAM123456", iat: 1_700_000_000 });
    expect(verify("sha256", Buffer.from(`${h}.${b}`), { key: publicKey, dsaEncoding: "ieee-p1363" }, Buffer.from(sig, "base64url"))).toBe(true);
  });
  it("DeviceCheck: 設定が足りなければ判定しない。設定があれば、記録なし=未使用・bit0=使用済みを読み分ける", async () => {
    const { generateKeyPairSync } = await import("node:crypto");
    const { deviceGateFromEnv } = await import("../src/invite.js");
    expect(deviceGateFromEnv({})).toBeNull();
    const pem = generateKeyPairSync("ec", { namedCurve: "P-256" }).privateKey.export({ type: "pkcs8", format: "pem" }).toString();
    const env = { DEVICECHECK_P8: Buffer.from(pem).toString("base64"), DEVICECHECK_KEY_ID: "K", DEVICECHECK_TEAM_ID: "T" };
    const calls: { url: string; body: Record<string, unknown> }[] = [];
    const reply = (status: number, text: string) => (async (url: unknown, init: { body: string }) => { calls.push({ url: String(url), body: JSON.parse(init.body) }); return { status, text: async () => text } as Response; }) as unknown as typeof fetch;
    expect(await deviceGateFromEnv(env, reply(200, "Failed to find bit state"))!.used("tok")).toBe(false);
    expect(await deviceGateFromEnv(env, reply(200, JSON.stringify({ bit0: true, bit1: false, last_update_time: "2026-11" })))!.used("tok")).toBe(true);
    await deviceGateFromEnv(env, reply(200, ""))!.mark("tok");
    expect(calls[0]!.url).toBe("https://api.devicecheck.apple.com/v1/query_two_bits");
    expect(calls[2]!.url).toBe("https://api.devicecheck.apple.com/v1/update_two_bits");
    expect(calls[2]!.body).toMatchObject({ device_token: "tok", bit0: true, bit1: false });
    await expect(deviceGateFromEnv(env, reply(401, "bad"))!.used("tok")).rejects.toThrow();
    // 400 = 作り物・壊れたトークン。招待の登録で「報酬なし」にするため、専用のエラーにする
    const { BadDeviceTokenError } = await import("../src/invite.js");
    await expect(deviceGateFromEnv(env, reply(400, "Missing or incorrectly formatted device token payload"))!.used("tok")).rejects.toBeInstanceOf(BadDeviceTokenError);
    await expect(deviceGateFromEnv(env, reply(500, "down"))!.used("tok")).rejects.not.toBeInstanceOf(BadDeviceTokenError);
    // トークンの形の誤りを言っていない 400(こちらの設定の誤りなど)は、作り物とはみなさない
    await expect(deviceGateFromEnv(env, reply(400, "Bad request"))!.used("tok")).rejects.not.toBeInstanceOf(BadDeviceTokenError);
  });
});

describe("王冠・メダルの選び方", () => {
  it("月間の rank1〜3 / top10 だけが王冠・メダルになる", () => {
    expect(crownOfTitle("rank1:2026-10")).toEqual({ crown: 1, medal: false, month: "2026-10" });
    expect(crownOfTitle("rank3:2026-01")).toEqual({ crown: 3, medal: false, month: "2026-01" });
    expect(crownOfTitle("top10:2026-12")).toEqual({ crown: 0, medal: true, month: "2026-12" });
    for (const bad of ["pct1:2026-10", "score1", "rank1:2026-13", "rank4:2026-10", "rank1", null, 5]) expect(crownOfTitle(bad)).toBeNull();
  });
  it("おまかせは、1位 > 2位 > 3位 > メダルの順で、同じなら新しい月", () => {
    expect(bestCrownTitle([])).toBeNull();
    expect(bestCrownTitle(["score1", "pct1:2026-10"])).toBeNull();
    expect(bestCrownTitle(["top10:2026-11", "rank3:2026-01"])).toBe("rank3:2026-01");
    expect(bestCrownTitle(["rank2:2026-11", "rank3:2026-12", "top10:2026-12"])).toBe("rank2:2026-11");
    expect(bestCrownTitle(["rank1:2026-09", "rank1:2026-11", "rank1:2026-10"])).toBe("rank1:2026-11");
    expect(bestCrownTitle(["top10:2026-09", "top10:2026-11"])).toBe("top10:2026-11");
  });
});

describe("月間ランキングの金の自機", () => {
  it("上の順位は、下の順位のぶんも全部もらえる(1位=5機 … 上位1%・10%=1機、上位50%=なし)", () => {
    const g = (rank: number, total: number) => goldShipsFor(awardsFor(rank, total));
    const all = ["ace_gold", "bastion_gold", "gemini_gold", "lancer_gold", "phantom_gold"];
    expect(g(1, 1000)).toEqual(all);
    expect(g(2, 1000)).toEqual(all.slice(1));
    expect(g(3, 1000)).toEqual(all.slice(2));
    expect(g(4, 1000)).toEqual(all.slice(3));
    expect(g(10, 1000)).toEqual(all.slice(3));
    expect(g(11, 1000)).toEqual(["phantom_gold"]);   // 1000人: 上位1% = 10位まで、上位10% = 100位まで
    expect(g(100, 1000)).toEqual(["phantom_gold"]);
    expect(g(101, 1000)).toEqual([]);   // 上位50% だけの人は、自機なし
    expect(g(2, 5)).toEqual(all.slice(1));
  });
});

describe("月間ランキングの自機の色", () => {
  it("2026年12月は聖夜(holly)。配り方(機数・並び)は金と同じ", () => {
    const g = (rank: number, total: number) => goldShipsFor(awardsFor(rank, total), "2026-12");
    const all = ["ace_holly", "bastion_holly", "gemini_holly", "lancer_holly", "phantom_holly"];
    expect(g(1, 1000)).toEqual(all);
    expect(g(3, 1000)).toEqual(all.slice(2));
    expect(g(10, 1000)).toEqual(all.slice(3));
    expect(g(11, 1000)).toEqual(["phantom_holly"]);
    expect(g(101, 1000)).toEqual([]);
  });
  it("色の決まっていない月(11月・1月)と、月なしは金のまま", () => {
    for (const m of ["2026-11", "2027-01", undefined]) {
      expect(goldShipsFor(awardsFor(1, 100), m)).toEqual(["ace_gold", "bastion_gold", "gemini_gold", "lancer_gold", "phantom_gold"]);
    }
    expect(rewardShipOrder("2026-12")).toEqual(["ace_holly", "bastion_holly", "gemini_holly", "lancer_holly", "phantom_holly"]);
  });
});

describe("共有 URL のステージID", () => {
  it("後ろに文字がくっついても、先頭の5文字を読む", () => {
    expect(shareIdFromPath("HJWYB")).toBe("HJWYB");
    expect(shareIdFromPath("hjwyb")).toBe("HJWYB");
    expect(shareIdFromPath("HJWYB%E3%80%8D")).toBe("HJWYB");
    expect(shareIdFromPath("HJWYB%20%23%E5%BC%BE%E5%B9%95")).toBe("HJWYB");
    expect(shareIdFromPath("HJWYBXYZ")).toBe("HJWYB");
    expect(shareIdFromPath("%E3%80%8CHJWYB")).toBe("");
    expect(shareIdFromPath("%E0%A4%A")).toBe("");
  });
});

describe("狙い方(1.3.0)", () => {
  const aimEm = (aim?: number) => em({ t: "aim", ...(aim ? { aim } : {}) });
  const st = (aim?: number) => validatePublish(good({ emitters: [aimEm(aim)] }));
  it("1 と 2 だけ残す", () => {
    const ok = st(2); expect(ok.ok).toBe(true);
    if (ok.ok) expect(ok.stage.emitters[0]!.aim).toBe(2);
    const bad = st(7);
    expect(bad.ok).toBe(true);
    if (bad.ok) expect(bad.stage.emitters[0]!.aim).toBeUndefined();
  });
  it("月は UTC の 西暦×12 + 月-1(アプリと同じ)", () => {
    expect(monthOf(Date.UTC(2026, 10, 30, 23))).toBe(2026 * 12 + 10);
  });
  it("ランダムがあるステージだけ、届いた月を確かめる", () => {
    const now = Date.UTC(2026, 11, 1, 0, 5);
    const r = st(2), f = st(1);
    if (!r.ok || !f.ok) throw new Error("validate");
    expect(usesMonth(r.stage)).toBe(true);
    expect(playedMonth(f.stage, undefined, now, 1)).toBe(0);
    expect(playedMonth(r.stage, 2026 * 12 + 11, now, 1)).toBe(2026 * 12 + 11);
    expect(playedMonth(r.stage, 2026 * 12 + 10, now, 1)).toBe(2026 * 12 + 10);
    expect(playedMonth(r.stage, 2026 * 12 + 9, now, 1)).toBeNull();
    expect(playedMonth(r.stage, 2026 * 12 + 12, now, 1)).toBeNull();
    expect(playedMonth(r.stage, "x", now, 1)).toBeNull();
  });
});

describe("段階 4・5、段階の名前と必殺技、1UP(1.3.0)", () => {
  const boss = (o: object = {}) => good({ mode: "boss", durationSec: 60, bossHp: 400, bossMove: 0, emitters: [em()], ...o });
  const seqWave = (o: object = {}) => ({ kind: "boss", durationSec: 60, bossHp: 300, bossMove: 0, emitters: [em()], ...o });
  const seq = (waves: unknown[]) => validatePublish(good({ mode: "sequence", durationSec: 60 * waves.length + 2 * (waves.length - 1), emitters: [], waves }));
  it("段階の数は 3〜5(3 は入れない)。4・5 を使うと needs 4", () => {
    const r = validatePublish(boss({ phases: 5 }));
    expect(r.ok).toBe(true);
    if (r.ok) { expect(r.stage.phases).toBe(5); expect(r.stage.needs).toBe(4); }
    const three = validatePublish(boss({ phases: 3 }));
    if (three.ok) expect(three.stage.phases).toBeUndefined();
    expect(validatePublish(boss({ phases: 6 })).ok).toBe(false);
    expect(validatePublish(good({ phases: 4 })).ok).toBe(false);
  });
  it("撃つ段階の値は、段階の数に合わせて確かめる", () => {
    expect(validatePublish(boss({ phases: 5, emitters: [em({ ph: 135 })] })).ok).toBe(true);
    expect(validatePublish(boss({ emitters: [em({ ph: 135 })] })).ok).toBe(false);
    expect(validatePublish(boss({ phases: 4, emitters: [em({ ph: 1234 })] })).ok).toBe(false);
    expect(validatePublish(boss({ phases: 4, emitters: [em({ ph: 31 })] })).ok).toBe(false);
    expect(firesInPhase(135, 5)).toBe(true);
    expect(firesInPhase(135, 4)).toBe(false);
    expect(firesInPhase(23, 3)).toBe(true);
  });
  it("覚醒は 2〜段階の数", () => {
    expect(validatePublish(boss({ awaken: 5 })).ok).toBe(false);
    expect(validatePublish(boss({ phases: 5, awaken: 5 })).ok).toBe(true);
  });
  it("段階の名前は段階の数と同じ長さ・16文字まで・NGワードなし。何も付いていなければ入れない", () => {
    const r = validatePublish(boss({ phases: 4, phaseInfo: [{ n: "開幕" }, {}, { n: "最終奥義", sp: true }, {}] }));
    expect(r.ok).toBe(true);
    if (r.ok) expect(r.stage.phaseInfo).toEqual([{ n: "開幕" }, {}, { n: "最終奥義", sp: true }, {}]);
    expect(validatePublish(boss({ phaseInfo: [{ n: "a" }] })).ok).toBe(false);
    expect(validatePublish(boss({ phaseInfo: [{ n: "a".repeat(17) }, {}, {}] })).ok).toBe(false);
    expect(validatePublish(boss({ phaseInfo: [{ n: "a\nb" }, {}, {}] })).ok).toBe(false);
    const empty = validatePublish(boss({ phaseInfo: [{}, {}, { sp: false }] }));
    if (empty.ok) expect(empty.stage.phaseInfo).toBeUndefined();
    expect(validatePublish(good({ phaseInfo: [{}, {}, {}] })).ok).toBe(false);
  });
  it("必殺技の演出の種類は 1 か 2。必殺技だけに付く。帯のカットイン(0)は入れない。needs は上げない", () => {
    const r = validatePublish(boss({ phaseInfo: [{ n: "奥義", sp: true, fx: 2 }, { sp: true, fx: 0 }, { n: "ふつう", fx: 1 }] }));
    expect(r.ok).toBe(true);
    if (r.ok) {
      expect(r.stage.phaseInfo).toEqual([{ n: "奥義", sp: true, fx: 2 }, { sp: true }, { n: "ふつう" }]);
      expect(r.stage.needs).toBe(undefined);
    }
    expect(validatePublish(boss({ phaseInfo: [{ sp: true, fx: 3 }, {}, {}] })).ok).toBe(false);
    expect(validatePublish(boss({ phaseInfo: [{ sp: true, fx: "1" }, {}, {}] })).ok).toBe(false);
  });
  it("必殺技の効果音は 1〜7。必殺技だけに付く。鳴らさない(0)は入れない。needs は上げない", () => {
    const r = validatePublish(boss({ phaseInfo: [{ n: "奥義", sp: true, se: 7 }, { sp: true, se: 0 }, { n: "ふつう", se: 3 }] }));
    expect(r.ok).toBe(true);
    if (r.ok) {
      expect(r.stage.phaseInfo).toEqual([{ n: "奥義", sp: true, se: 7 }, { sp: true }, { n: "ふつう" }]);
      expect(r.stage.needs).toBe(undefined);
    }
    expect(validatePublish(boss({ phaseInfo: [{ sp: true, se: 8 }, {}, {}] })).ok).toBe(false);
    expect(validatePublish(boss({ phaseInfo: [{ sp: true, se: -1 }, {}, {}] })).ok).toBe(false);
    expect(validatePublish(boss({ phaseInfo: [{ sp: true, se: 1.5 }, {}, {}] })).ok).toBe(false);
    expect(validatePublish(boss({ phaseInfo: [{ sp: true, se: "1" }, {}, {}] })).ok).toBe(false);
    // 演出と効果音は別々に選べる
    const both = validatePublish(boss({ phaseInfo: [{ n: "奥義", sp: true, fx: 2, se: 5 }, {}, {}] }));
    expect(both.ok && both.stage.phaseInfo?.[0]).toEqual({ n: "奥義", sp: true, fx: 2, se: 5 });
  });
  it("段階の名前を出さない(h)は、必殺技でない段階だけに付く", () => {
    const r = validatePublish(boss({ phaseInfo: [{ h: true }, { n: "奥義", sp: true, h: true }, { h: false }] }));
    expect(r.ok).toBe(true);
    if (r.ok) expect(r.stage.phaseInfo).toEqual([{ h: true }, { n: "奥義", sp: true }, {}]);
    expect(validatePublish(boss({ phaseInfo: [{ h: 1 }, {}, {}] })).ok).toBe(false);
    expect(validatePublish(boss({ phaseInfo: [{ h: "true" }, {}, {}] })).ok).toBe(false);
    const off = validatePublish(boss({ phaseInfo: [{ h: false }, {}, {}] }));
    if (off.ok) expect(off.stage.phaseInfo).toBeUndefined();
  });
  it("1UP は、最後ではないボスの場面だけ。使うと needs 4", () => {
    const r = seq([seqWave({ oneUp: 1 }), seqWave()]);
    expect(r.ok).toBe(true);
    if (r.ok) { expect(r.stage.waves?.[0]?.oneUp).toBe(1); expect(r.stage.needs).toBe(4); }
    expect(seq([seqWave(), seqWave({ oneUp: 2 })]).ok).toBe(false);
    expect(seq([seqWave({ oneUp: 3 }), seqWave()]).ok).toBe(false);
    expect(seq([{ kind: "survive", durationSec: 20, bossHp: null, bossMove: null, emitters: [em()], oneUp: 1 }, seqWave()]).ok).toBe(false);
  });
  it("1.3.0 の内容(狙い方・4〜5段階・1UP)は needs 4(1.2.1 は 3 まで遊べる)", () => {
    const r = validatePublish(good({ emitters: [em({ t: "aim", aim: 1 })] }));
    expect(r.ok && r.stage.needs).toBe(4);
    const two = validatePublish(boss({ emitters: [em({ ph: 23 })] }));
    expect(two.ok && two.stage.needs).toBe(3);
    const names = validatePublish(boss({ phaseInfo: [{ n: "開幕" }, {}, {}] }));
    expect(names.ok && names.stage.needs).toBe(undefined);
  });
});

describe("すり抜け対策(見えない文字・記号・全角の点)", () => {
  it.each(["し​ね", "し⁠ね", "し♪ね", "し/ね", "し★ね", "死‍ね", "ｓｈ​ｉｔ", "し♡ね"])("%s を NG ワードとして見つける", (w) => {
    expect(containsNgWord(w)).toBe(true);
  });
  it.each(["今日もよろしく♪", "ボス/第2形態", "★★★ 難しい！", "Classic Pass", "ありがとう！また遊ぶよ", "はじめての渦", "1/2 の確率"])("%s は通す", (w) => {
    expect(containsNgWord(w)).toBe(false);
    expect(hasLink(w)).toBe(false);
  });
  it.each(["example．com", "example․com", "exa​mple.com", "ｅｘａｍｐｌｅ．ｃｏｍ", "ｈｔｔｐｓ：／／a", "example\n．com"])("%s を URL として見つける", (w) => {
    expect(hasLink(w)).toBe(true);
    expect(validateComment(w).ok).toBe(false);
  });
  it("投稿者名も、見えない文字を挟んだ NG ワードを断る", () => {
    expect(validateDisplayName("し​ね").ok).toBe(false);
  });
});

describe("撃つ段階の値の上限(段階 5 の 1235・2345)", () => {
  const boss = (o: object = {}) => good({ mode: "boss", durationSec: 60, bossHp: 400, bossMove: 0, emitters: [em()], ...o });
  it.each([1235, 1245, 1345, 2345])("%i は段階 5 なら通り、段階 4 なら断る", (ph) => {
    expect(validatePublish(boss({ phases: 5, emitters: [em({ ph })] })).ok).toBe(true);
    expect(validatePublish(boss({ phases: 4, emitters: [em({ ph })] })).ok).toBe(false);
  });
  it("全部の段階(12345)と、範囲外は断る", () => {
    expect(validatePublish(boss({ phases: 5, emitters: [em({ ph: 12345 })] })).ok).toBe(false);
    expect(validatePublish(boss({ phases: 5, emitters: [em({ ph: 2346 })] })).ok).toBe(false);
  });
});

describe("段階の名前の空白・見えない文字", () => {
  const boss = (o: object = {}) => good({ mode: "boss", durationSec: 60, bossHp: 400, bossMove: 0, emitters: [em()], ...o });
  it("U+2028・U+FEFF などだけの名前は「名前なし」にする(拒否しない)", () => {
    const r = validatePublish(boss({ phaseInfo: [{ n: "  " }, { n: "﻿" }, { n: "\u000b\u000c", sp: true }] }));
    expect(r.ok).toBe(true);
    if (r.ok) expect(r.stage.phaseInfo).toEqual([{}, {}, { sp: true }]);
  });
  it("見えない文字は除いてから、長さと NG ワードを見る", () => {
    const r = validatePublish(boss({ phaseInfo: [{ n: "開​幕" }, {}, {}] }));
    expect(r.ok && r.stage.phaseInfo).toEqual([{ n: "開幕" }, {}, {}]);
    expect(validatePublish(boss({ phaseInfo: [{ n: "a​".repeat(16) }, {}, {}] })).ok).toBe(true);
    expect(validatePublish(boss({ phaseInfo: [{ n: "し​ね" }, {}, {}] }))).toEqual({ ok: false, error: "phase-ng-word" });
  });
});

describe("遊んだ月(先月は、月が変わってから 6 時間だけ)", () => {
  const r = validatePublish(good({ emitters: [em({ t: "aim", aim: 2 })] }));
  const f = validatePublish(good({ emitters: [em({ t: "aim", aim: 1 })] }));
  if (!r.ok || !f.ok) throw new Error("validate");
  const dec = 2026 * 12 + 11, nov = 2026 * 12 + 10;
  it("今月は受け付ける。先月は 6 時間以内だけ", () => {
    expect(recentMonth(r.stage, dec, Date.UTC(2026, 11, 1, 5, 59))).toBe(dec);
    expect(recentMonth(r.stage, nov, Date.UTC(2026, 11, 1, 5, 59))).toBe(nov);
    expect(recentMonth(r.stage, nov, Date.UTC(2026, 11, 1, 6, 1))).toBeNull();
    expect(recentMonth(r.stage, nov, Date.UTC(2026, 11, 20))).toBeNull();
    expect(recentMonth(r.stage, nov - 1, Date.UTC(2026, 11, 1, 1))).toBeNull();
    expect(recentMonth(r.stage, dec + 1, Date.UTC(2026, 11, 1, 1))).toBeNull();
    expect(recentMonth(r.stage, "x", Date.UTC(2026, 11, 1, 1))).toBeNull();
    expect(MONTH_GRACE_MS).toBe(6 * 3600_000);
  });
  it("ランダムの狙い方がないステージは、月を見ない(0)", () => {
    expect(recentMonth(f.stage, undefined, Date.UTC(2026, 11, 20))).toBe(0);
  });
});

describe("遊んだ回数の水増し対策(submitResults)", () => {
  const A = "AAAAA", B = "BBBBB";
  it("形はこれまでどおり受け付け、1 回の送信で 1 ステージ 3 回までに抑える", () => {
    const p = parseResults([{ stageId: A, plays: 100, clears: 100 }, { stageId: B, plays: 2, clears: 1 }, { stageId: A, plays: 1, clears: 0 }]);
    expect(p.ok).toBe(true);
    if (p.ok) { expect(p.merged.get(A)).toEqual({ plays: RESULT_PLAYS_PER_CALL, clears: RESULT_PLAYS_PER_CALL }); expect(p.merged.get(B)).toEqual({ plays: 2, clears: 1 }); }
    expect(parseResults([]).ok).toBe(false);
    expect(parseResults([{ stageId: A, plays: 101, clears: 0 }])).toEqual({ ok: false, error: "result-range" });
    expect(parseResults([{ stageId: A, plays: 1, clears: 2 }])).toEqual({ ok: false, error: "result-range" });
    expect(parseResults([{ stageId: "x", plays: 1, clears: 0 }])).toEqual({ ok: false, error: "result-entry" });
  });
  it("1 日に 1 ステージ 10 回まで。日付が変わると 0 から", () => {
    const now = Date.UTC(2026, 10, 15, 3);
    let daily = readDaily(undefined, now);
    let total = 0;
    for (let i = 0; i < 5; i++) {
      const r = applyDailyCap(new Map([[A, { plays: 3, clears: 3 }]]), daily);
      total += r.allowed.get(A)?.plays ?? 0;
      daily = r.daily;
    }
    expect(total).toBe(RESULT_PLAYS_PER_DAY);
    expect(readDaily(daily, now + 86_400_000).counts).toEqual({});
    expect(readDaily(daily, now).counts[A]).toBe(RESULT_PLAYS_PER_DAY);
  });
  it("1 日に数えるステージの数にも上限がある", () => {
    const counts: Record<string, number> = {};
    for (let i = 0; i < RESULT_STAGES_PER_DAY; i++) counts[`S${i}`] = 1;
    const r = applyDailyCap(new Map([[A, { plays: 1, clears: 0 }], ["S1", { plays: 1, clears: 1 }]]), { day: 1, counts });
    expect(r.allowed.has(A)).toBe(false);
    expect(r.allowed.get("S1")).toEqual({ plays: 1, clears: 1 });
  });
});

describe("公開の水増し・出し直し対策", () => {
  it("「URLを知っている人だけ」の今日の本数", () => {
    const now = Date.UTC(2026, 10, 15, 3);
    const u = (o: Record<string, unknown>) => ({ get: (f: string) => o[f] });
    expect(unlistedUsedToday(u({ unlistedDay: jstDay(now), unlistedToday: 7 }), now)).toBe(7);
    expect(unlistedUsedToday(u({ unlistedDay: jstDay(now) - 1, unlistedToday: 7 }), now)).toBe(0);
    expect(UNLISTED_DAILY_POSTS).toBe(20);
  });
  it("名前・説明・見た目だけを変えたステージは、同じ目印になる。遊ぶ中身が違えば別の目印", () => {
    const a = validatePublish(good({ name: "A", desc: "説明", themeBullets: "neon" }));
    const b = validatePublish(good({ name: "B", authorName: "別名", bgm: 2 }));
    const c = validatePublish(good({ emitters: [em({ c: 17 })] }));
    if (!a.ok || !b.ok || !c.ok) throw new Error("validate");
    expect(contentHash(a.stage)).toBe(contentHash(b.stage));
    expect(contentHash(a.stage)).not.toBe(contentHash(c.stage));
    expect(contentHash({ ...a.stage, durationSec: 30 })).not.toBe(contentHash(a.stage));
  });
  it("ボスの見た目(場面ごとのものも)・大きさ・位置が違えば、別の目印(キャラクターのボスは当たり判定や位置が変わる)", () => {
    const b = (o: object = {}) => { const r = validatePublish(good({ mode: "boss", durationSec: 60, bossHp: 400, bossMove: 0, emitters: [em()], ...o })); if (!r.ok) throw new Error(r.error); return contentHash(r.stage); };
    expect(b({ bossLook: 5 })).not.toBe(b({ bossLook: 0 }));
    expect(b({ bossLook: 5 })).not.toBe(b({ bossLook: 6 }));
    expect(b({ bossLook: 5, bossSize: 52 })).not.toBe(b({ bossLook: 5 }));
    expect(b({ bossLook: 5, bossX: 0.3 })).not.toBe(b({ bossLook: 5 }));
    expect(b({ bossLook: 5, bossY: 0.25 })).not.toBe(b({ bossLook: 5 }));
    // 場面ごとの bossLook も比べる
    const wave = (look: number) => ({ kind: "boss", durationSec: 30, bossHp: 100, bossMove: 0, emitters: [em()], bossLook: look });
    const seq = (look: number) => { const r = validatePublish(good({ mode: "sequence", durationSec: 30, emitters: [], waves: [wave(look)] })); if (!r.ok) throw new Error(r.error); return contentHash(r.stage); };
    expect(seq(5)).not.toBe(seq(0));
    // 雑魚の見た目・名前は、これまでどおり比べない
    expect(b({ bossLook: 5, name: "べつ" })).toBe(b({ bossLook: 5 }));
  });
  it("急上昇の初めの点数は、1 日に公開した最初の 3 本まで(URL限定には付けない)", () => {
    expect(NEW_STAGE_TREND_PER_DAY).toBe(3);
    expect([0, 1, 2].map((n) => initialTrend(n, false))).toEqual([NEW_STAGE_TREND, NEW_STAGE_TREND, NEW_STAGE_TREND]);
    expect(initialTrend(3, false)).toBe(0);
    expect(initialTrend(29, false)).toBe(0);
    expect(initialTrend(0, true)).toBe(0);
  });
  it("出し直しの判定: 公開は、URL限定のものしか無ければ通す。公開中・非表示・消した非表示と同じなら断る", () => {
    expect(isDuplicatePost([], false, false)).toBe(false);
    expect(isDuplicatePost(["unlisted"], false, false)).toBe(false);   // URL限定で試してから公開
    expect(isDuplicatePost(["unlisted", "published"], false, false)).toBe(true);
    expect(isDuplicatePost(["published"], false, false)).toBe(true);
    expect(isDuplicatePost(["hidden"], false, false)).toBe(true);
    expect(isDuplicatePost([], true, false)).toBe(true);   // 非表示にされて消したもの
    // URL限定の出し直しは、同じものがあれば断る
    expect(isDuplicatePost(["unlisted"], false, true)).toBe(true);
    expect(isDuplicatePost(["published"], false, true)).toBe(true);
    expect(isDuplicatePost([], true, true)).toBe(true);
    expect(isDuplicatePost([], false, true)).toBe(false);
  });
  it("消した非表示ステージの目印は、新しいものから MAX_TOMBS 個まで。同じものは増やさない", () => {
    expect(addTomb(undefined, "a")).toEqual(["a"]);
    expect(addTomb(["b", "a"], "a")).toEqual(["a", "b"]);
    expect(addTomb(["x", 3, null], "a")).toEqual(["a", "x"]);
    const many = Array.from({ length: MAX_TOMBS }, (_, i) => `h${i}`);
    const next = addTomb(many, "new");
    expect(next.length).toBe(MAX_TOMBS);
    expect(next[0]).toBe("new");
    expect(next).not.toContain(`h${MAX_TOMBS - 1}`);
  });
  it("購入者の申告(premium)があっても、1 日 HARD_DAILY_POSTS(30)本まで", () => {
    const q = { day: 1, used: 0, extra: 0, grants: 0 };
    expect(HARD_DAILY_POSTS).toBe(30);
    expect(checkPost({ ...q, used: 29 }, true)).toBe("ok");
    expect(checkPost({ ...q, used: 30 }, true)).toBe("daily-limit");
  });
  it("始めたばかり(7 日以内)の作者は 2 人、ほかは 5 人の通報で非表示", () => {
    const now = Date.UTC(2026, 10, 15);
    expect(reportThreshold(now - 86_400_000, now)).toBe(2);
    expect(reportThreshold(now - 8 * 86_400_000, now)).toBe(5);
    expect(reportThreshold(null, now)).toBe(5);
  });
});

describe("URL の検査で、笑いの表現を URL と間違えない(3回目の検証)", () => {
  it("www… や ｗｗｗ．．． は URL ではない", () => {
    for (const t of ["むずいwww…", "神ステージwww…!", "草ｗｗｗ．．．", "www", "笑www.", "ｗｗｗ‥", "ｗｗｗ．２回目でクリア", "www.Nice", "最高www.Nice!", "wwww.Good job", "ｗｗｗ．ｎｉｃｅ"]) expect(hasLink(t), t).toBe(false);
  });
  it("本物の URL は、これまでどおり見つける", () => {
    for (const t of ["www.example.com", "www.my-site.shop", "ｗｗｗ．ｅｘａｍｐｌｅ．ｃｏｍ", "https://x", "discord․gg", "example．com"]) expect(hasLink(t), t).toBe(true);
  });
});

describe("1.4.2: 弾幕パック3・段階なし/2段階・左右からの弾の高さ・弾の形「＝」", () => {
  const boss = (o: object = {}) => good({ mode: "boss", durationSec: 60, bossHp: 400, bossMove: 0, emitters: [em()], ...o });
  it("パック3のパターンを使うと needs 7。生き残り・ボス戦のどちらでも置ける", () => {
    for (const t of ["radialLaser", "lightning", "carpetBomb", "dashShot", "implode", "pincer", "whirlwind", "bounceBall", "needle", "trackLaser", "blinkShot"]) {
      const r = validatePublish(good({ emitters: [em({ t, r: 0 })] }));
      expect(r.ok && r.stage.needs).toBe(7);
      const b = validatePublish(boss({ emitters: [em({ t, r: 0 })] }));
      expect(b.ok && b.stage.needs).toBe(7);
    }
  });
  it("落雷・挟み撃ちは向きを回せない", () => {
    expect(validatePublish(good({ emitters: [em({ t: "lightning", a: 30 })] }))).toEqual({ ok: false, error: "emitter-range" });
    expect(validatePublish(good({ emitters: [em({ t: "pincer", a: 30 })] }))).toEqual({ ok: false, error: "emitter-range" });
    expect(validatePublish(good({ emitters: [em({ t: "radialLaser", a: 30 })] })).ok).toBe(true);
  });
  it("段階の数 1・2 が選べて needs 7。1 のときは撃つ段階は 0 だけ、覚醒は付けられない", () => {
    for (const n of [1, 2]) {
      const r = validatePublish(boss({ phases: n }));
      expect(r.ok && [r.stage.phases, r.stage.needs]).toEqual([n, 7]);
    }
    expect(validatePublish(boss({ phases: 1, emitters: [em({ ph: 1 })] })).ok).toBe(false);
    expect(validatePublish(boss({ phases: 2, emitters: [em({ ph: 2 })] })).ok).toBe(true);
    expect(validatePublish(boss({ phases: 1, awaken: 2 })).ok).toBe(false);
    expect(validatePublish(boss({ phases: 0 })).ok).toBe(false);
    const seq = validatePublish(good({ mode: "sequence", durationSec: 60, emitters: [], waves: [{ kind: "boss", durationSec: 60, bossHp: 300, bossMove: 0, emitters: [em()], phases: 1 }] }));
    expect(seq.ok && [seq.stage.waves![0]!.phases, seq.stage.needs]).toEqual([1, 7]);
  });
  it("左右からの弾の高さ(yr)は sideL・sideR だけ、1 か 2。付けると needs 7", () => {
    const r = validatePublish(good({ emitters: [em({ t: "sideL", r: 10, yr: 1 }), em({ t: "sideR", r: 10, yr: 2 })] }));
    expect(r.ok && [r.stage.emitters[0]!.yr, r.stage.emitters[1]!.yr, r.stage.needs]).toEqual([1, 2, 7]);
    expect(validatePublish(good({ emitters: [em({ t: "ring", yr: 1 })] }))).toEqual({ ok: false, error: "emitter-range" });
    expect(validatePublish(good({ emitters: [em({ t: "sideL", yr: 3 })] }))).toEqual({ ok: false, error: "emitter-range" });
  });
  it("弾の形 3(棒)は見た目だけなので、needs は上がらない", () => {
    const r = validatePublish(good({ emitters: [em({ sh: 3 })] }));
    expect(r.ok && [r.stage.emitters[0]!.sh, "needs" in r.stage]).toEqual([3, false]);
    expect(validatePublish(good({ emitters: [em({ sh: 4 })] }))).toEqual({ ok: false, error: "emitter-range" });
  });
});

describe("1.4.3: 黒っぽい暗い色の弾(色の番号 5)", () => {
  it("色 5 は置けて needs 8。9 は範囲外(6 は 1.5.1 の白、7・8 は 1.5.2 の色)", () => {
    const r = validatePublish(good({ emitters: [em({ k: 5 })] }));
    expect(r.ok && r.stage.needs).toBe(8);
    expect(r.ok && r.stage.emitters[0].k).toBe(5);
    expect(validatePublish(good({ emitters: [em({ k: 9 })] }))).toEqual({ ok: false, error: "emitter-range" });
    const four = validatePublish(good({ emitters: [em({ k: 4 })] }));
    expect(four.ok && (four.stage.needs ?? 1)).toBeLessThan(8);
  });
  it("連戦の場面で使っても needs 8", () => {
    const st = { name: "連戦", authorName: "K", mode: "sequence", durationSec: 82, emitters: [], clearReplay: "AQIDBAUGBwg=",
      waves: [{ kind: "survive", durationSec: 20, emitters: [em({ e: 20, k: 5 })] }, { kind: "boss", durationSec: 60, bossHp: 400, bossMove: 1, emitters: [em()] }] };
    const r = validatePublish(st);
    expect(r).toMatchObject({ ok: true });
    expect(r.ok && r.stage.needs).toBe(8);
  });
  it("色の表は、どのテーマも9色(1.5.2 で2色増えた)", () => {
    expect(PALETTE.length).toBe(9);
    for (const p of Object.values(THEME_PALETTES)) expect(p.bullets.length).toBe(9);
  });
});

describe("1.5.1: 弾の大きさ・画面の外でも消さない・発射位置のずれ・白い弾・段階ごとの動き", () => {
  const boss = (o: object = {}) => good({ mode: "boss", durationSec: 60, bossHp: 400, bossMove: 0, emitters: [em()], ...o });
  it("白(色 6)は置けて needs 10", () => {
    const r = validatePublish(good({ emitters: [em({ k: 6 })] }));
    expect(r.ok && [r.stage.emitters[0]!.k, r.stage.needs]).toEqual([6, 10]);
  });
  it("弾の大きさは 50〜300 の 10 刻み。100 は保存しない", () => {
    const r = validatePublish(good({ emitters: [em({ sz: 150 })] }));
    expect(r.ok && [r.stage.emitters[0]!.sz, r.stage.needs]).toEqual([150, 10]);
    const std = validatePublish(good({ emitters: [em({ sz: 100 })] }));
    expect(std.ok && ["sz" in std.stage.emitters[0]!, std.stage.needs ?? 1]).toEqual([false, 1]);
    for (const bad of [40, 210, 300, 155, "150"]) expect(validatePublish(good({ emitters: [em({ sz: bad })] }))).toEqual({ ok: false, error: "emitter-range" });
  });
  it("画面の外でも消さない(om)は 1 だけ", () => {
    const r = validatePublish(good({ emitters: [em({ om: 1 })] }));
    expect(r.ok && [r.stage.emitters[0]!.om, r.stage.needs]).toEqual([1, 10]);
    expect(validatePublish(good({ emitters: [em({ om: 2 })] }))).toEqual({ ok: false, error: "emitter-range" });
  });
  it("発射位置のずれ(jr)は 10〜150 の 10 刻み", () => {
    const r = validatePublish(good({ emitters: [em({ jr: 40 })] }));
    expect(r.ok && [r.stage.emitters[0]!.jr, r.stage.needs]).toEqual([40, 10]);
    for (const bad of [5, 160, 45]) expect(validatePublish(good({ emitters: [em({ jr: bad })] }))).toEqual({ ok: false, error: "emitter-range" });
  });
  it("段階ごとの動き(pm)は、段階の数と同じ長さの 0〜11。ボスだけ", () => {
    const r = validatePublish(boss({ bossMove: 1, pm: [1, 4, 6] }));
    expect(r.ok && [r.stage.pm, r.stage.needs]).toEqual([[1, 4, 6], 10]);
    // 全部が bossMove と同じなら入れない
    const same = validatePublish(boss({ bossMove: 2, pm: [2, 2, 2] }));
    expect(same.ok && ["pm" in same.stage, (same.stage.needs ?? 1) < 10]).toEqual([false, true]);
    expect(validatePublish(boss({ bossMove: 1, pm: [1, 4] })).ok).toBe(false);
    expect(validatePublish(boss({ bossMove: 1, pm: [1, 4, 13] })).ok).toBe(false);
    expect(validatePublish(good({ pm: [1, 4, 6] })).ok).toBe(false);
    const seq = validatePublish(good({ mode: "sequence", durationSec: 60, emitters: [], waves: [{ kind: "boss", durationSec: 60, bossHp: 300, bossMove: 0, emitters: [em()], pm: [0, 5, 6] }] }));
    expect(seq.ok && [seq.stage.waves![0]!.pm, seq.stage.needs]).toEqual([[0, 5, 6], 10]);
  });
  it("動かない(11)は 1.5.6 から。使うステージは needs: 13", () => {
    const r = validatePublish(boss({ bossMove: 11 }));
    expect(r.ok && [r.stage.bossMove, r.stage.needs]).toEqual([11, 13]);
    const pm = validatePublish(boss({ bossMove: 1, pm: [1, 11, 4] }));
    expect(pm.ok && pm.stage.needs).toBe(13);
    const seq = validatePublish(good({ mode: "sequence", durationSec: 60, emitters: [], waves: [{ kind: "boss", durationSec: 60, bossHp: 300, bossMove: 11, emitters: [em()] }] }));
    expect(seq.ok && seq.stage.needs).toBe(13);
    expect(validatePublish(boss({ bossMove: 13 })).ok).toBe(false);
  });
  it("自機を追う(12)は 1.6.0 から。使うステージは needs: 14", () => {
    const r = validatePublish(boss({ bossMove: 12 }));
    expect(r.ok && [r.stage.bossMove, r.stage.needs]).toEqual([12, 14]);
    const pm = validatePublish(boss({ bossMove: 1, pm: [1, 12, 4] }));
    expect(pm.ok && pm.stage.needs).toBe(14);
  });
  it("動かない(11)のボスは、0 と同じ場所で止まる", () => {
    for (let t = 0; t < 30; t += 0.37) expect(bossPoint(11, t)).toEqual(bossPoint(0, t));
  });
});

describe("1.5.2: 耐久の段階・8色目と9色目の弾", () => {
  const boss = (o: object = {}) => good({ mode: "boss", durationSec: 60, bossHp: 400, bossMove: 0, emitters: [em()], ...o });
  it("色 7・8 は置けて needs 11", () => {
    for (const k of [7, 8]) {
      const r = validatePublish(good({ emitters: [em({ k })] }));
      expect(r.ok && [r.stage.emitters[0]!.k, r.stage.needs]).toEqual([k, 11]);
    }
  });
  it("光線の予告(bc)と照射(bf)は 0.1 刻み。予告の 1 秒は保存しない", () => {
    const r = validatePublish(good({ emitters: [em({ t: "chargeBeam", bc: 0.4, bf: 1.2 })] }));
    expect(r.ok && [r.stage.emitters[0]!.bc, r.stage.emitters[0]!.bf, r.stage.needs]).toEqual([0.4, 1.2, 11]);
    const std = validatePublish(good({ emitters: [em({ t: "chargeBeam", bc: 1 })] }));
    expect(std.ok && ["bc" in std.stage.emitters[0]!, (std.stage.needs ?? 1) < 11]).toEqual([false, true]);
    for (const bad of [{ bc: 0.2 }, { bc: 3.1 }, { bc: 0.45 }, { bc: "1" }, { bf: 0 }, { bf: 3.5 }, { bf: 0.55 }]) expect(validatePublish(good({ emitters: [em({ t: "chargeBeam", ...bad })] }))).toEqual({ ok: false, error: "emitter-range" });
  });
  it("発射台の名前(nm。作る人のメモ)は、保存しない", () => {
    const r = validatePublish(good({ emitters: [em({ nm: "メモ" })] }));
    expect(r.ok && "nm" in r.stage.emitters[0]!).toBe(false);
  });
  it("耐久の段階(pd)は、段階の数と同じ長さの 0 か 3〜60。ボス戦と連戦のボスだけ", () => {
    const r = validatePublish(boss({ pd: [0, 12, 60] }));
    expect(r.ok && [r.stage.pd, r.stage.needs]).toEqual([[0, 12, 60], 11]);
    const none = validatePublish(boss({ pd: [0, 0, 0] }));
    expect(none.ok && ["pd" in none.stage, (none.stage.needs ?? 1) < 11]).toEqual([false, true]);
    for (const bad of [[0, 12], [0, 2, 0], [0, 61, 0], [0, 4.5, 0], "5", [0, "5", 0]]) expect(validatePublish(boss({ pd: bad })).ok).toBe(false);
    expect(validatePublish(boss({ phases: 1, pd: [5] })).ok).toBe(false);
    expect(validatePublish(good({ pd: [0, 12, 0] })).ok).toBe(false);
    expect(validatePublish(boss({ mode: "damage", bossHp: undefined, pd: [0, 12, 0] })).ok).toBe(false);
    const seq = validatePublish(good({ mode: "sequence", durationSec: 60, emitters: [], waves: [{ kind: "boss", durationSec: 60, bossHp: 300, bossMove: 0, emitters: [em()], pd: [0, 5, 0] }] }));
    expect(seq.ok && [seq.stage.waves![0]!.pd, seq.stage.needs]).toEqual([[0, 5, 0], 11]);
  });
});

describe("1.5.4: 逆再生・発射台の動き・1 より遅い弾", () => {
  const boss = (o: object = {}) => good({ mode: "boss", durationSec: 60, bossHp: 400, bossMove: 0, emitters: [em()], ...o });
  it("逆再生(rv)は 1 だけ。竜王の大技には付けられない。needs 12", () => {
    const r = validatePublish(good({ emitters: [em({ rv: 1 })] }));
    expect(r.ok && [r.stage.emitters[0]!.rv, r.stage.needs]).toEqual([1, 12]);
    expect(validatePublish(good({ emitters: [em({ rv: 2 })] }))).toEqual({ ok: false, error: "emitter-range" });
    expect(validatePublish(boss({ bossLook: 13, emitters: [em({ t: "dragonBreath", rv: 1 })] })).ok).toBe(false);
  });
  it("発射台の動き(mv)は 1〜7(7 の螺旋は 1.6.3 から)。幅 10〜150 の 10 刻み・1周 1〜10 秒の 0.5 刻み。標準の値は保存しない", () => {
    const r = validatePublish(good({ emitters: [em({ mv: 4, mw: 90, mt: 2.5 })] }));
    expect(r.ok && [r.stage.emitters[0]!.mv, r.stage.emitters[0]!.mw, r.stage.emitters[0]!.mt, r.stage.needs]).toEqual([4, 90, 2.5, 12]);
    const std = validatePublish(good({ emitters: [em({ mv: 1, mw: 60, mt: 4 })] }));
    expect(std.ok && ["mw" in std.stage.emitters[0]!, "mt" in std.stage.emitters[0]!]).toEqual([false, false]);
    for (const bad of [{ mv: 8 }, { mv: 1, mw: 5 }, { mv: 1, mw: 155 }, { mv: 1, mw: 45 }, { mv: 1, mt: 0.5 }, { mv: 1, mt: 2.2 }, { mw: 80 }, { mt: 3 }])
      expect(validatePublish(good({ emitters: [em(bad)] }))).toEqual({ ok: false, error: "emitter-range" });
  });
  it("動かせるのは、位置を使う発射台だけ。ボス戦は「決めた場所」(p = 1)のときだけ", () => {
    expect(validatePublish(good({ emitters: [em({ t: "rain", mv: 1 })] })).ok).toBe(false);
    expect(validatePublish(boss({ emitters: [em({ mv: 1 })] })).ok).toBe(false);
    const ok = validatePublish(boss({ emitters: [em({ mv: 6, p: 1 })] }));
    expect(ok.ok && ok.stage.emitters[0]!.mv).toBe(6);
  });
  it("弾の速さは 0.1 まで。1 より遅い弾は needs 12", () => {
    const r = validatePublish(good({ emitters: [em({ v: 0.1 })] }));
    expect(r.ok && [r.stage.emitters[0]!.v, r.stage.needs]).toEqual([0.1, 12]);
    expect(validatePublish(good({ emitters: [em({ v: 0.05 })] }))).toEqual({ ok: false, error: "emitter-range" });
    const one = validatePublish(good({ emitters: [em({ v: 1 })] }));
    expect(one.ok && (one.stage.needs ?? 1) < 12).toBe(true);
  });
});

describe("1.6.0: 撃つ・止める・下でもはね返る・回復の弾・大きさの変化・弾幕パック4・段階で弾を残す・会話", () => {
  const boss = (o: object = {}) => good({ mode: "boss", durationSec: 60, bossHp: 400, bossMove: 0, emitters: [em()], ...o });
  const needsOf = (r: ReturnType<typeof validatePublish>) => (r.ok ? r.stage.needs ?? 1 : -1);

  it("撃つ・止める(bn/bo)は 2 つそろって 0.5〜30 秒・0.5 刻み。使うと needs: 14", () => {
    const r = validatePublish(good({ emitters: [em({ bn: 1.5, bo: 2 })] }));
    expect(r.ok && [r.stage.emitters[0]!.bn, r.stage.emitters[0]!.bo, r.stage.needs]).toEqual([1.5, 2, 14]);
    for (const bad of [{ bn: 1 }, { bo: 1 }, { bn: 0.3, bo: 1 }, { bn: 1, bo: 31 }, { bn: 1.2, bo: 1 }]) expect(validatePublish(good({ emitters: [em(bad)] }))).toEqual({ ok: false, error: "emitter-range" });
  });

  it("下でもはね返る(bb)・回復の弾(hl)は 1 だけ。使うと needs: 14", () => {
    for (const ok of [{ bb: 1 }, { hl: 1 }]) expect(needsOf(validatePublish(good({ emitters: [em(ok)] })))).toBe(14);
    for (const bad of [{ bb: 2 }, { hl: true }, { hl: 0.5 }]) expect(validatePublish(good({ emitters: [em(bad)] }))).toEqual({ ok: false, error: "emitter-range" });
  });

  it("大きさの変化(gz)は 0〜300 の 10 刻み、時間(gt)は gz があるときだけ。使うと needs: 14", () => {
    const r = validatePublish(good({ emitters: [em({ gz: 0, gt: 3.5 })] }));
    expect(r.ok && [r.stage.emitters[0]!.gz, r.stage.emitters[0]!.gt, r.stage.needs]).toEqual([0, 3.5, 14]);
    const std = validatePublish(good({ emitters: [em({ gz: 200, gt: 2 })] }));
    expect(std.ok && "gt" in std.stage.emitters[0]!).toBe(false);   // 標準の時間(2秒)は保存しない
    for (const bad of [{ gz: 305 }, { gz: 15 }, { gz: -10 }, { gt: 3 }, { gz: 100, gt: 11 }]) expect(validatePublish(good({ emitters: [em(bad)] }))).toEqual({ ok: false, error: "emitter-range" });
  });

  it("弾幕パック4のパターンを使うと needs: 14。決まった場所から撃たないパターンは位置の動き・ずれを付けない", () => {
    for (const t of ["zoneRain", "encircle", "slideLaser", "uprising", "pinball", "wrapShot", "trailDrop", "stepShot", "pendulum", "constellation", "proximity"]) {
      const r = validatePublish(good({ emitters: [em({ t, r: 10 })] }));
      expect(r.ok && [r.stage.emitters[0]!.t, r.stage.needs]).toEqual([t, 14]);
    }
  });

  it("段階で弾を残す(kb)はボスだけ。使うと needs: 14", () => {
    const r = validatePublish(boss({ kb: true }));
    expect(r.ok && [r.stage.kb, r.stage.needs]).toEqual([true, 14]);
    const off = validatePublish(boss({ kb: false }));
    expect(off.ok && ["kb" in off.stage, needsOf(off) < 14]).toEqual([false, true]);
    expect(validatePublish(good({ kb: true })).ok).toBe(false);
  });

  it("会話はボスだけ。12 行・名前 10 文字・せりふ 60 文字まで。空のせりふは捨て、リンク・NGワードは拒否。古いアプリは会話を飛ばすだけなので needs は上げない", () => {
    const r = validatePublish(boss({ talk: [{ w: 0, n: " 魔王 ", x: "よく来たな" }, { w: 1, x: "  " }, { w: 1, x: "負けない!" }] }));
    expect(r.ok && r.stage.talk).toEqual([{ w: 0, n: "魔王", x: "よく来たな" }, { w: 1, x: "負けない!" }]);
    expect(needsOf(r) < 14).toBe(true);
    const empty = validatePublish(boss({ talk: [{ w: 0, x: "" }] }));
    expect(empty.ok && "talk" in empty.stage).toBe(false);
    const line = { w: 0, x: "あ" };
    expect(validatePublish(boss({ talk: Array(13).fill(line) })).ok).toBe(false);
    expect(validatePublish(boss({ talk: [{ w: 2, x: "あ" }] })).ok).toBe(false);
    expect(validatePublish(boss({ talk: [{ w: 0, n: "あ".repeat(11), x: "あ" }] })).ok).toBe(false);
    expect(validatePublish(boss({ talk: [{ w: 0, x: "あ".repeat(61) }] })).ok).toBe(false);
    expect(validatePublish(boss({ talk: [{ w: 0, x: "1行目\n2行目\n3行目" }] })).ok).toBe(false);
    expect(validatePublish(boss({ talk: [{ w: 0, x: "https://example.com を見て" }] }))).toEqual({ ok: false, error: "talk-link" });
    expect(validatePublish(boss({ talk: [{ w: 0, x: "死ね" }] }))).toEqual({ ok: false, error: "talk-ng-word" });
    expect(validatePublish(boss({ talk: [{ w: 0, n: "fuck", x: "やあ" }] }))).toEqual({ ok: false, error: "talk-ng-word" });
    expect(validatePublish(good({ talk: [line] })).ok).toBe(false);   // 生き残りには会話を付けられない
  });

  it("やられる直前のせりふ(dtalk)はボス戦と連戦のボスの場面だけ。会話と同じ決まり(NGワード・リンクは拒否)で、needs は上げない", () => {
    const r = validatePublish(boss({ dtalk: [{ w: 0, n: "魔王", x: "ば、ばかな…" }, { w: 1, x: " " }] }));
    expect(r.ok && [r.stage.dtalk, needsOf(r) < 14]).toEqual([[{ w: 0, n: "魔王", x: "ば、ばかな…" }], true]);
    expect(validatePublish(boss({ dtalk: [{ w: 0, x: "死ね" }] }))).toEqual({ ok: false, error: "talk-ng-word" });
    expect(validatePublish(boss({ dtalk: [{ w: 0, x: "www.example.com" }] }))).toEqual({ ok: false, error: "talk-link" });
    expect(validatePublish(boss({ dtalk: Array(13).fill({ w: 0, x: "あ" }) })).ok).toBe(false);
    expect(validatePublish(good({ dtalk: [{ w: 0, x: "あ" }] })).ok).toBe(false);
    // ダメージ勝負はボスを倒さないので付けられない(ボス前の会話は付けられる)
    expect(validatePublish(boss({ mode: "damage", talk: [{ w: 0, x: "あ" }] })).ok).toBe(true);
    expect(validatePublish(boss({ mode: "damage", dtalk: [{ w: 0, x: "あ" }] })).ok).toBe(false);
  });
});

describe("撃つ・止める(burstResume)", () => {
  it("撃ち始めの時刻ちょうどでも、小数の誤差で同じ時刻を返し続けない(必ず先へ進む)", () => {
    for (let s = 0; s <= 3.0001; s += 0.1) {
      for (let on = 0.5; on <= 3; on += 0.5) {
        for (let off = 0.5; off <= 3; off += 0.5) {
          const m = { t: "ring", x: 0.5, y: 0.2, s, e: 60, i: 0.1, c: 8, v: 2, r: 0, k: 0, ph: 0, bn: on, bo: off } as never;
          let t = s;
          for (let n = 0; n < 400; n++) {
            const r = burstResume(m, t);
            if (r !== null) { expect(r).toBeGreaterThan(t); t = r; } else t += 0.1;
          }
        }
      }
    }
  });
});

describe("1.6.3: 発射台の下の位置・72発・動きの向き・螺旋・はじける数・曲がり具合・円の広さ・衛星がついていく", () => {
  it("画面の下のほうの発射台・37発以上は needs 15。0.6・36 までは今まで通り", () => {
    const low = validatePublish(good({ emitters: [em({ y: 0.95, c: 72 })] }));
    expect(low.ok && [low.stage.emitters[0]!.y, low.stage.emitters[0]!.c, low.stage.needs]).toEqual([0.95, 72, 15]);
    const old = validatePublish(good({ emitters: [em({ y: 0.6, c: 36 })] }));
    expect(old.ok && old.stage.needs).not.toBe(15);
  });
  it("動きの向き・始まりの位置・螺旋。自機を追う・動かない発射台には付けられない", () => {
    const r = validatePublish(good({ emitters: [em({ mv: 7, mr: 1, ma: 120 })] }));
    expect(r.ok && [r.stage.emitters[0]!.mv, r.stage.emitters[0]!.mr, r.stage.emitters[0]!.ma, r.stage.needs]).toEqual([7, 1, 120, 15]);
    for (const bad of [{ mr: 1 }, { ma: 90 }, { mv: 6, mr: 1 }, { mv: 3, ma: 50 }, { mv: 3, ma: 360 }, { mv: 3, mr: 2 }])
      expect(validatePublish(good({ emitters: [em(bad)] }))).toEqual({ ok: false, error: "emitter-range" });
  });
  it("はじける数・曲がり具合・円の広さ・ついていくは、効くパターンだけ", () => {
    const r = validatePublish(good({ emitters: [em({ t: "split", bk: 12 }), em({ t: "swirl", cv: 250 }), em({ t: "orbit", ow: 160, fo: 1 }), em({ t: "whirlwind", ow: 40 })] }));
    expect(r.ok && r.stage.emitters.map((m) => [m.bk, m.cv, m.ow, m.fo])).toEqual([[12, undefined, undefined, undefined], [undefined, 250, undefined, undefined], [undefined, undefined, 160, 1], [undefined, undefined, 40, undefined]]);
    expect(r.ok && r.stage.needs).toBe(15);
    for (const bad of [{ bk: 6 }, { t: "split", bk: 1 }, { t: "split", bk: 25 }, { cv: 120 }, { t: "swirl", cv: 125 }, { t: "swirl", cv: 310 }, { ow: 150 }, { t: "orbit", ow: 20 }, { t: "whirlwind", fo: 1 }, { t: "orbit", fo: 2 }])
      expect(validatePublish(good({ emitters: [em(bad)] }))).toEqual({ ok: false, error: "emitter-range" });
  });
});

describe("1.6.3: 発射台を増やす", () => {
  it("17個以上は needs 15。16個までは今まで通り。40個まで", () => {
    const many = validatePublish(good({ emitters: Array.from({ length: 40 }, () => em()) }));
    expect(many.ok && [many.stage.emitters.length, many.stage.needs]).toEqual([40, 15]);
    const sixteen = validatePublish(good({ emitters: Array.from({ length: 16 }, () => em()) }));
    expect(sixteen.ok && sixteen.stage.needs).not.toBe(15);
  });
});

describe("1.7.0: 撃ち始め・上の端の反射・光線の太さ・弾に乗る発射台・弾の演出・段階ごとの位置・パック5", () => {
  const boss = (o: object = {}) => good({ mode: "boss", durationSec: 60, bossHp: 400, bossMove: 1, ...o });
  it("撃ち始めはボスだけ。needs 16", () => {
    const r = validatePublish(boss({ emitters: [em({ bs: 2.5 })] }));
    expect(r.ok && [r.stage.emitters[0]!.bs, r.stage.needs]).toEqual([2.5, 16]);
    expect(validatePublish(good({ emitters: [em({ bs: 2.5 })] }))).toEqual({ ok: false, error: "emitter-range" });
    for (const bs of [0.3, 60.5, -1]) expect(validatePublish(boss({ emitters: [em({ bs })] })).ok).toBe(false);
  });
  it("光線の太さは、光線のパターンだけ", () => {
    const r = validatePublish(good({ emitters: [em({ t: "chargeBeam", bw: 200 }), em({ t: "wideBeam" })] }));
    expect(r.ok && [r.stage.emitters[0]!.bw, r.stage.needs]).toEqual([200, 16]);
    for (const bad of [{ bw: 200 }, { t: "chargeBeam", bw: 20 }, { t: "chargeBeam", bw: 405 }]) expect(validatePublish(good({ emitters: [em(bad)] }))).toEqual({ ok: false, error: "emitter-range" });
  });
  it("弾に乗せられるのは、ほかの発射台の、飛んでいく弾だけ(1段まで)", () => {
    const r = validatePublish(good({ emitters: [em(), em({ cr: 1 })] }));
    expect(r.ok && [r.stage.emitters[1]!.cr, r.stage.needs]).toEqual([1, 16]);
    for (const list of [[em({ cr: 1 })], [em({ t: "chargeBeam" }), em({ cr: 1 })], [em(), em({ cr: 1 }), em({ cr: 2 })]])
      expect(validatePublish(good({ emitters: list }))).toEqual({ ok: false, error: "emitter-carrier" });
    expect(validatePublish(good({ emitters: [em(), em({ cr: 3 })] }))).toEqual({ ok: false, error: "emitter-range" });
    expect(validatePublish(good({ emitters: [em(), em({ cr: 1, mv: 1 })] }))).toEqual({ ok: false, error: "emitter-range" });
  });
  it("弾の演出・絵だけの動きは見た目だけなので、needs を上げない。尾は短め・長めのどちらか", () => {
    const r = validatePublish(good({ emitters: [em({ fx: 57 })] }));
    expect(r.ok && [r.stage.emitters[0]!.fx, r.stage.needs === 16]).toEqual([57, false]);
    for (const fx of [6, 64, 0]) expect(validatePublish(good({ emitters: [em({ fx })] })).ok).toBe(false);
    const b = validatePublish(boss({ bmo: 1 }));
    expect(b.ok && [b.stage.bmo, b.stage.needs === 16]).toEqual([1, false]);
    expect(validatePublish(boss({ bmo: 7 })).ok).toBe(false);
  });
  it("段階ごとのボスの位置は、段階の数と同じ長さ。全部同じなら入れない", () => {
    const r = validatePublish(boss({ hx: [0.5, 0.3, 0.7], hy: [0.2, 0.2, 0.25] }));
    expect(r.ok && [r.stage.hx, r.stage.hy, r.stage.needs]).toEqual([[0.5, 0.3, 0.7], [0.2, 0.2, 0.25], 16]);
    const same = validatePublish(boss({ hx: [0.5, 0.5, 0.5], hy: [0.2, 0.2, 0.2] }));
    expect(same.ok && same.stage.hx).toBe(undefined);
    expect(validatePublish(boss({ hx: [0.5, 0.3], hy: [0.2, 0.2] })).ok).toBe(false);
    expect(validatePublish(boss({ hx: [0.5, 0.9, 0.5], hy: [0.2, 0.2, 0.2] })).ok).toBe(false);
  });
  it("自分用のロック(lk)は、付いていても公開の内容には入らない", () => {
    const r = validatePublish(good({ emitters: [em({ lk: ["all"] })] }));
    expect(r.ok && "lk" in r.stage.emitters[0]!).toBe(false);
  });
});
