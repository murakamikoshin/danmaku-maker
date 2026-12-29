// 羊王の動き。pose(名前, コマ) → 姿勢(sheep3d.js の apply が読む値。角度はラジアン、長さはモデルの単位で 体の幅 1.6 くらい)。
// 1コマ 0.04 秒。待機 48 コマ + 技ごとの動き10種類 ×(構え 12・技中 16〜24・硬直 6)。
// ここに無い値(blink・eyeWide・glare・sx・sy・fx…)は make_sheep.py がドットの描きこみに使う
const sin = Math.sin, cos = Math.cos, PI = Math.PI, TAU = PI * 2;
export const N_IDLE = 48, N_W = 12, N_R = 6;
const ss = t => { t = cl(t); return t * t * (3 - 2 * t); }, cl = (v, a = 0, b = 1) => Math.max(a, Math.min(b, v));
const out = t => 1 - (1 - cl(t)) ** 3, back = t => { t = cl(t); const c = 1.70158; return 1 + (c + 1) * (t - 1) ** 3 + c * (t - 1) ** 2; };
const REST = { headPitch: 0.10, neckPitch: 0.02 };
// 2つの姿勢を混ぜる(片方に無い値は 0。cloud と halo だけは 1)
function mix(a, b, t) { const o = {}; for (const k of new Set([...Object.keys(a), ...Object.keys(b)])) { const d = k === 'cloud' || k === 'halo' ? 1 : 0, x = a[k] ?? d, y = b[k] ?? d; o[k] = x + (y - x) * t; } return o; }
// いつもの小さな動き(息・しっぽ・日輪・雲)。u は 0〜1 の時間
function live(u, k = 1) { const a = u * TAU; return { ...REST, t: u, breath: sin(a * 2) * k, tailWag: sin(a * 3) * 0.3 * k, haloRot: u * TAU / 16, lagY: -cos(a * 2) * 0.015 * k, fruitSwing: sin(a * 2 - 1.4) * 0.08 * k }; }

function idle(i, n) {
  const u = i / n, a = u * TAU;
  return { ...live(u), yaw: sin(a) * 0.11, headYaw: sin(a - 0.6) * 0.12, headRoll: sin(a * 2 + 0.6) * 0.035, headPitch: 0.10 + sin(a * 2 + 1.2) * 0.035, neckYaw: sin(a - 0.3) * 0.04,
    lagX: -cos(a) * 0.014, ear: sin(a * 2 + 2) * 0.05, earL: u > 0.60 && u < 0.72 ? sin((u - 0.60) / 0.12 * TAU) * 0.4 : 0, ropeSwing: sin(a - 0.9) * 0.06,
    hipFR: sin(a) * 0.04, hipFL: -sin(a) * 0.04, blink: (i === 21 || i === 22) ? 1 : 0, sy: Math.round(sin(a) * 1.4) };
}

