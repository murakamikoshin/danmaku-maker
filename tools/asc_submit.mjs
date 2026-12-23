// App Store Connect API で、新しいバージョンを作って(なければ)、新機能の文を入れ、ビルドを選んで、審査へ提出する。
// 使い方: ASC_KEY_ID / ASC_ISSUER_ID / ASC_KEY_PATH と、VERSION(例 1.5.6)・BUILD(ビルド番号)を環境変数で渡して
//   node tools/asc_submit.mjs
// 新機能の文は docs/whats_new/<VERSION>.json(言語ごと)。リリースの仕方(承認後すぐ等)は、いま配信中のバージョンに合わせる。
// SUBMIT=0 にすると、提出の手前(ビルドを選ぶところ)で止まる。
// RELEASE_TYPE(MANUAL / AFTER_APPROVAL)を渡すと、リリースの仕方をそれにする(サーバーのデプロイを待つときは MANUAL)。
// そのバージョンがすでに審査中(審査待ち)で、別のビルドを選びたいときは、審査を取り下げてから選び直して出し直す。
import { createSign } from "node:crypto";
import { readFileSync } from "node:fs";

const { ASC_KEY_ID: kid, ASC_ISSUER_ID: iss, ASC_KEY_PATH: keyPath, VERSION: version, BUILD: build } = process.env;
const submit = process.env.SUBMIT !== "0";
const releaseType = process.env.RELEASE_TYPE || undefined;
const APP_ID = process.env.ASC_APP_ID ?? "6824245206";
if (!kid || !iss || !keyPath || !version || !build) throw new Error("ASC_KEY_ID / ASC_ISSUER_ID / ASC_KEY_PATH / VERSION / BUILD が要る");

const b64 = (o) => Buffer.from(typeof o === "string" ? o : JSON.stringify(o)).toString("base64url");
function token() {
  const now = Math.floor(Date.now() / 1000);
  const head = b64({ alg: "ES256", kid, typ: "JWT" }), body = b64({ iss, iat: now, exp: now + 900, aud: "appstoreconnect-v1" });
  const sig = createSign("SHA256").update(`${head}.${body}`).sign({ key: readFileSync(keyPath, "utf8"), dsaEncoding: "ieee-p1363" }).toString("base64url");
  return `${head}.${body}.${sig}`;
}
const API = "https://api.appstoreconnect.apple.com/v1";
async function api(method, path, data) {
  const res = await fetch(path.startsWith("http") ? path : `${API}${path}`, {
    method, headers: { Authorization: `Bearer ${token()}`, "Content-Type": "application/json" },
    body: data ? JSON.stringify({ data }) : undefined,
  });
  const text = await res.text();
  if (!res.ok) throw new Error(`${method} ${path}: ${res.status} ${text}`);
  return text ? JSON.parse(text) : {};
}
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// 1) バージョン(なければ作る)
const versions = (await api("GET", `/apps/${APP_ID}/appStoreVersions?filter[platform]=IOS&limit=20`)).data;
const live = versions.find((v) => v.attributes.appStoreState === "READY_FOR_SALE");
let ver = versions.find((v) => v.attributes.versionString === version);
if (!ver) {
  const attrs = { platform: "IOS", versionString: version };
  const rt = releaseType ?? live?.attributes.releaseType;
  if (rt) attrs.releaseType = rt;
  ver = (await api("POST", "/appStoreVersions", { type: "appStoreVersions", attributes: attrs, relationships: { app: { data: { type: "apps", id: APP_ID } } } })).data;
  console.log(`バージョン ${version} を作った(リリースの仕方: ${attrs.releaseType ?? "既定"})`);
} else {
  console.log(`バージョン ${version} はある(状態: ${ver.attributes.appStoreState})`);
}

// 1.4) 同じビルドがもう審査待ちなら、取り下げずに、リリースの仕方だけ変える
if (["WAITING_FOR_REVIEW", "IN_REVIEW"].includes(ver.attributes.appStoreState)) {
  const cur = (await api("GET", `/appStoreVersions/${ver.id}/build`)).data;
  if (cur?.attributes.version === String(build)) {
    if (releaseType && ver.attributes.releaseType !== releaseType) {
      await api("PATCH", `/appStoreVersions/${ver.id}`, { type: "appStoreVersions", id: ver.id, attributes: { releaseType } });
    }
    const v = (await api("GET", `/appStoreVersions/${ver.id}`)).data.attributes;
    console.log(`ビルド ${build} は審査に出ている(状態: ${v.appStoreState} / リリースの仕方: ${v.releaseType})`);
    process.exit(0);
  }
}

