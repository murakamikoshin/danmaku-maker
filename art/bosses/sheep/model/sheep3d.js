// 羊王(初夢の神獣)の3Dモデル。three.js で組んで、1コマずつ「素材の番号・明るさ・奥行き・部位の番号」の絵にして返す。
// 色を塗るのは make_sheep.py(素材ごとに3段の色へ)。ここでは形と動きだけを持つ。
// 座標: y が上、z が手前(カメラ側)。羊は +z を向く。長さの目安は 体の幅 1.6、肩の高さ 1.5。
import * as THREE from 'three';

export const FW = 240, FH = 200, SS = 4;          // 1コマの大きさと、ドット1つあたりの下描きの細かさ(4×4)
// 素材の番号(make_sheep.py の MATS と同じ並び)
export const M = { wool: 1, skin: 2, horn: 3, eye: 4, pupil: 5, ropeR: 6, ropeW: 7, fruit: 8, leaf: 9, cloud: 10, halo: 11, nose: 12, mouth: 13, hoof: 14 };

const V3 = (x, y, z) => new THREE.Vector3(x, y, z);
function rng(seed) { let s = seed >>> 0; return () => (s = (s * 1664525 + 1013904223) >>> 0) / 4294967296; }

// ---------- 素材: 色ではなく (素材の番号, 明るさ, 奥行き, 部位の番号) を出す ----------
const VS = `
varying vec3 vN; varying float vD; varying vec2 vUv; varying vec3 vL;
void main() {
  vUv = uv; vL = position;
  vN = normalize(transpose(inverse(mat3(modelMatrix))) * normal);
  vec4 mv = viewMatrix * modelMatrix * vec4(position, 1.0);
  vD = -mv.z; gl_Position = projectionMatrix * mv;
}`;
const FS = `
uniform float uMat, uMat2, uPart, uFlat, uBias, uStripe, uTwist, uRidge, uLit;
varying vec3 vN; varying float vD; varying vec2 vUv; varying vec3 vL;
void main() {
  vec3 n = normalize(vN); if (!gl_FrontFacing) n = -n;
  float d = dot(n, normalize(vec3(-0.5, 0.72, 0.48)));
  float sh = d * 0.5 + 0.5;
  sh *= mix(0.74, 1.0, smoothstep(-0.7, 0.45, n.y));          // 下を向いた面は暗く(雲の底の影)
  if (uRidge > 0.0) sh -= 0.30 * smoothstep(0.45, 0.95, sin(vUv.x * uRidge - vUv.y * 1.5));   // 角の節(細い溝)
  sh = clamp(sh + uBias, 0.0, 1.0);
  if (uFlat > 0.5) sh = uLit;
  float m = uMat;
  if (uStripe > 0.0 && fract(vUv.x * uStripe + vUv.y * uTwist) > 0.5) m = uMat2;
  gl_FragColor = vec4(m / 255.0, sh, clamp((vD - 10.5) / 12.0, 0.0, 1.0), uPart / 255.0);
}`;
let PART = 0;
function mat(id, o = {}) {
  return new THREE.ShaderMaterial({ vertexShader: VS, fragmentShader: FS, blending: THREE.NoBlending, side: o.double ? THREE.DoubleSide : THREE.FrontSide,
    uniforms: { uMat: { value: id }, uMat2: { value: o.mat2 || id }, uPart: { value: o.part || 1 }, uFlat: { value: o.flat ? 1 : 0 }, uLit: { value: o.lit === undefined ? 1 : o.lit }, uBias: { value: o.bias || 0 },
      uStripe: { value: o.stripe || 0 }, uTwist: { value: o.twist || 0 }, uRidge: { value: o.ridge || 0 } } });
}
const newPart = () => ++PART;

