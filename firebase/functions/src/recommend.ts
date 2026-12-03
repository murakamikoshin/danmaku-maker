import type { Firestore } from "firebase-admin/firestore";

/**
 * 世界のステージ一覧の「おすすめ」(1.5.4)。
 * - 並びの点数 rec = 4×log2(1+いいね) + 2×log2(1+遊ばれた数) + 新着の点(出した直後は 10 点、3日ごとに半分)
 * - 言語 lg = 作者の端末の言語(先頭2文字)。分からないもの(und)・保存されていない昔のステージは日本語(ja)扱い
 * アプリは「同じ言語(lg == 自分の言語)」→(対応していない言語の人は英語)→「それ以外(lg not-in …)」の順に、rec の高い順で読む
 */
export const REC_LIKE_WEIGHT = 4;
export const REC_PLAY_WEIGHT = 2;
export const REC_NEW_BONUS = 10;
export const REC_NEW_HALF_LIFE_MS = 3 * 24 * 3600 * 1000;
/** 新着の点を、時間に合わせて減らし直す期間(これより古いステージの新着の点は 0 にする。14日で 0.4 点まで減っている) */
export const REC_FRESH_WINDOW_MS = 14 * 24 * 3600 * 1000;

const round3 = (x: number) => Math.round(x * 1000) / 1000;

/** 新着の点(出してからの時間で減る。窓を過ぎたら 0) */
export function freshBonus(createdMs: number, now: number): number {
  const age = Math.max(0, now - createdMs);
  if (age >= REC_FRESH_WINDOW_MS) return 0;
  return REC_NEW_BONUS * 0.5 ** (age / REC_NEW_HALF_LIFE_MS);
}

/** おすすめの点数(小数3桁に丸める。保存し直すかの判断がぶれないように) */
export function recScore(likes: number, plays: number, createdMs: number, now: number): number {
  const l = Math.max(0, likes || 0), p = Math.max(0, plays || 0);
  return round3(REC_LIKE_WEIGHT * Math.log2(1 + l) + REC_PLAY_WEIGHT * Math.log2(1 + p) + freshBonus(createdMs, now));
}

/** ステージに保存する言語(lang から)。und・なし・おかしな値は ja */
export function langGroup(lang: unknown): string {
  if (typeof lang !== "string") return "ja";
  const two = lang.slice(0, 2).toLowerCase();
  return /^[a-z]{2}$/.test(two) && lang.toLowerCase() !== "und" ? two : "ja";
}

/** Firestore の createdAt(Timestamp / 数 / なし)をミリ秒に。なければ now(新着扱い) */
export function createdMillis(v: unknown, now: number): number {
  if (typeof v === "number") return v;
  const t = v as { toMillis?: () => number } | undefined;
  return typeof t?.toMillis === "function" ? t.toMillis() : now;
}

/** 保存し直すほど変わったか(小さな変化で毎時書き込まない) */
export const REC_MIN_CHANGE = 0.05;

const REC_DONE_DOC = "meta/recBackfill";

/**
 * これまでのステージに、lg と rec を付ける(1.5.4 の前に出たステージ)。全部に付け終わったら記録して、以後は何もしない。
 * 1回に maxWrites 件まで書く(定期処理の時間内に収める。続きは次の回)。返すのは、書いたステージの数
 */
export async function backfillRecommend(db: Firestore, now: number, pageSize = 200, maxWrites = 2000): Promise<number> {
  if ((await db.doc(REC_DONE_DOC).get()).exists) return 0;
  let updated = 0;
  let last: FirebaseFirestore.QueryDocumentSnapshot | undefined;
  for (;;) {
    let q = db.collection("stages").orderBy("__name__").limit(pageSize);
    if (last) q = q.startAfter(last);
    const snap = await q.get();
    const batch = db.batch();
    let n = 0;
    for (const doc of snap.docs) {
      if (typeof doc.get("lg") === "string" && typeof doc.get("rec") === "number") continue;
      batch.update(doc.ref, {
        lg: langGroup(doc.get("lang")),
        rec: recScore(doc.get("likes") ?? 0, doc.get("plays") ?? 0, createdMillis(doc.get("createdAt"), now), now),
      });
      n++;
    }
    if (n > 0) await batch.commit();
    updated += n;
    if (snap.size < pageSize) break;
    if (updated >= maxWrites) return updated;   // 続きは次の回(終わった印は付けない)
    last = snap.docs[snap.docs.length - 1];
  }
  await db.doc(REC_DONE_DOC).set({ doneAt: now, updated });
  return updated;
}

/**
 * 新着の点を、いまの時刻に合わせて減らし直す(出してから14日と少しのステージだけ。それより古いものは新着の点が 0 で、変わらない)。
 * いいね・プレイのときは、その書き込みの中で点数を付け直している。返すのは、書いたステージの数
 */
export async function refreshRecommend(db: Firestore, now: number): Promise<number> {
  // 窓を過ぎた直後のものも、新着の点を 0 にするために1日分余計に見る
  const since = new Date(now - REC_FRESH_WINDOW_MS - 24 * 3600 * 1000);
  const snap = await db.collection("stages").where("createdAt", ">=", since).get();
  let updated = 0;
  let batch = db.batch();
  for (const doc of snap.docs) {
    const next = recScore(doc.get("likes") ?? 0, doc.get("plays") ?? 0, createdMillis(doc.get("createdAt"), now), now);
    const cur = doc.get("rec");
    const lg = doc.get("lg");
    if (typeof cur === "number" && Math.abs(cur - next) < REC_MIN_CHANGE && typeof lg === "string") continue;
    batch.update(doc.ref, { rec: next, ...(typeof lg === "string" ? {} : { lg: langGroup(doc.get("lang")) }) });
    updated++;
    if (updated % 400 === 0) { await batch.commit(); batch = db.batch(); }
  }
  if (updated % 400 !== 0) await batch.commit();
  return updated;
}