// 1.5) 審査中(審査待ち)なら、取り下げて、選び直せる状態に戻す
const inReview = ["WAITING_FOR_REVIEW", "IN_REVIEW", "READY_FOR_REVIEW"];
if (inReview.includes(ver.attributes.appStoreState)) {
  const subs = (await api("GET", `/reviewSubmissions?filter[app]=${APP_ID}&filter[platform]=IOS&filter[state]=WAITING_FOR_REVIEW,IN_REVIEW,UNRESOLVED_ISSUES&limit=10`)).data;
  for (const s of subs) {
    await api("PATCH", `/reviewSubmissions/${s.id}`, { type: "reviewSubmissions", id: s.id, attributes: { canceled: true } });
    console.log(`審査を取り下げた(${s.id})`);
  }
  for (let i = 0; i < 40; i++) {
    await sleep(15_000);
    ver = (await api("GET", `/appStoreVersions/${ver.id}`)).data;
    console.log(`  取り下げ待ち(${ver.attributes.appStoreState})`);
    if (!inReview.includes(ver.attributes.appStoreState)) break;
  }
  if (inReview.includes(ver.attributes.appStoreState)) throw new Error("審査の取り下げが終わらなかった");
}
// 1.6) 審査に通って、配信ボタン待ち(手動配信)なら、その承認を取り下げて、ビルドを選び直せる状態に戻す
// (まだ配信していない版だけ。配信中の版には触らない)
if (ver.attributes.appStoreState === "PENDING_DEVELOPER_RELEASE") {
  const cur = (await api("GET", `/appStoreVersions/${ver.id}/build`)).data;
  if (cur?.attributes.version === String(build)) { console.log(`ビルド ${build} は、もう審査に通っている(配信ボタン待ち)`); process.exit(0); }
  const s = (await api("GET", `/appStoreVersions/${ver.id}/appStoreVersionSubmission`)).data;
  if (!s) throw new Error("取り下げる提出が見つからない");
  await api("DELETE", `/appStoreVersionSubmissions/${s.id}`);
  console.log(`配信ボタン待ちの版(ビルド ${cur?.attributes.version})を取り下げた`);
  for (let i = 0; i < 40; i++) {
    await sleep(15_000);
    ver = (await api("GET", `/appStoreVersions/${ver.id}`)).data;
    console.log(`  取り下げ待ち(${ver.attributes.appStoreState})`);
    if (ver.attributes.appStoreState !== "PENDING_DEVELOPER_RELEASE") break;
  }
  if (ver.attributes.appStoreState === "PENDING_DEVELOPER_RELEASE") throw new Error("取り下げが終わらなかった");
}
if (releaseType && ver.attributes.releaseType !== releaseType) {
  await api("PATCH", `/appStoreVersions/${ver.id}`, { type: "appStoreVersions", id: ver.id, attributes: { releaseType } });
  console.log(`リリースの仕方: ${releaseType}`);
}

// 2) 新機能の文
const notes = JSON.parse(readFileSync(new URL(`../docs/whats_new/${version}.json`, import.meta.url), "utf8"));
const pick = (locale) => notes[locale] ?? notes[locale.split("-")[0]] ?? notes.en;
const locs = (await api("GET", `/appStoreVersions/${ver.id}/appStoreVersionLocalizations?limit=50`)).data;
for (const l of locs) {
  const text = pick(l.attributes.locale);
  await api("PATCH", `/appStoreVersionLocalizations/${l.id}`, { type: "appStoreVersionLocalizations", id: l.id, attributes: { whatsNew: text } });
  console.log(`  新機能の文: ${l.attributes.locale}`);
}

// 3) ビルド(処理が終わるまで待つ。最大 60 分)
let b;
for (let i = 0; i < 120; i++) {
  const list = (await api("GET", `/builds?filter[app]=${APP_ID}&filter[version]=${build}&filter[preReleaseVersion.version]=${version}&limit=5`)).data;
  b = list[0];
  if (b && b.attributes.processingState === "VALID") break;
  console.log(`  ビルド ${build} 待ち(${b ? b.attributes.processingState : "まだ届いていない"})`);
  await sleep(30_000);
}
if (!b || b.attributes.processingState !== "VALID") throw new Error(`ビルド ${build} が使える状態にならなかった`);
if (b.attributes.usesNonExemptEncryption == null) {
  await api("PATCH", `/builds/${b.id}`, { type: "builds", id: b.id, attributes: { usesNonExemptEncryption: false } });
}
await api("PATCH", `/appStoreVersions/${ver.id}/relationships/build`, { type: "builds", id: b.id });
console.log(`ビルド ${build} を選んだ`);

if (!submit) { console.log("SUBMIT=0 なので、提出はしない"); process.exit(0); }

// 4) 審査へ提出(下書きがあれば使う)
// 取り下げ直後は、前の提出が「取り下げ中」のことがある。終わるまで待つ
for (let i = 0; i < 40; i++) {
  const busy = (await api("GET", `/reviewSubmissions?filter[app]=${APP_ID}&filter[platform]=IOS&filter[state]=CANCELING&limit=5`)).data;
  if (busy.length === 0) break;
  console.log("  前の提出の取り下げ中");
  await sleep(15_000);
}
const open = (await api("GET", `/reviewSubmissions?filter[app]=${APP_ID}&filter[platform]=IOS&filter[state]=READY_FOR_REVIEW&limit=5`)).data;
let sub = open[0];
if (!sub) {
  sub = (await api("POST", "/reviewSubmissions", { type: "reviewSubmissions", attributes: { platform: "IOS" }, relationships: { app: { data: { type: "apps", id: APP_ID } } } })).data;
}
const items = (await api("GET", `/reviewSubmissions/${sub.id}/items?limit=50&include=appStoreVersion`)).data;
const has = items.some((it) => it.relationships?.appStoreVersion?.data?.id === ver.id);
if (!has) {
  await api("POST", "/reviewSubmissionItems", { type: "reviewSubmissionItems", relationships: {
    reviewSubmission: { data: { type: "reviewSubmissions", id: sub.id } },
    appStoreVersion: { data: { type: "appStoreVersions", id: ver.id } },
  } });
}
await api("PATCH", `/reviewSubmissions/${sub.id}`, { type: "reviewSubmissions", id: sub.id, attributes: { submitted: true } });
console.log(`審査へ提出した(${version} / ビルド ${build})`);