// 技ごとの動き。W = 構え(0→1 で1回)、A = 技中(くり返す)。硬直は「技中の最後 → 待機の最初」を自動でつなぐ
const MOVES = {
  // 1. 数える: 首をかしげて数え、前足で拍子をとる
  count: { name: '数える', nA: 16,
    W: t => ({ ...live(t * 0.25), headPitch: 0.10 - 0.25 * ss(t), headYaw: sin(t * PI * 2) * 0.35 * (1 - t * 0.3), ear: 0.35 * ss(t), yaw: -0.12 * ss(t), eyeWide: t > 0.5 ? 1 : 0 }),
    A: u => { const b = (u * 2) % 1, nod = sin(Math.min(1, b * 2.2) * PI); return { ...live(u), yaw: -0.12 + sin(u * TAU) * 0.06, headPitch: -0.12 + nod * 0.30, headRoll: (u < 0.5 ? 1 : -1) * 0.16 * (1 - nod * 0.5), ear: 0.3 - nod * 0.35, jaw: nod * 0.7,
      hipFR: u < 0.5 ? -0.75 * sin(Math.min(1, b * 1.6) * PI) : 0, kneeFR: u < 0.5 ? 1.1 * sin(Math.min(1, b * 1.6) * PI) : 0, hipFL: u >= 0.5 ? -0.75 * sin(Math.min(1, b * 1.6) * PI) : 0, kneeFL: u >= 0.5 ? 1.1 * sin(Math.min(1, b * 1.6) * PI) : 0,
      lagY: -nod * 0.03, tailWag: sin(u * TAU * 2) * 0.6, ropeSwing: sin(u * TAU * 2 - 1) * 0.12, fx: 'count', beat: nod }; } },
  // 2. まどろむ: 大あくびをして、こっくり眠る。鼻ちょうちん
  doze: { name: 'まどろむ', nA: 24,
    W: t => { const y = sin(cl(t / 0.7) * PI); return { ...live(t * 0.25), headPitch: 0.10 - 0.55 * y + 0.45 * ss((t - 0.7) / 0.3), neckPitch: -0.15 * y, jaw: y * 1.25, ear: -0.3 * y, earBack: 0.3 * y, bristle: y * 0.4, blink: t > 0.25 ? 1 : 0, breath: y * 2, fx: 'yawn', k: y }; },
    A: u => { const a = u * TAU, br = sin(a); return { ...live(u, 0.3), headPitch: 0.55 + br * 0.07, neckPitch: 0.12 + br * 0.03, headRoll: 0.20 + sin(a) * 0.03, headYaw: -0.15, yaw: 0.10, breath: br * 2.4, squash: br * 0.018, lagY: -br * 0.03, ear: -0.45, earR: u > 0.7 && u < 0.8 ? sin((u - 0.7) * 10 * TAU) * 0.3 : 0,
      tailWag: 0, hipBR: 0.1, hipBL: 0.1, blink: 1, fx: 'doze', k: u, lean: 0.035 + br * 0.01, ropeSwing: 0.12 }; } },
  // 3. 夢うつつ: 体を浮かせ、日輪がひっくり返る
  flip: { name: '夢うつつ', nA: 16,
    W: t => ({ ...live(t * 0.25), lift: 0.30 * ss(t), headPitch: 0.10 - 0.42 * ss(t), halo: 1 + 0.2 * ss(t), haloRot: ss(t) * 1.6, bristle: 0.5 * ss(t), hipFR: -0.35 * ss(t), hipFL: -0.35 * ss(t), kneeFR: 0.7 * ss(t), kneeFL: 0.7 * ss(t), hipBR: 0.25 * ss(t), hipBL: 0.25 * ss(t), cloud: 1 - 0.25 * ss(t), eyeWide: t > 0.6 ? 1 : 0, fx: 'gather', k: t, at: 'halo' }),
    A: u => { const a = u * TAU; return { ...live(u), lift: 0.30 + sin(a) * 0.05, headPitch: -0.32 + sin(a * 2) * 0.05, headYaw: sin(a) * 0.30, headRoll: sin(a) * 0.10, yaw: sin(a) * 0.14, halo: 1.2 + sin(a * 2) * 0.06, haloRot: 1.6 + u * TAU / 2, haloFlip: u, bristle: 0.5 + sin(a * 2) * 0.2,
      hipFR: -0.35 + sin(a) * 0.12, hipFL: -0.35 - sin(a) * 0.12, kneeFR: 0.7, kneeFL: 0.7, hipBR: 0.25, hipBL: 0.25, kneeBR: 0.2, kneeBL: 0.2, cloud: 0.75, ear: 0.2, lagX: -cos(a) * 0.03, ropeSwing: sin(a - 0.8) * 0.15, eyeWide: 1, fx: 'flip', k: u }; } },
  // 4. 身ぶるい: ぬれた犬のように体をふるわせて、毛玉を飛ばす
  shake: { name: '身ぶるい', nA: 16,
    W: t => ({ ...live(t * 0.25), squash: -0.10 * ss(t), lift: -0.08 * ss(t), bristle: 0.9 * ss(t), headPitch: 0.10 + 0.25 * ss(t), ear: -0.3 * ss(t), hipFR: 0, splayFR: -0.12 * ss(t), splayFL: 0.12 * ss(t), blink: t > 0.5 ? 1 : 0, lagY: -0.03 * ss(t) }),
    A: u => { const a = u * TAU * 3, s = sin(a), c = cos(a); return { ...live(u), twist: s * 0.34, roll: s * 0.07, headRoll: -sin(a - 0.9) * 0.50, headYaw: -sin(a - 0.5) * 0.25, headPitch: 0.22, lagX: -sin(a - 1.1) * 0.13, bristle: 0.7 + 0.3 * c, squash: -0.05,
      ear: -0.1, earR: -sin(a - 1.4) * 0.7, earL: sin(a - 1.4) * 0.7, tailWag: sin(a - 1.6) * 1.0, ropeSwing: -sin(a - 1.2) * 0.4, fruitSwing: -sin(a - 2.0) * 0.5, splayFR: -0.12, splayFL: 0.12, blink: 1, fx: 'shake', k: u, sx: Math.round(s * 1.2) }; } },
  // 5. いななき: 空へ向かって鳴く(縁起物を呼ぶ)
  omen: { name: 'いななき', nA: 16,
    W: t => { const d = sin(cl(t / 0.75) * PI) * 0.35; return { ...live(t * 0.25), headPitch: 0.10 + d - 0.40 * ss((t - 0.6) / 0.4), neckPitch: 0.02 + d * 0.5 - 0.24 * ss((t - 0.6) / 0.4), breath: 3 * ss(t), bristle: 0.3 * ss(t), ear: -0.2 * ss(t), jaw: 0.9 * ss((t - 0.75) / 0.25), fx: 'gather', k: t, at: 'mouth' }; },
    A: u => { const a = u * TAU, v = 0.75 + 0.25 * sin(a * 4); return { ...live(u), headPitch: -0.30 + sin(a * 2) * 0.04, neckPitch: -0.22, reach: 0.06, jaw: 0.75 + 0.3 * sin(a * 4), pitch: -0.10, lift: 0.04, hipBR: 0.10, hipBL: 0.10, hipFR: -0.06, hipFL: -0.06, bristle: 0.3 + 0.12 * v, ear: -0.25, earBack: 0.3,
      headYaw: sin(a) * 0.22, yaw: sin(a) * 0.08, lagZ: -0.02 * v, breath: 2, ropeSwing: sin(a * 2) * 0.08, eyeWide: 1, fx: 'bleat', k: u }; } },
  // 6. おみくじ: 首のしめ縄と橙を、ぴょんぴょん跳ねて振る
  kuji: { name: 'おみくじ', nA: 16,
    W: t => ({ ...live(t * 0.25), headRoll: 0.42 * ss(t), headYaw: 0.18 * ss(t), earR: 0.5 * ss(t), earL: -0.2 * ss(t), squash: -0.07 * ss((t - 0.5) / 0.5), lift: -0.06 * ss((t - 0.5) / 0.5), yaw: 0.12 * ss(t) }),
    A: u => { const b = (u * 2) % 1, hop = sin(b * PI), dir = u < 0.5 ? 1 : -1; return { ...live(u), sy: -Math.round(hop * 7), squash: b < 0.12 ? -0.10 * (1 - b / 0.12) : hop * 0.05, headRoll: dir * 0.30 * (0.4 + hop * 0.6), headYaw: dir * 0.12, yaw: dir * 0.10,
      ropeSwing: dir * 0.20 - (b - 0.5) * 0.5 * dir, ropeSwingX: -hop * 0.35, fruitSwing: sin(b * TAU) * 0.7, lagY: -cos(b * PI) * 0.055, ear: hop * 0.5, tailUp: -hop * 0.5,
      hipFR: -hop * 0.45, hipFL: -hop * 0.45, kneeFR: hop * 0.9, kneeFL: hop * 0.9, hipBR: hop * 0.3, hipBL: hop * 0.3, kneeBR: hop * 0.5, kneeBL: hop * 0.5, cloudY: 0, cloudKeep: 1, eyeWide: hop > 0.6 ? 1 : 0, fx: 'kuji', k: b, hop }; } },
  // 7. 餅つき: 立ち上がって、前足を叩きつける(技中の5コマ目が着地)
  stomp: { name: '餅つき', nA: 24,
    W: t => rear(back(t)),
    A: u => { const f = u * 24; let r;      // r: 1 = 立ち上がりきった / 0 = 叩きつけた
      if (f < 5) r = 1 - (f / 5) ** 2.2; else if (f < 10) r = 0; else r = ss((f - 10) / 13);
      const hit = f >= 5 && f < 10 ? 1 - (f - 5) / 5 : 0, p = rear(r);
      return { ...p, t: u, squash: -hit * 0.16, lift: p.lift - hit * 0.10, lagY: -hit * 0.07 + (f < 5 ? 0.05 * (f / 5) : 0), headPitch: p.headPitch + hit * 0.35, bristle: hit * 0.5, ear: -hit * 0.4 + r * 0.2, cloud: 1 + hit * 0.12, ropeSwingX: -hit * 0.3 + r * 0.25, glare: 1, fx: 'stomp', k: f, hit }; } },
  // 8. 独楽: 体ごとぐるぐる回る(1周 = 技中の16コマ)
  spin: { name: '独楽回し', nA: 16,
    W: t => ({ ...live(t * 0.25), yaw: -1.0 * ss(t), squash: -0.08 * ss(t), lift: -0.06 * ss(t), headYaw: -0.35 * ss(t), lean: -0.06 * ss(t), ear: -0.2, glare: 1, lagX: 0.03 * ss(t) }),
    A: u => { const a = u * TAU; return { ...live(u), yaw: -1.0 + a, lean: 0.07, lift: 0.10 + sin(a * 2) * 0.02, bristle: 0.45, headRoll: 0.16, headPitch: 0.02, ear: 0.55, earBack: -0.3, tailUp: -0.5, ropeSwingX: -0.55, fruitSwing: 0.3,
      splayFR: -0.28, splayFL: 0.28, splayBR: -0.28, splayBL: 0.28, hipFR: -0.15, hipFL: -0.15, hipBR: 0.15, hipBL: 0.15, lagZ: 0.0, cloud: 1.08, glare: 1, fx: 'spin', k: u }; } },
  // 9. 大玉: 丸まって、金色の毛玉になって転がる(技中は回るだけ。画面の中を動くのは試射場・ゲームの側)
  roll: { name: '大玉', nA: 16,
    W: t => ({ ...live(t * 0.25), curl: ss(t / 0.8), squash: -0.10 * sin(cl(t / 0.5) * PI), cloud: 1 - ss(t / 0.7), halo: 1 - ss(t / 0.6), lift: -0.10 * ss(t), bristle: 0.5 * ss(t), spin: 0.9 * ss((t - 0.6) / 0.4) ** 2, blink: t > 0.4 ? 1 : 0, fx: 'gather', k: t, at: 'body' }),
    A: u => ({ t: u, ...REST, curl: 1, spin: 0.9 + u * TAU, cloud: 0, halo: 0, lift: -0.10, bristle: 0.5 + 0.1 * sin(u * TAU * 2), blink: 1, fx: 'roll', k: u }) },
  // 10. 初日の出: いったん頭を垂れ、日輪を背負って空を仰ぐ
  dawn: { name: '初日の出', nA: 16,
    W: t => ({ ...live(t * 0.25), headPitch: 0.10 + 0.5 * sin(cl(t / 0.8) * PI) - 0.5 * ss((t - 0.7) / 0.3), neckPitch: 0.25 * sin(cl(t / 0.8) * PI), halo: 1 - 0.9 * sin(cl(t / 0.75) * PI) + 0.32 * ss((t - 0.7) / 0.3), haloY: -1.0 * sin(cl(t / 0.75) * PI), blink: t > 0.15 && t < 0.7 ? 1 : 0, ear: -0.3 * sin(t * PI), fx: 'gather', k: t, at: 'halo' }),
    A: u => { const a = u * TAU; return { ...live(u), headPitch: -0.28 + sin(a) * 0.03, neckPitch: -0.18, pitch: -0.12, lift: 0.06, hipBR: 0.14, hipBL: 0.14, hipFR: -0.10, hipFL: -0.10, halo: 1.32 + sin(a * 2) * 0.04, haloY: 0.0, haloRot: u * TAU / 8, bristle: 0.25 + 0.08 * sin(a * 2),
      headYaw: sin(a) * 0.08, ear: 0.25, lagZ: -0.015, ropeSwing: sin(a) * 0.05, eyeWide: 1, fx: 'dawn', k: u }; } },
};
// 立ち上がった姿(r = 0 四つ足 … 1 立ち上がりきり)
function rear(r) { return { ...REST, t: 0, pitch: -0.66 * r, lift: 0.16 * r, sy: Math.round(5 * r), headPitch: 0.10 + 0.30 * r, neckPitch: 0.02 + 0.25 * r, hipFR: -1.15 * r, hipFL: -0.85 * r, kneeFR: 1.5 * r * (1 - r * 0.25), kneeFL: 1.2 * r * (1 - r * 0.2), hipBR: 0.66 * r, hipBL: 0.66 * r, kneeBR: 0.25 * r, kneeBL: 0.25 * r,
  tailUp: -0.4 * r, ropeSwingX: 0.25 * r, lagY: 0, ear: 0.2 * r, halo: 1, cloud: 1, glare: 1 }; }