const SPH = new THREE.SphereGeometry(1, 20, 14);
function ball(parent, m, x, y, z, sx, sy, sz) {
  const o = new THREE.Mesh(SPH, m); o.position.set(x, y, z); o.scale.set(sx, sy === undefined ? sx : sy, sz === undefined ? sx : sz); parent.add(o); return o;
}
function grp(parent, x = 0, y = 0, z = 0) { const g = new THREE.Group(); g.position.set(x, y, z); parent.add(g); return g; }

// もこもこの毛のかたまり: 楕円のまわりに玉を並べる。玉は1つずつ rest(元の位置)・dir(外向き)・ph(ゆれのずれ)・w(ゆれやすさ)を持つ
function wool(parent, m, c, rad, count, rMin, rMax, seed, o = {}) {
  const R = rng(seed), puffs = [];
  if (!o.noCore) ball(parent, m, c.x, c.y, c.z, rad.x * 0.9, rad.y * 0.9, rad.z * 0.9);
  for (let i = 0; i < count; i++) {
    const t = (i + 0.5) / count, phi = Math.acos(1 - 2 * t), th = Math.PI * (1 + Math.sqrt(5)) * i + (o.rot || 0);
    const dir = V3(Math.sin(phi) * Math.cos(th), Math.cos(phi), Math.sin(phi) * Math.sin(th));
    if (o.keep && !o.keep(dir)) { R(); R(); R(); continue; }
    const r = rMin + (rMax - rMin) * R(), k = 1 + (R() - 0.5) * 0.12;
    const p = V3(c.x + dir.x * rad.x * k, c.y + dir.y * rad.y * k, c.z + dir.z * rad.z * k);
    const mesh = ball(parent, m, p.x, p.y, p.z, r);
    puffs.push({ mesh, rest: p, dir, r, ph: R() * 6.283, w: 0.45 + 0.55 * Math.abs(dir.y * 0.5 + 0.5) });
  }
  return puffs;
}

// 巻き角: 根元が太く、先へ細くなりながら、外へ開いて巻く。side = +1 が右(画面では左)
function hornGeo(side) {
  const N = 84, RS = 12, pos = [], nor = [], uv = [], idx = [], pts = [], rad = [];
  for (let i = 0; i <= N; i++) {
    const u = i / N, phi = THREE.MathUtils.degToRad(152 - 455 * u), Rc = 0.50 - 0.37 * u;
    // 顔の横の面で、頭のてっぺん → 外 → 下 → 内 → 上 と巻く。途中でうしろへ回り、先は手前へ出る
    const z = -0.10 - 0.34 * Math.sin(Math.PI * Math.min(1, u * 1.5)) + 0.52 * u * u;
    pts.push(V3(side * (0.60 + Rc * Math.cos(phi)), 0.03 + Rc * Math.sin(phi) - 0.10 * u, z)); rad.push(0.185 * Math.pow(1 - u, 0.62) + 0.014);
  }
  let up = V3(0, 0, 1);
  for (let i = 0; i <= N; i++) {
    const t = pts[Math.min(N, i + 1)].clone().sub(pts[Math.max(0, i - 1)]).normalize();
    const a = up.clone().sub(t.clone().multiplyScalar(up.dot(t))).normalize(), b = t.clone().cross(a).normalize(); up = a;
    for (let j = 0; j <= RS; j++) {
      const an = j / RS * Math.PI * 2, n = a.clone().multiplyScalar(Math.cos(an)).add(b.clone().multiplyScalar(Math.sin(an)));
      const rr = rad[i] * (1 + 0.05 * Math.sin(i * 1.1));
      pos.push(pts[i].x + n.x * rr, pts[i].y + n.y * rr, pts[i].z + n.z * rr); nor.push(n.x, n.y, n.z); uv.push(i / N, j / RS);
    }
  }
  for (let i = 0; i < N; i++) for (let j = 0; j < RS; j++) { const a = i * (RS + 1) + j, b = a + RS + 1; idx.push(a, a + 1, b, b, a + 1, b + 1); }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); g.setAttribute('normal', new THREE.Float32BufferAttribute(nor, 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2)); g.setIndex(idx);
  return { g, tip: pts[N], mid: pts[Math.round(N * 0.55)] };
}

