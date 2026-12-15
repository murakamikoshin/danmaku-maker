// 審査メモ(App Review Information の Notes)の先頭に文を足す。ビルドや提出には触らない(審査中でも取り下げない)。
// ci/asc_review_note.json: {"version": "1.6.1", "note": "..."}。前からあるメモは残す(公開ログに出さない)。
import { createSign } from "node:crypto";
import { readFileSync } from "node:fs";
const { ASC_KEY_ID: kid, ASC_ISSUER_ID: iss, ASC_KEY_PATH: keyPath } = process.env;
const APP_ID = "6824245206";
const { version, note } = JSON.parse(readFileSync(new URL("../ci/asc_review_note.json", import.meta.url), "utf8"));
const b64 = (o) => Buffer.from(JSON.stringify(o)).toString("base64url");
function token() {
  const now = Math.floor(Date.now() / 1000);
  const t = `${b64({ alg: "ES256", kid, typ: "JWT" })}.${b64({ iss, iat: now, exp: now + 900, aud: "appstoreconnect-v1" })}`;
  return `${t}.${createSign("SHA256").update(t).sign({ key: readFileSync(keyPath, "utf8"), dsaEncoding: "ieee-p1363" }).toString("base64url")}`;
}
async function api(method, path, data) {
  const res = await fetch(`https://api.appstoreconnect.apple.com/v1${path}`, {
    method, headers: { Authorization: `Bearer ${token()}`, "Content-Type": "application/json" }, body: data ? JSON.stringify({ data }) : undefined });
  const text = await res.text();
  if (!res.ok) {
    let why = ""; try { why = JSON.parse(text).errors.map((e) => `${e.code}: ${e.title}`).join(" / "); } catch { /* 中身は出さない */ }
    throw new Error(`${method} ${path}: ${res.status} ${why}`);
  }
  return text ? JSON.parse(text) : {};
}
const ver = (await api("GET", `/apps/${APP_ID}/appStoreVersions?filter[platform]=IOS&filter[versionString]=${version}&limit=1`)).data[0];
if (!ver) throw new Error(`バージョン ${version} がない`);
console.log(`状態: ${ver.attributes.appStoreState}`);
const cur = (await api("GET", `/appStoreVersions/${ver.id}/appStoreReviewDetail`)).data;
const old = cur?.attributes.notes ?? "";
if (old.includes(note)) { console.log("メモはもう入っている"); process.exit(0); }
const notes = old ? `${note}\n\n${old}` : note;
if (notes.length > 4000) throw new Error(`メモが長すぎる(${notes.length}文字)`);
if (cur) await api("PATCH", `/appStoreReviewDetails/${cur.id}`, { type: "appStoreReviewDetails", id: cur.id, attributes: { notes } });
else await api("POST", "/appStoreReviewDetails", { type: "appStoreReviewDetails", attributes: { notes }, relationships: { appStoreVersion: { data: { type: "appStoreVersions", id: ver.id } } } });
const after = (await api("GET", `/appStoreVersions/${ver.id}/appStoreReviewDetail`)).data;
if (!after.attributes.notes.includes(note)) throw new Error("メモが入っていない");
const v2 = (await api("GET", `/appStoreVersions/${ver.id}`)).data;
console.log(`審査メモを入れた(前からのメモ ${old.length} 文字は残した)。状態: ${v2.attributes.appStoreState}`);
