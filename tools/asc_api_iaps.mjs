// App Store Connect API で、買い切り商品を登録する(ブラウザも手元の Mac も要らない。.github/workflows/asc-iaps.yml から動く)。
// 使い方: ASC_KEY_ID / ASC_ISSUER_ID / ASC_KEY_PATH を環境変数で渡して
//   node tools/asc_api_iaps.mjs <ci/asc_iaps_request.json>
// 中身: {"submit": false, "products": [{ "id", "yen", "ref", "ja": [名前, 説明], "en": [名前, 説明], "notes", "shot": "ci/iap_shots/x.png" }]}
// {"list": true} だけなら、何も変えずに全商品の状態を書き出す。
// 何度流しても、できている部分は飛ばす。submit を true にすると、審査に出せる状態の商品を審査へ出す。
import { createHash, createSign } from "node:crypto";
import { existsSync, readFileSync } from "node:fs";

const { ASC_KEY_ID: kid, ASC_ISSUER_ID: iss, ASC_KEY_PATH: keyPath } = process.env;
const APP_ID = process.env.ASC_APP_ID ?? "6824245206";
const PREFIX = "com.koshin.danmakumaker.";
const req = JSON.parse(readFileSync(process.argv[2], "utf8"));

const b64 = (o) => Buffer.from(JSON.stringify(o)).toString("base64url");
function token() {
  const now = Math.floor(Date.now() / 1000);
  const head = b64({ alg: "ES256", kid, typ: "JWT" }), body = b64({ iss, iat: now, exp: now + 900, aud: "appstoreconnect-v1" });
  return `${head}.${body}.${createSign("SHA256").update(`${head}.${body}`).sign({ key: readFileSync(keyPath, "utf8"), dsaEncoding: "ieee-p1363" }).toString("base64url")}`;
}
const HOST = "https://api.appstoreconnect.apple.com";
async function api(method, path, body) {
  const res = await fetch(path.startsWith("http") ? path : HOST + path, {
    method, headers: { Authorization: `Bearer ${token()}`, "Content-Type": "application/json" }, body: body ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  if (!res.ok) { const e = new Error(`${method} ${path}: ${res.status} ${text}`); e.status = res.status; throw e; }
  return text ? JSON.parse(text) : {};
}
async function all(path) {
  const out = [];
  for (let next = path; next; ) { const r = await api("GET", next); out.push(...r.data); next = r.links?.next; }
  return out;
}
const rel = (type, id) => ({ data: { type, id } });

const have = await all(`/v1/apps/${APP_ID}/inAppPurchasesV2?limit=200`);
// "list": true なら、何も変えずに、全商品の状態と、出ている版だけを書き出す
if (req.list) {
  for (const v of (await all(`/v1/apps/${APP_ID}/appStoreVersions?limit=10`)).slice(0, 4)) console.log(`VER ${v.attributes.versionString} ${v.attributes.appStoreState}`);
  for (const x of have) {
    let avail = "?", price = "?";
    try { const a = await api("GET", `/v2/inAppPurchases/${x.id}/inAppPurchaseAvailability`); const t = await api("GET", `/v1/inAppPurchaseAvailabilities/${a.data.id}/availableTerritories?limit=200`); avail = `${t.data.length}${t.data.some((c) => c.id === "JPN") ? "+JPN" : "-JPNなし"}`; } catch (e) { avail = `なし(${e.status})`; }
    try { const q = await api("GET", `/v1/inAppPurchasePriceSchedules/${x.id}/manualPrices?limit=5&filter[territory]=JPN&include=inAppPurchasePricePoint`); price = (q.included ?? []).map((i) => i.attributes.customerPrice).join("/") || "なし"; } catch (e) { price = `?(${e.status})`; }
    console.log(`IAP ${x.attributes.productId} ${x.attributes.state} ${avail} ¥${price}`);
  }
  for (const g of await all(`/v1/apps/${APP_ID}/subscriptionGroups?limit=20`))
    for (const x of await all(`/v1/subscriptionGroups/${g.id}/subscriptions?limit=50`)) console.log(`SUB ${x.attributes.productId} ${x.attributes.state}`);
  process.exit(0);
}
const territories = (await all("/v1/territories?limit=200")).map((t) => ({ type: "territories", id: t.id }));
let failed = 0;
for (const p of req.products) {
  const productId = PREFIX + p.id;
  try {
    let iap = have.find((x) => x.attributes.productId === productId);
    if (!iap) {
      iap = (await api("POST", "/v2/inAppPurchases", { data: { type: "inAppPurchases",
        attributes: { name: p.ref, productId, inAppPurchaseType: "NON_CONSUMABLE", reviewNote: p.notes }, relationships: { app: rel("apps", APP_ID) } } })).data;
      console.log(`${p.id}: 作った`);
    }
    // 名前と説明(日本語・英語)
    const locs = (await api("GET", `/v2/inAppPurchases/${iap.id}/inAppPurchaseLocalizations?limit=50`)).data;
    for (const [locale, [name, description]] of [["ja", p.ja], ["en-US", p.en]]) {
      if (locs.some((l) => l.attributes.locale === locale)) continue;
      await api("POST", "/v1/inAppPurchaseLocalizations", { data: { type: "inAppPurchaseLocalizations", attributes: { locale, name, description }, relationships: { inAppPurchaseV2: rel("inAppPurchases", iap.id) } } });
      console.log(`  名前と説明: ${locale}`);
    }
    // 配信する国(全部。これから増える国も)
    let avail = null;
    try { avail = (await api("GET", `/v2/inAppPurchases/${iap.id}/inAppPurchaseAvailability`)).data; } catch (e) { if (e.status !== 404) throw e; }
    if (!avail) {
      await api("POST", "/v1/inAppPurchaseAvailabilities", { data: { type: "inAppPurchaseAvailabilities", attributes: { availableInNewTerritories: true },
        relationships: { inAppPurchase: rel("inAppPurchases", iap.id), availableTerritories: { data: territories } } } });
      console.log("  配信する国: 全部");
    }
    // 値段(日本円を基準に、ほかの国は自動)
    let prices = [];
    try { prices = (await api("GET", `/v1/inAppPurchasePriceSchedules/${iap.id}/manualPrices?limit=5`)).data; } catch (e) { if (e.status !== 404) throw e; }
    if (!prices.length) {
      const point = (await all(`/v2/inAppPurchases/${iap.id}/pricePoints?filter[territory]=JPN&limit=200`)).find((x) => Number(x.attributes.customerPrice) === p.yen);
      if (!point) throw new Error(`¥${p.yen} の値段が見つからない`);
      await api("POST", "/v1/inAppPurchasePriceSchedules", { data: { type: "inAppPurchasePriceSchedules", relationships: {
        inAppPurchase: rel("inAppPurchases", iap.id), baseTerritory: rel("territories", "JPN"), manualPrices: { data: [{ type: "inAppPurchasePrices", id: "${p1}" }] } } },
        included: [{ type: "inAppPurchasePrices", id: "${p1}", attributes: { startDate: null }, relationships: { inAppPurchaseV2: rel("inAppPurchases", iap.id), inAppPurchasePricePoint: rel("inAppPurchasePricePoints", point.id) } }] });
      console.log(`  値段: ¥${p.yen}`);
    }
    // 審査用のスクリーンショット
    let shot = null;
    try { shot = (await api("GET", `/v2/inAppPurchases/${iap.id}/appStoreReviewScreenshot`)).data; } catch (e) { if (e.status !== 404) throw e; }
    if (!shot && p.shot && existsSync(p.shot)) {
      const file = readFileSync(p.shot);
      const r = (await api("POST", "/v1/inAppPurchaseAppStoreReviewScreenshots", { data: { type: "inAppPurchaseAppStoreReviewScreenshots",
        attributes: { fileName: p.shot.split("/").pop(), fileSize: file.length }, relationships: { inAppPurchaseV2: rel("inAppPurchases", iap.id) } } })).data;
      for (const op of r.attributes.uploadOperations) {
        const up = await fetch(op.url, { method: op.method, headers: Object.fromEntries(op.requestHeaders.map((h) => [h.name, h.value])), body: file.subarray(op.offset, op.offset + op.length) });
        if (!up.ok) throw new Error(`画像の送信: ${up.status}`);
      }
      await api("PATCH", `/v1/inAppPurchaseAppStoreReviewScreenshots/${r.id}`, { data: { type: "inAppPurchaseAppStoreReviewScreenshots", id: r.id, attributes: { uploaded: true, sourceFileChecksum: createHash("md5").update(file).digest("hex") } } });
      console.log("  審査用の画像");
    }
    // 状態がまとまるまで少し待つ
    let state = "";
    for (let i = 0; i < 12; i++) {
      state = (await api("GET", `/v2/inAppPurchases/${iap.id}`)).data.attributes.state;
      if (state !== "MISSING_METADATA" || !p.shot) break;
      await new Promise((r) => setTimeout(r, 10_000));
    }
    if (req.submit && state === "READY_TO_SUBMIT") {
      await api("POST", "/v1/inAppPurchaseSubmissions", { data: { type: "inAppPurchaseSubmissions", relationships: { inAppPurchaseV2: rel("inAppPurchases", iap.id) } } });
      state = (await api("GET", `/v2/inAppPurchases/${iap.id}`)).data.attributes.state;
      console.log("  審査へ出した");
    }
    console.log(`${p.id}: ${state}`);
  } catch (e) { failed++; console.log(`${p.id}: 失敗 ${e.message.slice(0, 1500)}`); }
}
process.exit(failed ? 1 : 0);
