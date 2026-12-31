// RevenueCat の商品カタログに、買い切り商品(広告削除 + 14商品)を登録する(識別子と名前だけで、秘密情報は使わない)。
// 使い方: Chrome をデバッグ接続(localhost:9222)で起動し、RevenueCat にログインしておく。 node tools/rc_create_products.mjs
import { chromium } from '/Users/murakami/.local/playwright/node_modules/playwright/index.mjs';

const PREFIX = 'com.koshin.danmakumaker.';
const APP = 'https://app.revenuecat.com/projects/c60cfbbd/apps/app568ad57b69/products/new';
const themes = [['sakura', 'Sakura'], ['ocean', 'Deep Sea'], ['aurora', 'Aurora']];
const items = [['removeads', 'Remove Ads']];
for (const [id, en] of themes) {
  items.push([`${id}.bullets`, `${en} Bullets`], [`${id}.background`, `${en} Background`], [`${id}.ship`, `${en} Ship`], [`${id}.set`, `${en} Set`]);
}
items.push(['shot.spread', 'Wide Shot'], ['shot.heavy', 'Heavy Shot'], ['customimages', 'Custom Images']);
for (const [id, name] of [['homing', 'Homing Pattern'], ['pattern.flower', 'Flower Pattern'], ['pattern.star', 'Star Pattern'], ['pattern.heart', 'Heart Pattern'], ['pattern.beam', 'Beam Pattern'], ['pattern.cross', 'Cross Pattern'], ['pattern.accel', 'Accelerate Pattern'], ['pattern.bounce', 'Bounce Pattern'], ['pattern.stopgo', 'Stop and Go Pattern'], ['pattern.split', 'Split Pattern'], ['pattern.timed', 'Delayed Pattern'], ['patternpack', 'Pattern Pack'], ['patternmaker', 'Pattern Maker'], ['boss.fallen_angel', 'Fallen Angel Boss'], ['boss.kitsune', 'Nine-Tailed Shrine Maiden Boss'], ['boss.ice_queen', 'Snow Queen Boss'], ['boss.reaper', 'Reaper Boss'], ['boss.witch', 'Deep-Sea Witch Boss'], ['boss.mech', 'Mech Deity Boss'], ['boss.hire', 'Goldfish Princess Boss'], ['boss.dragon', 'Dragon King Boss'], ['lifetime', 'Lifetime Pack']]) items.push([id, name]);
// 弾幕パック2(2026-10-31 追加)
for (const [id, name] of [['pattern.mine', 'Mine Pattern'], ['pattern.meteor', 'Meteor Pattern'], ['pattern.gridLaser', 'Grid Laser Pattern'], ['pattern.sweepLaser', 'Sweeping Laser Pattern'], ['pattern.giantOrb', 'Giant Orb Pattern'], ['pattern.bubble', 'Swelling Bubble Pattern'], ['pattern.gravity', 'Gravity Shot Pattern'], ['pattern.orbit', 'Satellites Pattern'], ['pattern.snake', 'Snake Pattern'], ['pattern.shatterRing', 'Shatter Ring Pattern'], ['pattern.homingRing', 'Homing Ring Pattern'], ['patternpack2', 'Pattern Pack 2']]) items.push([id, name]);
// 弾幕パック3(2026-11-23 追加。1.4.2)
for (const [id, name] of [['pattern.radialLaser', 'Omni Laser Pattern'], ['pattern.lightning', 'Lightning Strike Pattern'], ['pattern.carpetBomb', 'Carpet Bomb Pattern'], ['pattern.dashShot', 'Dash Shot Pattern'], ['pattern.implode', 'Implosion Pattern'], ['pattern.pincer', 'Pincer Attack Pattern'], ['pattern.whirlwind', 'Whirlwind Pattern'], ['pattern.bounceBall', 'Bouncing Ball Pattern'], ['pattern.needle', 'Needles Pattern'], ['pattern.trackLaser', 'Tracking Laser Pattern'], ['pattern.blinkShot', 'Blink Shot Pattern'], ['patternpack3', 'Pattern Pack 3']]) items.push([id, name]);
// クリスマス(2026-11-27 追加。1.5.0)
for (const [id, name] of [['boss.santa', 'Santa Girl Noel Boss'], ['mooks.xmas', 'Christmas Minions'], ['ship.sleigh_xmas', 'Sleigh Ship'], ['ship.reindeer_xmas', 'Reindeer Ship'], ['ship.snowflake_xmas', 'Snowflake Ship'], ['xmas.bullets', 'Christmas Bullets'], ['xmas.background', 'Christmas Background'], ['xmas.ship', 'Christmas Ship'], ['xmas.set', 'Christmas Set'], ['pack.xmas', 'Christmas Pack']]) items.push([id, name]);
// 発射台の動き(2026-12-03 追加。1.5.4)
for (const [id, name] of [['move.circle', 'Emitter Move Circle'], ['move.eight', 'Emitter Move Figure 8'], ['move.zigzag', 'Emitter Move Zigzag'], ['move.chase', 'Emitter Move Chase'], ['movepack', 'Emitter Moves Pack']]) items.push([id, name]);
// 弾幕パック4・ステージ作りの追加機能(2026-12-09 追加。1.6.0)
for (const [id, name] of [['pattern.zoneRain', 'Alert Downpour Pattern'], ['pattern.encircle', 'Encirclement Pattern'], ['pattern.slideLaser', 'Sliding Laser Pattern'], ['pattern.uprising', 'Uprising Pattern'], ['pattern.pinball', 'Pinball Pattern'], ['pattern.wrapShot', 'Loop Shot Pattern'], ['pattern.trailDrop', 'Parting Gift Pattern'], ['pattern.stepShot', 'Step Shot Pattern'], ['pattern.pendulum', 'Pendulum Pattern'], ['pattern.constellation', 'Constellation Pattern'], ['pattern.proximity', 'Proximity Fuse Pattern'], ['patternpack4', 'Pattern Pack 4'], ['bossmove.chase', 'Boss Move Chase'], ['healshot', 'Healing Bullets'], ['bosstalk', 'Boss Talk'], ['bosslastwords', 'Boss Last Words']]) items.push([id, name]);
// 発射台を増やす(2026-12-18 追加。1.6.3)
for (const [id, name] of [['emitters.1', 'More Emitters 1'], ['emitters.2', 'More Emitters 2'], ['emitters.3', 'More Emitters 3'], ['emitterpack', 'Emitters Up To 40']]) items.push([id, name]);
// 弾幕パック5・弾の演出・発射台から発射台・動く自作画像(2026-12-23 追加。1.7.0)
for (const [id, name] of [['patternpack5', 'Pattern Pack 5'], ['bulletfx', 'Bullet Effects Set'], ['carrier', 'Emitter From Emitter'], ['imagemotion', 'Animated Custom Images']]) items.push([id, name]);
// お正月の限定ボス・羊王(2026-12-31 追加。1.8.0。この1個は管理画面から手で登録済み)
items.push(['boss.sheep', 'Sheep King Boss']);
const only = process.argv[2];

const b = await chromium.connectOverCDP('http://127.0.0.1:9222');
const p = await b.contexts()[0].newPage();
const results = [];
for (const [id, name] of items) {
  if (only && !id.includes(only)) continue;
  try {
    await p.goto(APP, { waitUntil: 'domcontentloaded' });
    const ident = p.locator('#app_store-product-identifier');
    await ident.waitFor({ timeout: 60000 });
    await ident.click();
    await p.keyboard.type(PREFIX + id, { delay: 5 });
    await p.locator('#display_name').click();
    await p.keyboard.type(name, { delay: 5 });
    await p.getByText('Non-consumable', { exact: true }).click();
    await p.getByRole('button', { name: 'Create Product' }).click();
    await p.waitForTimeout(5000);
    const url = p.url();
    results.push(`${url.includes('/products/new') ? 'NG ' : 'OK '} ${id}  ${url.split('/').slice(-2).join('/')}`);
  } catch (e) {
    results.push(`ERR ${id}: ${String(e).split('\n')[0]}`);
  }
  console.log(results[results.length - 1]);
}
console.log('DONE');
process.exit(0);
