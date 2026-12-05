// App Store Connect API で、新しいバージョンを作って(なければ)、新機能の文を入れ、ビルドを選んで、審査へ提出する。
// 使い方: ASC_KEY_ID / ASC_ISSUER_ID / ASC_KEY_PATH と、VERSION(例 1.5.6)・BUILD(ビルド番号)を環境変数で渡して
//   node tools/asc_submit.mjs
// 新機能の文は docs/whats_new/<VERSION>.json(言語ごと)。リリースの仕方(承認後すぐ等)は、いま配信中のバージョンに合わせる。
// SUBMIT=0 にすると、提出の手前(ビルドを選ぶところ)で止まる。
import { createSign } from "node:crypto";
import { readFileSync } from "node:fs";

const { ASC_KEY_ID: kid, ASC_ISSUER_ID: iss, ASC_KEY_PATH: keyPath, VERSION: version, BUILD: build } = process.env;
const submit = process.env.SUBMIT !== "0";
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
  if (live?.attributes.releaseType) attrs.releaseType = live.attributes.releaseType;
  ver = (await api("POST", "/appStoreVersions", { type: "appStoreVersions", attributes: attrs, relationships: { app: { data: { type: "apps", id: APP_ID } } } })).data;
  console.log(`バージョン ${version} を作った(リリースの仕方: ${attrs.releaseType ?? "既定"})`);
} else {
  console.log(`バージョン ${version} はある(状態: ${ver.attributes.appStoreState})`);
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