export function build(canvas) {
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: false, alpha: true });
  renderer.setPixelRatio(1); renderer.setClearColor(0x000000, 0);
  const rt = new THREE.WebGLRenderTarget(FW * SS, FH * SS, { minFilter: THREE.NearestFilter, magFilter: THREE.NearestFilter, depthBuffer: true });
  const scene = new THREE.Scene();
  const cam = new THREE.PerspectiveCamera(20, FW / FH, 1, 40); cam.position.set(0, 3.75, 16.6); cam.lookAt(0, 2.03, 0); cam.updateMatrixWorld();

  const S = {};                       // 動かす部品
  const root = S.root = grp(scene), turn = S.turn = grp(root), spin = S.spin = grp(turn, 0, 1.72, 0), torso = S.torso = grp(spin, 0, 0, -0.1);
  const pWool = newPart(), pHead = newPart(), pHornR = newPart(), pHornL = newPart(), pLeg = [newPart(), newPart(), newPart(), newPart()], pRope = newPart(), pCloud = newPart(), pHalo = newPart(), pEar = newPart(), pTuft = newPart(), pMane = newPart(), pFruit = newPart(), pJaw = newPart();
  const mWool = mat(M.wool, { part: pWool }), mSkinLeg = pLeg.map(p => mat(M.skin, { part: p })), mHoof = pLeg.map(p => mat(M.hoof, { part: p }));

  // 体の毛・しっぽ
  S.puffs = wool(torso, mWool, V3(0, 0, -0.1), V3(0.82, 0.74, 1.16), 64, 0.30, 0.43, 7);
  S.tail = grp(torso, 0, 0.18, -1.32); S.puffs.push(...wool(S.tail, mWool, V3(0, 0, -0.1), V3(0.2, 0.2, 0.24), 8, 0.15, 0.2, 31));
  // 首まわりのたてがみ(顔を囲む大きな輪)
  S.mane = grp(torso, 0, 0.36, 0.92); const mMane = mat(M.wool, { part: pMane, bias: 0.02 });
  S.manePuffs = [];
  { const R = rng(99);
    for (let i = 0; i < 13; i++) { const a = i / 13 * Math.PI * 2 + 0.24, rr = 0.33 + R() * 0.08, rad = 0.70 + (R() - 0.5) * 0.06, lo = Math.sin(a) < -0.3 ? 1.12 : 1;
      const p = V3(Math.cos(a) * rad * 1.02, Math.sin(a) * rad * 0.96 * lo - 0.02, 0.02 + R() * 0.06); const mesh = ball(S.mane, mMane, p.x, p.y, p.z, rr);
      S.manePuffs.push({ mesh, rest: p, dir: V3(Math.cos(a), Math.sin(a), 0.2).normalize(), r: rr, ph: R() * 6.283, w: 0.8 }); }
    for (let i = 0; i < 9; i++) { const a = i / 9 * Math.PI * 2, rr = 0.30 + R() * 0.07; const p = V3(Math.cos(a) * 0.42, Math.sin(a) * 0.40 - 0.03, 0.18); const mesh = ball(S.mane, mMane, p.x, p.y, p.z, rr);
      S.manePuffs.push({ mesh, rest: p, dir: V3(Math.cos(a), Math.sin(a), 0.5).normalize(), r: rr, ph: R() * 6.283, w: 0.5 }); }
    ball(S.mane, mMane, 0, 0, -0.1, 0.7, 0.7, 0.5); }

  // 頭(顔は濃い藍。おでこが広く、鼻先へ細くなる)
  const neck = S.neck = grp(torso, 0, 0.50, 1.10), head = S.head = grp(neck, 0, 0.14, 0.50); head.scale.setScalar(1.42);
  const mSkin = mat(M.skin, { part: pHead }), ax = V3(0, -0.80, 0.60).normalize();
  ball(head, mSkin, 0, 0, 0, 0.37, 0.35, 0.35);
  { const g = new THREE.CylinderGeometry(0.205, 0.345, 0.56, 18, 1, true), m = new THREE.Mesh(g, mSkin); m.position.copy(ax.clone().multiplyScalar(0.3)); m.quaternion.setFromUnitVectors(V3(0, 1, 0), ax); head.add(m); }
  ball(head, mSkin, ax.x * 0.58, ax.y * 0.58, ax.z * 0.58, 0.215, 0.2, 0.215);
  S.nose = ball(head, mat(M.nose, { part: pHead, bias: 0.05 }), 0, ax.y * 0.60 + 0.045, ax.z * 0.60 + 0.165, 0.10, 0.065, 0.06);
  // 下あご(鳴く・あくびのとき開く)と口の中
  S.jaw = grp(head, 0, ax.y * 0.40 - 0.02, ax.z * 0.40 - 0.16);
  ball(S.jaw, mat(M.skin, { part: pJaw, bias: -0.06 }), 0, -0.19, 0.20, 0.16, 0.085, 0.2);
  S.mouth = ball(S.jaw, mat(M.mouth, { part: pJaw, flat: 1, lit: 0.5 }), 0, -0.13, 0.22, 0.12, 0.05, 0.15);
  // 目(金に光る。横長の瞳は make_sheep.py がドットで描く。ここは位置と向きの目印)
  const mEye = mat(M.eye, { part: pHead, flat: 1, lit: 1 });
  S.eyes = [1, -1].map(s => { const e = grp(head, s * 0.218, -0.07, 0.285); ball(e, mEye, 0, 0, 0, 0.088, 0.066, 0.05); ball(e, mat(M.pupil, { part: pHead, flat: 1, lit: 0 }), 0, 0, 0.036, 0.07, 0.02, 0.02); return e; });
  // まゆの毛(目の上にかぶさって、にらむ目つきになる)
  S.brows = [1, -1].map(s => { const b = ball(head, mSkin, s * 0.21, 0.02, 0.285, 0.11, 0.04, 0.08); b.rotation.z = -s * 0.5; return b; });
  // 耳(角の下から横へ)
  const mEar = mat(M.skin, { part: pEar, bias: -0.03 });
  S.ears = [1, -1].map(s => { const e = grp(head, s * 0.31, -0.10, -0.06); const m = ball(e, mEar, s * 0.17, -0.10, 0, 0.20, 0.07, 0.11); m.rotation.z = -s * 0.95; ball(e, mat(M.nose, { part: pEar }), s * 0.175, -0.11, 0.05, 0.12, 0.035, 0.065).rotation.z = -s * 0.95; return e; });
  // 頭の毛
  S.tuftPuffs = wool(head, mat(M.wool, { part: pTuft, bias: 0.03 }), V3(0, 0.3, -0.08), V3(0.22, 0.13, 0.2), 9, 0.15, 0.2, 5, { keep: d => d.y > -0.3 });
  // 巻き角(金)
  S.horns = [1, -1].map((s, i) => { const h = hornGeo(s), m = new THREE.Mesh(h.g, mat(M.horn, { part: i ? pHornL : pHornR, ridge: 120 })); m.position.set(s * 0.04, 0.10, -0.04); head.add(m);
    const tip = grp(m, h.tip.x, h.tip.y, h.tip.z), mid = grp(m, h.mid.x, h.mid.y, h.mid.z); return { m, tip, mid }; });

  // しめ縄(紅白のねじり)と橙。胸の前にさげる
  S.rope = grp(torso, 0, -0.02, 1.10);
  { const g = new THREE.TorusGeometry(0.72, 0.095, 10, 48), m = new THREE.Mesh(g, mat(M.ropeR, { mat2: M.ropeW, part: pRope, stripe: 13, twist: 1.0 })); m.rotation.x = -0.62; m.scale.set(1, 1.0, 1); S.rope.add(m);
    const f = S.fruit = grp(S.rope, 0, -0.63, 0.50); ball(f, mat(M.fruit, { part: pFruit }), 0, -0.04, 0, 0.15, 0.135, 0.15);
    const lf = ball(f, mat(M.leaf, { part: pFruit }), 0.07, 0.10, 0.02, 0.10, 0.035, 0.06); lf.rotation.z = 0.5; ball(f, mat(M.leaf, { part: pFruit }), -0.06, 0.10, 0.02, 0.085, 0.03, 0.05).rotation.z = -0.6;
    S.tassels = [1, -1].map(s => { const t = grp(S.rope, s * 0.40, -0.50, 0.42); const c = new THREE.Mesh(new THREE.CylinderGeometry(0.035, 0.075, 0.3, 8), mat(M.ropeR, { part: pFruit })); c.position.y = -0.15; t.add(c); return t; }); }

  // 脚: つけ根の毛玉 → 藍のすね → 金のひづめ。hip と knee で曲がる
  S.legs = [[0.40, 0.70], [-0.40, 0.70], [0.44, -0.86], [-0.44, -0.86]].map(([x, z], i) => {
    const hip = grp(torso, x, -0.42, z); const thigh = ball(hip, mat(M.wool, { part: pWool }), 0, -0.08, 0, 0.29, 0.36, 0.31);
    const knee = grp(hip, 0, -0.36, 0.0);
    const sh = new THREE.Mesh(new THREE.CylinderGeometry(0.135, 0.10, 0.62, 10), mSkinLeg[i]); sh.position.y = -0.31; knee.add(sh);
    ball(knee, mat(M.wool, { part: pLeg[i], bias: 0.02 }), 0, -0.60, 0, 0.165, 0.10, 0.165);      // 足首の毛
    const hoof = new THREE.Mesh(new THREE.CylinderGeometry(0.11, 0.165, 0.20, 10), mHoof[i]); hoof.position.y = -0.76; knee.add(hoof);
    const foot = grp(knee, 0, -0.86, 0);
    return { hip, knee, foot, thigh };
  });

  // 足元の夢の雲と、うしろの日輪
  S.cloud = grp(root, 0, -0.02, -0.45);
  S.cloudPuffs = wool(S.cloud, mat(M.cloud, { part: pCloud }), V3(0, 0, 0), V3(1.5, 0.10, 0.95), 30, 0.24, 0.42, 23, { keep: d => d.y > -0.75 });
  S.halo = grp(root, 0, 2.45, -1.7); S.haloSpin = grp(S.halo);
  { const mh = mat(M.halo, { part: pHalo, flat: 1, lit: 0.6 }), mh2 = mat(M.halo, { part: pHalo, flat: 1, lit: 1 });
    S.haloSpin.add(new THREE.Mesh(new THREE.TorusGeometry(1.32, 0.04, 6, 64), mh2));
    S.haloSpin.add(new THREE.Mesh(new THREE.TorusGeometry(1.14, 0.022, 6, 64), mh));
    for (let i = 0; i < 16; i++) { const a = i / 16 * Math.PI * 2, L = i % 2 ? 0.16 : 0.34, c = new THREE.Mesh(new THREE.ConeGeometry(i % 2 ? 0.035 : 0.06, L, 5), i % 2 ? mh : mh2); c.position.set(Math.cos(a) * (1.40 + L / 2), Math.sin(a) * (1.40 + L / 2), 0); c.rotation.z = a - Math.PI / 2; S.haloSpin.add(c); } }
  S.chest = grp(torso, 0, 0.0, 1.2);

  // ---------- 姿勢を当てはめる ----------
  const REST = { neck: neck.position.clone(), head: head.position.clone() };
  function apply(p) {
    const g = (k, d = 0) => (p[k] === undefined ? d : p[k]), T = g('t');
    root.position.set(g('x'), g('y'), g('z')); turn.rotation.set(0, g('yaw'), 0);
    spin.rotation.set(g('pitch') + g('spin'), 0, g('roll')); spin.scale.set(1 + g('squash') * -0.5, 1 + g('squash'), 1 + g('squash') * -0.5);
    spin.position.y = 1.72 + g('lift');
    torso.rotation.set(0, g('twist'), g('lean'));
    const curl = g('curl');
    neck.rotation.set(g('neckPitch') + curl * 0.9, g('neckYaw'), 0); neck.position.copy(REST.neck).add(V3(0, -curl * 0.25, -curl * 0.25 + g('reach')));
    head.rotation.set(g('headPitch') + curl * 0.7, g('headYaw'), g('headRoll'));
    S.mane.scale.setScalar(1 + g('bristle') * 0.14); S.mane.rotation.z = g('maneRoll');
    S.jaw.rotation.x = g('jaw') * 0.75;
    S.ears.forEach((e, i) => { e.rotation.z = (i ? -1 : 1) * (g('ear') + g(i ? 'earL' : 'earR')); e.rotation.y = (i ? -1 : 1) * g('earBack'); });
    S.tail.rotation.set(g('tailUp'), g('tailWag'), 0);
    S.rope.rotation.set(g('ropeSwingX'), 0, g('ropeSwing')); S.fruit.rotation.z = -g('ropeSwing') * 1.6 + g('fruitSwing'); S.tassels.forEach((t, i) => { t.rotation.z = -g('ropeSwing') * 2 + g('fruitSwing') * (i ? 1.3 : 0.8); });
    ['FR', 'FL', 'BR', 'BL'].forEach((n, i) => { const L = S.legs[i]; L.hip.rotation.set(g('hip' + n) - curl * (i < 2 ? 1.1 : -1.1), 0, g('splay' + n)); L.knee.rotation.x = g('knee' + n) + curl * (i < 2 ? 1.9 : -1.9); L.hip.position.y = -0.42 + g('up' + n); });
    // 毛のゆれ: 息でふくらむ + 動きに遅れてついてくる(lag) + 逆立つ(bristle)
    const lag = V3(g('lagX'), g('lagY'), g('lagZ')), br = g('bristle'), breath = g('breath');
    for (const list of [S.puffs, S.manePuffs, S.tuftPuffs]) for (const q of list) {
      const j = Math.sin(T * 6.283 + q.ph) * 0.012 + breath * 0.03;
      q.mesh.position.copy(q.rest).addScaledVector(q.dir, j + br * 0.07).addScaledVector(lag, q.w);
      q.mesh.scale.setScalar(q.r * (1 + br * 0.16 + Math.sin(T * 6.283 * 2 + q.ph) * 0.02));
    }
    // 雲: ゆっくり流れて形が変わる
    S.cloud.visible = g('cloud', 1) > 0.01; S.cloud.scale.setScalar(Math.max(0.01, g('cloud', 1))); S.cloud.position.set(g('cloudX'), -0.02 + g('cloudY'), -0.45);
    for (const q of S.cloudPuffs) { const a = T * 6.283 + q.ph; q.mesh.position.set(q.rest.x + Math.sin(a) * 0.07, q.rest.y + Math.sin(a * 2 + 1) * 0.03, q.rest.z + Math.cos(a) * 0.05); q.mesh.scale.setScalar(q.r * (1 + 0.1 * Math.sin(a + q.ph))); }
    S.halo.visible = g('halo', 1) > 0.01; S.halo.scale.setScalar(Math.max(0.01, g('halo', 1))); S.haloSpin.rotation.z = g('haloRot'); S.halo.rotation.set(g('haloFlip') * Math.PI * 2, 0, 0); S.halo.position.set(0, 2.45 + g('haloY'), -1.7);
    scene.updateMatrixWorld(true);
  }
  // 画面の中の位置(ドット)。発射位置や、目・光の描きこみに使う
  function proj(o) { const v = new THREE.Vector3().setFromMatrixPosition(o.matrixWorld), d = v.clone().applyMatrix4(cam.matrixWorldInverse).z; v.project(cam); return [(v.x * 0.5 + 0.5) * FW, (1 - (v.y * 0.5 + 0.5)) * FH, -d]; }
  function markers() {
    const hq = new THREE.Quaternion(); head.getWorldQuaternion(hq); const f = V3(0, 0, 1).applyQuaternion(hq), r = V3(1, 0, 0).applyQuaternion(hq);
    return { eyeR: proj(S.eyes[0]), eyeL: proj(S.eyes[1]), nose: proj(S.nose), mouth: proj(S.mouth), hornR: proj(S.horns[0].tip), hornL: proj(S.horns[1].tip), hornMidR: proj(S.horns[0].mid), hornMidL: proj(S.horns[1].mid),
      chest: proj(S.chest), fruit: proj(S.fruit), halo: proj(S.halo), cloud: proj(S.cloud), tail: proj(S.tail), body: proj(torso),
      hoofFR: proj(S.legs[0].foot), hoofFL: proj(S.legs[1].foot), hoofBR: proj(S.legs[2].foot), hoofBL: proj(S.legs[3].foot), headFwd: [f.x, f.y, f.z], headRight: [r.x, r.y, r.z] };
  }
  // 1コマ描いて、ドットごとに (素材, 明るさ, 奥行き, 部位) へまとめる。素材は 4×4 の中でいちばん多いもの。半分より少ないドットは透明
  const buf = new Uint8Array(FW * SS * FH * SS * 4), out = new Uint8Array(FW * FH * 4);
  function render(p) {
    apply(p); renderer.setRenderTarget(rt); renderer.clear(); renderer.render(scene, cam); renderer.readRenderTargetPixels(rt, 0, 0, FW * SS, FH * SS, buf);
    const W4 = FW * SS, cnt = new Uint8Array(32), need = Math.round(SS * SS * (p.cover || 0.5));
    for (let y = 0; y < FH; y++) for (let x = 0; x < FW; x++) {
      cnt.fill(0); let cov = 0;
      for (let j = 0; j < SS; j++) { let i = ((FH * SS - 1 - (y * SS + j)) * W4 + x * SS) * 4; for (let k = 0; k < SS; k++, i += 4) { const m = buf[i]; if (m) { cnt[m]++; cov++; } } }
      const o = (y * FW + x) * 4;
      if (cov < need) { out[o] = out[o + 1] = out[o + 2] = out[o + 3] = 0; continue; }
      let bm = 0, bc = 0; for (let m = 1; m < 32; m++) if (cnt[m] > bc) { bc = cnt[m]; bm = m; }
      let sh = 0, dep = 255, n = 0; const pc = new Map();
      for (let j = 0; j < SS; j++) { let i = ((FH * SS - 1 - (y * SS + j)) * W4 + x * SS) * 4; for (let k = 0; k < SS; k++, i += 4) if (buf[i] === bm) { sh += buf[i + 1]; n++; if (buf[i + 2] < dep) dep = buf[i + 2]; pc.set(buf[i + 3], (pc.get(buf[i + 3]) || 0) + 1); } }
      let bp = 0, bpc = 0; for (const [k, v] of pc) if (v > bpc) { bpc = v; bp = k; }
      out[o] = bm; out[o + 1] = Math.round(sh / n); out[o + 2] = dep; out[o + 3] = bp;
    }
    let s = ''; for (let i = 0; i < out.length; i += 8192) s += String.fromCharCode.apply(null, out.subarray(i, i + 8192));
    return { data: btoa(s), mk: markers() };
  }
  return { S, apply, render, markers, cam, scene };
}