export const MOVE_IDS = Object.keys(MOVES), MOVE_NAMES = Object.fromEntries(MOVE_IDS.map(k => [k, MOVES[k].name]));
export const ANIMS = { idle: { n: N_IDLE, f: idle } };
for (const id of MOVE_IDS) {
  const m = MOVES[id], first = m.W(0), lastA = m.A((m.nA - 1) / m.nA), i0 = idle(0, N_IDLE);
  ANIMS[id + '_windup'] = { n: N_W, f: i => { const t = (i + 1) / N_W; const p = m.W(t), k = ss(Math.min(1, t * 4)); return k < 1 ? { ...p, ...mix(i0, p, k), fx: p.fx, at: p.at, k: p.k } : p; } };
  ANIMS[id + '_attack'] = { n: m.nA, f: i => m.A(i / m.nA) };
  ANIMS[id + '_recover'] = { n: N_R, f: i => { const t = out((i + 1) / (N_R + 1)); const p = mix(lastA, i0, t); p.t = 0; p.blink = t < 0.5 ? (lastA.blink || 0) : 0; p.eyeWide = id === 'doze' && t < 0.7 ? 1 : 0; p.sx = 0; p.sy = Math.round((lastA.sy || 0) * (1 - t)); delete p.fx; p.fx = 'settle'; p.k = t; return p; } };
}
export function pose(name, i) { const A = ANIMS[name]; return A.f(i, A.n); }
