import { MOOK_LOOK_MAX } from "./ownership.js";
import { isPack3Pattern } from "./pack3.js";
import { isPack4Pattern } from "./pack4.js";
import { isPack5Pattern } from "./pack5.js";
import { validatePath } from "./custompath.js";
import { containsNgWord, stripInvisible } from "./ngwords/index.js";

/** ボスの動きの種類の数。0=止まる(キャラクターのボスは、その場でゆらゆら) 1=横にゆっくり 2=横にはやい 3=上下 4=円 5=8の字 6=ワープ 7=円(逆) 8=8の字(逆) 9=横ゆっくり(逆) 10=横はやい(逆)
 *  11=動かない(1.5.6〜。キャラクターのボスも、ゆれずに止まる。needs: 13)(Swift の Simulation.bossMoveCount と同じ) */
export const BOSS_MOVE_COUNT = 13;
/** 完全に止まる動き(1.5.6〜) */
export const BOSS_MOVE_STILL = 11;
/** 自機を追う(1.6.0〜。有料。needs: 14) */
export const BOSS_MOVE_CHASE_V = 12;

export const WAVE_DURATIONS = { survive: [10, 20, 30, 45, 60, 90, 120], boss: [30, 60, 90, 120, 180] } as const;
export const MAX_WAVES = 6;
export const INTERMISSION_BUDGET = 2;

export const DURATIONS = { survive: [10, 20, 30, 45, 60, 90, 120], boss: [0, 30, 60, 90, 120, 180], damage: [30, 60, 90, 120, 180], sequence: [] } as const;
// 並びを変えない(乱数シードに順番を使っている)。新しいものは必ず後ろに足す
export const PATTERNS = ["ring", "spiral", "aim", "rain", "sweep", "sideL", "sideR", "corner", "homing", "flower", "star", "heart", "beam", "cross", "accel", "bounce", "stopgo", "split", "timed", "twinRing", "tripleRing", "pinwheel", "ripple", "whirl", "slither", "curtain", "swayFan", "drizzle", "comet", "shotgun", "sniper", "twinAim", "zigzagAim", "accelRing", "homingRing", "bounceRing", "freezeRing", "shatterRing", "pulseRing", "freezeCurtain", "splitCurtain", "wavyRing", "petalFan", "waveSpiral", "tide", "ladder", "helix", "rapidFan", "lightRain", "custom", "chargeBeam", "boomerang", "giantOrb", "sweepLaser", "mine", "meteor", "gridLaser", "gravity", "orbit", "snake", "bubble", "swirl", "angelTwin", "angelFeather", "angelHalo", "angelCross", "angelParadise", "kitsuneLanterns", "kitsuneBarrier", "kitsuneSunshower", "kitsuneTorii", "kitsuneDance", "iceCage", "iceIcicles", "iceBlizzard", "iceFreeze", "iceMirror", "reaperScythe", "reaperSouls", "reaperChains", "reaperDeadline", "reaperRiver", "witchAbyss", "witchBubbles", "witchTentacles", "witchMaelstrom", "witchInk", "mechLockOn", "mechMissiles", "mechGatling", "mechGrid", "mechOverload", "puniPoyon", "puniShower", "puniKorokoro", "puniPurupuru", "puniOsusowake", "hireSukui", "hireYoyo", "hireHanabi", "hireRipple", "hireKaiyu", "dragonBreath", "dragonRaid", "dragonGale", "dragonInhale", "dragonGlide", "dragonRoar", "dragonQuake", "dragonTail", "dragonRampage", "dragonEnd", "dragonWings", "dragonGeyser", "dragonClaw", "dragonTwister", "dragonJaws",
  // 弾幕パック3(1.4.2)
  "radialLaser", "lightning", "carpetBomb", "dashShot", "implode", "pincer", "whirlwind", "bounceBall", "needle", "trackLaser", "blinkShot",
  // ノエル(期間限定のボス、1.5.0)
  "santaGift", "santaBell", "santaCane", "santaTree", "santaDelivery",
  // 弾幕パック4(1.6.0)
  "zoneRain", "encircle", "slideLaser", "uprising", "pinball", "wrapShot", "trailDrop", "stepShot", "pendulum", "constellation", "proximity",
  // 弾幕パック5(1.7.0)
  "needleRing", "needleRain", "needleChase", "needleSpiral", "wideBeam", "twinBeam", "spinBeam", "fanBeam",
  // 羊王(2027 年のお正月の期間限定のボス、1.8.0)
  "sheepCount", "sheepDoze", "sheepFlip", "sheepClouds", "sheepOmen", "sheepKuji", "sheepMochi", "sheepKoma", "sheepRoll", "sheepDawn"] as const;
export type Pattern = (typeof PATTERNS)[number];
export type Mode = "survive" | "boss" | "damage" | "sequence";
export type WaveKind = "survive" | "boss";
/** 見た目のテーマ。classic は標準(データには入れない) */
/** xmas は 1.5.0 から(期間限定で売る)。古い版は知らない名前を標準の見た目で読むので、needs は付けない */
export const THEMES = ["sakura", "ocean", "aurora", "gold", "neon", "rainbow", "xmas"] as const;
export type Theme = (typeof THEMES)[number];
export type LifeMode = "lives" | "hp";
export const LIVES_RANGE = [1, 5] as const;
export const HP_RANGE = [3, 20] as const;

export interface Emitter {
  t: Pattern; x: number; y: number; s: number; e: number; i: number; c: number; v: number; r: number; k: number; ph: number;
  /** 出す場所(ボス戦・ダメージ勝負): 0 または未指定 = ボスの位置、1 = x, y の場所 */
  p?: 0 | 1;
  /** パターン全体を回す角度(度、-180〜180)。0 または未指定 = 回さない */
  a?: number;
  /** 弾幕作成モードで描いた軌道(t が custom のときだけ) */
  path?: number[];
  /** 弾の見た目(1=くの字 2=丸。未指定=パターンの標準)。見た目だけ */
  sh?: 1 | 2 | 3;
  /** 左右反転(線対称)。1 のときだけ入れる */
  mir?: 1;
  /** 狙い方(1.3.0 から): 1 = 固定(真下)、2 = ランダム(月ごとに変わる)。未指定 = 自機狙い */
  aim?: 1 | 2;
  /** 左から・右からの弾が出る高さ(1.4.2 から): 1 = 画面全体、2 = 下半分。未指定 = 標準(上から 78%)。sideL / sideR だけ */
  yr?: 1 | 2;
  /** 弾の大きさ(%。1.5.1 から): 50〜300 の 10 刻み。100 は入れない。当たる広さ・かする広さ・光線の太さも同じ倍率(needs: 10) */
  sz?: number;
  /** 画面の外へ出た弾を、端から WIDE_MARGIN px 離れるまで消さない(1.5.1 から。1 だけ入れる。needs: 10) */
  om?: 1;
  /** 発射位置を撃つたびにずらす半径(px。1.5.1 から): 10〜150 の 10 刻み(needs: 10) */
  jr?: number;
  /** 光線の予告の秒数(0.3〜3 の 0.1 刻み。1 は入れない)と、照射の秒数(0.1〜3 の 0.1 刻み)。1.5.2 から(needs: 11) */
  bc?: number;
  bf?: number;
  /** 逆再生(1.5.4 から。1 だけ入れる): 弾が画面の端から発射台へ戻ってきて消える(needs: 12) */
  rv?: 1;
  /** 発射台の動き(1.5.4 から。1 左右 2 上下 3 円 4 8の字 5 ジグザグ 6 自機を追う)。決めた場所から撃つ発射台だけ(needs: 12) */
  mv?: number;
  /** 動く幅(px。10〜150 の 10 刻み。60 は入れない)と、1周の秒数(1〜10 の 0.5 刻み。4 は入れない)。mv があるときだけ */
  mw?: number;
  mt?: number;
  /** 撃つ秒と止める秒(1.6.0 から。2つそろって。0.5〜30 の 0.5 刻み。needs: 14) */
  bn?: number;
  bo?: number;
  /** はね返る弾が、下の端でもはね返る(1.6.0 から。1 だけ。needs: 14) */
  bb?: 1;
  /** 回復の弾(1.6.0 から。1 だけ。needs: 14) */
  hl?: 1;
  /** だんだん大きく・小さく(1.6.0 から): 最後の大きさ(0〜300 の 10 刻み)と、かける秒数(0.5〜10 の 0.5 刻み。2 は入れない)。needs: 14 */
  gz?: number;
  gt?: number;
  /** 1.6.3 から(needs: 15): 動きの向きを反対に(1 だけ)・動き始めの位置(度。15 〜 345 の 15 刻み)。動く発射台だけ(自機を追うには付けない) */
  mr?: 1;
  ma?: number;
  /** はじける数(2〜24)。分裂・地雷・近接信管など(BURST_PATTERNS)だけ */
  bk?: number;
  /** 曲がり具合(%。0〜300 の 10 刻み。100 は入れない)。CURVE_PATTERNS だけ */
  cv?: number;
  /** 円の広さ(%。30〜300 の 10 刻み。100 は入れない)。衛星・つむじ風だけ */
  ow?: number;
  /** 衛星が、動く発射台・ボスについていく(1 だけ)。衛星だけ */
  fo?: 1;
  /** 1.7.0 から(needs: 16): ボス戦の撃ち始め(秒。段階が始まってから。0.5〜60 の 0.5 刻み)。ボスの場面だけ */
  bs?: number;
  /** 上の端でもはね返る(1 だけ) */
  ub?: 1;
  /** 光線の太さ(%。30〜400 の 10 刻み。100 は入れない) */
  bw?: number;
  /** 弾に載る発射台: 同じ場面の、何番目(1 から)の発射台の弾に載るか(1段だけ) */
  cr?: number;
  /** 弾の演出(1〜63。アプリの BulletFx)。見た目だけなので needs は付けない */
  fx?: number;
}
export const BOSS_START_MAX = 60, BEAM_WIDTH_MIN = 30, BEAM_WIDTH_MAX = 400, BULLET_FX_MAX = 63, ENEMY_MOTION_MAX = 6;
/** 光線を撃つパターン(アプリの Emitter.beamPatterns と同じ。test/unit.test.ts がアプリの一覧と照合する) */
export const BEAM_PATTERNS: readonly string[] = ["chargeBeam", "sweepLaser", "gridLaser", "angelCross", "mechLockOn", "mechGrid", "puniPurupuru", "radialLaser", "lightning", "trackLaser", "slideLaser", "wideBeam", "twinBeam", "spinBeam", "fanBeam"];
/** ほかの発射台を載せられないパターン(アプリの Emitter.canCarry が false のもの。光線と、飛んでいかないもの・竜王の技) */
const NO_CARRY: readonly string[] = [...BEAM_PATTERNS, "meteor", "carpetBomb", "mine"];
/** はじける数を決められるパターン(アプリの Emitter.burstPatterns と同じ) */
export const BURST_PATTERNS: readonly string[] = ["split", "shatterRing", "splitCurtain", "mine", "proximity"];
/** 曲がり具合を決められるパターン(アプリの Emitter.curvePatterns と同じ) */
export const CURVE_PATTERNS: readonly string[] = ["tripleRing", "boomerang", "swirl"];
/** 円の広さを決められるパターン(アプリの Emitter.ringPatterns と同じ) */
export const RING_PATTERNS: readonly string[] = ["orbit", "whirlwind"];
export const BURST_COUNT_MIN = 2, BURST_COUNT_MAX = 24, CURVE_MAX = 300, RING_SIZE_MIN = 30, RING_SIZE_MAX = 300;
/** 発射台の縦の位置・1回に撃つ数の上限(1.6.3 から。それまでは 0.6 と 36。超えるものは needs: 15) */
export const EMITTER_MAX_Y = 1, LEGACY_EMITTER_MAX_Y = 0.6, EMITTER_MAX_COUNT = 72, LEGACY_EMITTER_MAX_COUNT = 36;
/** 螺旋(1.6.3 の発射台の動き。needs: 15) */
export const MOVE_SPIRAL = 7;

/** 会話の1行(アプリの TalkLine と同じ): w 0 = ボス・1 = 自機、n 名前(10文字まで)、x せりふ(1〜60文字・2行まで) */
export interface TalkLine { w: 0 | 1; n?: string; x: string }
export const MAX_TALK_LINES = 12, MAX_TALK_NAME = 10, MAX_TALK_TEXT = 60;
/** 会話を検証する。空のせりふは捨てる。NGワード・URL は拒否。何も残らなければ undefined */
export function talkVal(v: unknown, boss: boolean): { ok: true; v?: TalkLine[] } | { ok: false; error: string } {
  if (v === undefined || v === null) return { ok: true };
  if (!boss || !Array.isArray(v) || v.length > MAX_TALK_LINES) return { ok: false, error: "talk" };
  const out: TalkLine[] = [];
  for (const item of v) {
    if (!isObj(item) || (item.w !== 0 && item.w !== 1) || typeof item.x !== "string") return { ok: false, error: "talk" };
    const text = normalizeMultiline(stripInvisible(item.x), 2);
    if (text === null || len(text) > MAX_TALK_TEXT) return { ok: false, error: "talk" };
    if (text === "") continue;
    let name: string | undefined;
    if (item.n !== undefined && item.n !== null) {
      if (typeof item.n !== "string") return { ok: false, error: "talk" };
      const nm = stripInvisible(item.n).replace(/\s+/g, " ").trim();
      if (len(nm) > MAX_TALK_NAME) return { ok: false, error: "talk" };
      if (nm !== "") name = nm;
    }
    if (hasLink(text) || (name !== undefined && hasLink(name))) return { ok: false, error: "talk-link" };
    if (hasNg(text) || (name !== undefined && containsNgWord(name))) return { ok: false, error: "talk-ng-word" };
    out.push({ w: item.w, ...(name !== undefined ? { n: name } : {}), x: text });
  }
  return { ok: true, v: out.length > 0 ? out : undefined };
}
/** 段階が変わっても弾を消さない: true / false / 無し。true はボスだけ */
function keepVal(v: unknown, boss: boolean): { ok: boolean; v?: true } {
  if (v === undefined || v === null || v === false) return { ok: true };
  if (v !== true || !boss) return { ok: false };
  return { ok: true, v: true };
}

/** ボスの段階の名前と必殺技(見た目だけ。アプリの PhaseInfo と同じ) */
export interface PhaseInfo { n?: string; sp?: true; /** 必殺技の演出の種類(1 = 一文字ずつ、2 = 魔法陣。帯のカットインは入れない)。必殺技のときだけ。1.4.0 から */ fx?: 1 | 2;
  /** 必殺技の効果音(1〜7。鳴らさないときは入れない)。必殺技のときだけ。1.4.0 から */ se?: number;
  /** 名前を出さない(金色の帯を出さない)。必殺技でない段階だけ。1.4.0 から */ h?: true }

export interface Wave {
  kind: WaveKind;
  durationSec: number;
  bossHp: number | null;
  bossMove: number | null;
  emitters: Emitter[];
  warning?: true;
  defeat?: number;
  /** ボスの大きさ(0=小 2=大。中=標準は入れない)。当たる範囲も変わる */
  bossSize?: number;
  /** 雑魚の姿の大きさ(0〜2) */
  mooks?: number;
  /** 雑魚を倒せる(true だけ入れる)。雑魚を出すときだけ。1.2.0 から */
  mooksBreakable?: true;
  /** 倒せる雑魚を倒すのに当てる回数(1〜50。標準の 20 は入れない)。倒せるときだけ */
  mookHits?: number;
  /** 雑魚を全部倒したら次へ(クリア)。耐える場面で、倒せる雑魚がいるときだけ。1.2.0 から */
  mooksClear?: true;
  /** ボスの体に触れるとダメージ(true だけ入れる)。ボスの場面・ボス戦・ダメージ勝負だけ。1.3.0 から(needs: 3) */
  bodyHit?: true;
  /** ボスの見た目(1〜5。標準=0は入れない。5 は堕天使で、位置と当たる範囲が変わる)・雑魚の見た目(1〜4)。図形のボスと雑魚は見た目だけ */
  bossLook?: number;
  mookLook?: number;
  /** 覚醒する段階(2〜段階の数)。ボスの場面だけ */
  awaken?: number;
  /** ボスの段階の数(4 か 5。3 は入れない)。ボスの場面だけ。1.3.0 から(needs: 3) */
  phases?: number;
  /** 段階ごとの名前(16文字まで)と必殺技。見た目だけ。ボスの場面だけ。1.3.0 から */
  phaseInfo?: PhaseInfo[];
  /** 竜王だけ: 段階ごとの姿(0 通常・1 蒼炎・2 紫電・3 白金。段階の数と同じ長さ。全部 0 は入れない)。1.4.0 から(needs: 5) */
  forms?: number[];
  /** 竜王だけ: 姿が変わるときのカットインを出さない(true だけ入れる)。見た目だけ。1.4.0 から */
  noCutIn?: true;
  /** このボスを倒したときの1UP(1 = 落ちてくるのを拾う、2 = 自動)。最後の場面には付けない。1.3.0 から(needs: 3) */
  oneUp?: 1 | 2;
  /** 段階ごとのボスの動き(段階1から順に 0〜10。段階の数と同じ長さ。全部が bossMove と同じなら入れない)。1.5.1 から(needs: 10) */
  pm?: number[];
  /** 段階ごとのボスの位置(段階の数と同じ長さ。2つそろって。全部が bossX・bossY と同じなら入れない)。1.7.0 から(needs: 16) */
  hx?: number[];
  hy?: number[];
  /** ボス・雑魚の絵だけの動き(1〜6)。見た目だけ。1.7.0 から */
  bmo?: number;
  mmo?: number;
  /** 耐久の段階の秒数(0 はふつう。段階の数と同じ長さ)。1.5.2 から(needs: 11) */
  pd?: number[];
  /** 段階が変わっても弾を消さない(true だけ入れる)。ボスだけ。1.6.0 から(needs: 14) */
  kb?: true;
  /** 会話(ボスの場面の前に出す。見た目だけ)。1.6.0 から */
  talk?: TalkLine[];
  /** やられる直前のせりふ(ボスの体力が0になったとき、撃破の演出の前に出す。見た目だけ)。1.6.0 から */
  dtalk?: TalkLine[];
  /** ボスの位置(動きの中心。x は 0.2〜0.8、y は 0.1〜0.3、0.05 刻み。標準=x 0.5, y 0.2 は入れない) */
  bossX?: number;
  bossY?: number;
}

export interface Stage {
  /** ボスの位置(動きの中心)。標準は入れない */
  bossX?: number;
  bossY?: number;
  name: string;
  authorName: string;
  mode: Mode;
  durationSec: number;
  bossHp: number | null;
  bossMove: number | null;
  emitters: Emitter[];
  formatVersion: 1;
  /** 自機の耐久。標準(ライフ1)のときは入れない */
  lifeMode?: LifeMode;
  lifeCount?: number;
  /** 遊ぶときに流れる BGM の番号(0〜4)。標準の曲のときは入れない */
  bgm?: number;
  /** ステージの見た目(作者が決める)。標準(classic)のときは入れない */
  themeBullets?: Theme;
  themeBackground?: Theme;
  themeShip?: Theme;
  /** 発射位置の予告(点線のひし形)を出さない。出す(標準)のときは入れない。生き残りのステージだけ */
  hideMarkers?: true;
  /** 連戦の場面(mode が sequence のとき) */
  waves?: Wave[];
  /** ボス戦・ダメージ勝負の開始前の警告 */
  bossWarning?: true;
  /** ボス戦の撃破の演出(標準=爆発は入れない) */
  bossDefeat?: number;
  bossSize?: number;
  mooks?: number;
  /** 雑魚を倒せる(true だけ入れる)。雑魚を出すときだけ。1.2.0 から */
  mooksBreakable?: true;
  /** 倒せる雑魚を倒すのに当てる回数(1〜50。標準の 20 は入れない)。倒せるときだけ */
  mookHits?: number;
  /** 雑魚を全部倒したら次へ(クリア)。耐える場面で、倒せる雑魚がいるときだけ。1.2.0 から */
  mooksClear?: true;
  /** ボスの体に触れるとダメージ(true だけ入れる)。ボスの場面・ボス戦・ダメージ勝負だけ。1.3.0 から(needs: 3) */
  bodyHit?: true;
  /** 作者が選んだドット絵の自機の ID(招待のごほうびなど)。遊ぶ全員にその自機で見える。持っているかは publishStage で確かめる。1.2.0 から */
  shipSkin?: string;
  /** 作者が書いたステージの説明(200文字・10行まで。なければ入れない)。見た目だけで、計算には関わらない。1.3.0 から */
  desc?: string;
  bossLook?: number;
  mookLook?: number;
  /** 覚醒する段階(2〜段階の数)。ボス戦・ダメージ勝負だけ */
  awaken?: number;
  /** ボスの段階の数(4 か 5)・段階ごとの名前と必殺技(Wave と同じ。ボス戦・ダメージ勝負だけ)。1.3.0 から */
  phases?: number;
  phaseInfo?: PhaseInfo[];
  /** 竜王だけ: 段階ごとの姿(0 通常・1 蒼炎・2 紫電・3 白金。段階の数と同じ長さ。全部 0 は入れない)。1.4.0 から(needs: 5) */
  forms?: number[];
  /** 段階ごとのボスの動き(Wave.pm と同じ。ボス戦・ダメージ勝負だけ)。1.5.1 から(needs: 10) */
  pm?: number[];
  /** 段階ごとのボスの位置(段階の数と同じ長さ。2つそろって。全部が bossX・bossY と同じなら入れない)。1.7.0 から(needs: 16) */
  hx?: number[];
  hy?: number[];
  /** ボス・雑魚の絵だけの動き(1〜6)。見た目だけ。1.7.0 から */
  bmo?: number;
  mmo?: number;
  /** 耐久の段階の秒数(0 はふつう。段階の数と同じ長さ)。1.5.2 から(needs: 11) */
  pd?: number[];
  /** 段階が変わっても弾を消さない(true だけ入れる)。ボスだけ。1.6.0 から(needs: 14) */
  kb?: true;
  /** 会話(ボスの場面の前に出す。見た目だけ)。1.6.0 から */
  talk?: TalkLine[];
  /** やられる直前のせりふ(ボスの体力が0になったとき、撃破の演出の前に出す。見た目だけ)。1.6.0 から */
  dtalk?: TalkLine[];
  /** 竜王だけ: 姿が変わるときのカットインを出さない(true だけ入れる。Wave と同じ)。見た目だけ。1.4.0 から */
  noCutIn?: true;
  /** 自機の撃ち方(標準=standard は入れない)。作者が決めて、遊ぶ全員がその撃ち方で遊ぶ */
  shot?: "spread" | "heavy";
  /** 作者が付けた、毎日のごほうびの演出(報酬の番号。種類ごとに1つまで、種類の順)。見た目だけ */
  rewardFx?: number[];
  /** 世界のステージ一覧のプレビューを始める秒(1〜長さの30%まで。0 は入れない)。見た目だけ */
  previewStart?: number;
  /** 一覧でプレビューを見せない(ネタバレ防止)。見た目だけ */
  noPreview?: true;
}

/** 毎日のごほうび: 全部で365個、5種類(軌跡・火花・オーラ・爆発・称号)。ステージに付けられるのは称号を除く4種類 */
const REWARD_TOTAL = 365;
const REWARD_KIND_COUNT = 5;
const REWARD_FX_KINDS = 4;

/** 大きさ・見た目の共通の検査: 範囲外は不正。標準の値は保存しない(undefined を返す) */
/** ボスの大きさの指定。0〜2 は小・中・大、10〜44 は半径(px)。小・中・大と同じ半径は 0・1・2 に戻す(アプリの Wave.sanitizedSize と同じ)。中(標準)は undefined */
const BOSS_RADII_STD = [17, 24, 34];
export const BOSS_RADIUS_MIN = 10, BOSS_RADIUS_MAX = 44;
function bossSizeVal(v: unknown): { ok: true; v: number | undefined } | { ok: false } {
  if (v === undefined || v === null) return { ok: true, v: undefined };
  if (typeof v !== "number" || !Number.isInteger(v)) return { ok: false };
  let n = v;
  if (n >= BOSS_RADIUS_MIN && n <= BOSS_RADIUS_MAX) { const i = BOSS_RADII_STD.indexOf(n); n = i >= 0 ? i : n; }
  else if (n < 0 || n > 2) return { ok: false };
  return { ok: true, v: n === 1 ? undefined : n };
}

/** キャラクターのボスの大きさの指定(半径 px、20〜60)。標準(40)は保存しない(アプリの Wave.sanitizedCharacterSize と同じ) */
export const CHARACTER_RADIUS_MIN = 20, CHARACTER_RADIUS_MAX = 60, CHARACTER_RADIUS_STD = 40;
function characterSizeVal(v: unknown): { ok: true; v: number | undefined } | { ok: false } {
  if (v === undefined || v === null) return { ok: true, v: undefined };
  if (typeof v !== "number" || !Number.isInteger(v) || v < CHARACTER_RADIUS_MIN || v > CHARACTER_RADIUS_MAX) return { ok: false };
  return { ok: true, v: v === CHARACTER_RADIUS_STD ? undefined : v };
}
/** 見た目の番号に合わせて、大きさを検査する(キャラクターのボスと、図形のボスで範囲が違う) */
const sizeValFor = (look: number | undefined, v: unknown) => ((look ?? 0) >= BOSS_CHARACTER_MIN ? characterSizeVal(v) : bossSizeVal(v));

function optInt(v: unknown, lo: number, hi: number, std: number | null): { ok: true; v: number | undefined } | { ok: false } {
  if (v === undefined || v === null) return { ok: true, v: undefined };
  const n = int(v, lo, hi);
  if (n === null) return { ok: false };
  return { ok: true, v: n === std ? undefined : n };
}

/** ボスの位置の指定(0.05 刻み)。範囲外・刻み違いは null。標準の位置と同じなら undefined(入れない) */
function homeVal(v: unknown, lo: number, hi: number, std: number): { ok: boolean; v?: number } {
  if (v === undefined || v === null) return { ok: true };
  if (typeof v !== "number" || !Number.isFinite(v) || v < lo - 1e-9 || v > hi + 1e-9) return { ok: false };
  const r = Math.round(v * 20) / 20;
  if (Math.abs(r - v) > 1e-6) return { ok: false };
  return Math.abs(r - std) < 1e-6 ? { ok: true } : { ok: true, v: r };
}

/** ボスの見た目の最大の番号(0〜4 は図形、5 は堕天使、6 は九尾の巫女、7 は雪の女王)。アプリの BossCharacter.maxLook と同じ */
export const BOSS_LOOK_MAX = 15;
/** 羊王(2027 年のお正月の期間限定で売るボス)の見た目の番号。1.8.0 から。竜王と同じ作り(技で本体が動く・段階ごとに姿を選ぶ) */
export const SHEEP_LOOK = 15;
/** 竜王と同じ作りの、大きなボスか(アプリの BossCharacter.isGiant) */
export const isGiantLook = (look: number | undefined): boolean => look === 13 || look === SHEEP_LOOK;
/** サンタ娘(期間限定で売るボス)の見た目の番号。1.5.0 から */
export const SANTA_LOOK = 14;
/** 竜王の見た目の番号(技で本体が動く・段階ごとに姿を選ぶ)。1.4.0 から */
export const DRAGON_LOOK = 13;
/** 専用の絵を持つボスの番号の最小値(これ以上は、大きさ・動きの設定を使わない) */
export const BOSS_CHARACTER_MIN = 5;
/** 堕天使だけが使える技。堕天使(bossLook 5)のボスの場面にだけ置ける */
export const FALLEN_ANGEL_PATTERNS = ["angelTwin", "angelFeather", "angelHalo", "angelCross", "angelParadise"] as const;
/** 九尾の巫女だけが使える技。九尾(bossLook 6)のボスの場面にだけ置ける */
export const KITSUNE_PATTERNS = ["kitsuneLanterns", "kitsuneBarrier", "kitsuneSunshower", "kitsuneTorii", "kitsuneDance"] as const;
/** 雪の女王だけが使える技。雪の女王(bossLook 7)のボスの場面にだけ置ける */
export const ICE_QUEEN_PATTERNS = ["iceCage", "iceIcicles", "iceBlizzard", "iceFreeze", "iceMirror"] as const;
/** 死神だけが使える技。死神(bossLook 8)のボスの場面にだけ置ける */
export const REAPER_PATTERNS = ["reaperScythe", "reaperSouls", "reaperChains", "reaperDeadline", "reaperRiver"] as const;
/** 深海の魔女だけが使える技。魔女(bossLook 9)のボスの場面にだけ置ける */
export const WITCH_PATTERNS = ["witchAbyss", "witchBubbles", "witchTentacles", "witchMaelstrom", "witchInk"] as const;
/** 機神だけが使える技。機神(bossLook 10)のボスの場面にだけ置ける */
export const MECH_PATTERNS = ["mechLockOn", "mechMissiles", "mechGatling", "mechGrid", "mechOverload"] as const;
/** ぷにまるだけが使える技。ぷにまる(bossLook 11)のボスの場面にだけ置ける */
export const HIRE_PATTERNS = ["hireSukui", "hireYoyo", "hireHanabi", "hireRipple", "hireKaiyu"] as const;
/** ノエル(クリスマスの期間限定のボス、bossLook 14)だけが使える技 */
export const SANTA_PATTERNS = ["santaGift", "santaBell", "santaCane", "santaTree", "santaDelivery"] as const;
export const PUNI_PATTERNS = ["puniPoyon", "puniShower", "puniKorokoro", "puniPurupuru", "puniOsusowake"] as const;
/** 竜王だけが使える技。竜王(bossLook 13)のボスの場面にだけ置ける */
export const DRAGON_PATTERNS = ["dragonBreath", "dragonRaid", "dragonGale", "dragonInhale", "dragonGlide", "dragonRoar", "dragonQuake", "dragonTail", "dragonRampage", "dragonEnd"] as const;
/** 竜王の、数・速さ・向きを自由に決められる技(1.4.0)。これも竜王(bossLook 13)のボスにだけ置ける */
export const DRAGON_FREE_PATTERNS = ["dragonWings", "dragonGeyser", "dragonClaw", "dragonTwister", "dragonJaws"] as const;
/** 羊王だけが使える技。羊王(bossLook 15)のボスの場面にだけ置ける。竜王の大技と同じく、弾の設定は使わない */
export const SHEEP_PATTERNS = ["sheepCount", "sheepDoze", "sheepFlip", "sheepClouds", "sheepOmen", "sheepKuji", "sheepMochi", "sheepKoma", "sheepRoll", "sheepDawn"] as const;
/** ボスのキャラクター専用の技と、持ち主の見た目の番号(堕天使 5、九尾 6、雪の女王 7、死神 8、魔女 9、機神 10、ぷにまる 11)。アプリの Pattern.moves(of:) と同じ */
const MOVE_OWNERS: ReadonlyArray<readonly [readonly string[], number]> = [[FALLEN_ANGEL_PATTERNS, 5], [KITSUNE_PATTERNS, 6], [ICE_QUEEN_PATTERNS, 7], [REAPER_PATTERNS, 8], [WITCH_PATTERNS, 9], [MECH_PATTERNS, 10], [PUNI_PATTERNS, 11], [HIRE_PATTERNS, 12], [DRAGON_PATTERNS, 13], [DRAGON_FREE_PATTERNS, 13], [SANTA_PATTERNS, 14], [SHEEP_PATTERNS, 15]];
/** ボスのキャラクター専用の技を、持ち主でない見た目のボスに置いていないか(true なら不正) */
const wrongBossPattern = (list: Emitter[], look: number | undefined): boolean =>
  list.some((m) => MOVE_OWNERS.some(([moves, owner]) => moves.includes(m.t) && look !== owner));

/**
 * ステージを遊ぶのに必要なアプリの内容のレベル(アプリの DanmakuConfig.contentLevel と同じ。1=1.1.2 まで、2=1.2.0〜の新しいボス)。
 * 新しいボス(bossLook 6 以上。堕天使の次から)を使うステージに付ける。古いアプリには届かないが、これからのアプリは、自分より大きいレベルのステージを「アップデートが必要」と案内できる
 */
export const NEW_BOSS_LOOK_MIN = 6;
/** 雑魚を倒すのに当てる回数: 無し、または 1〜50 の整数(倒せるときだけ)。20(標準)は入れない */
function mookHitsVal(v: unknown, breakable: boolean): { ok: boolean; v?: number } {
  if (v === undefined || v === null) return { ok: true };
  if (!breakable || typeof v !== "number" || !Number.isInteger(v) || v < 1 || v > 50) return { ok: false };
  return { ok: true, v: v === 20 ? undefined : v };
}
/** 雑魚を全部倒したら次へ: true / false / 無し。true は、耐える場面で倒せる雑魚が1体以上いるときだけ(画面の端から撃つ種類には雑魚が出ない) */
function mooksClearVal(v: unknown, allowed: boolean, ems: readonly Emitter[]): { ok: boolean; v?: true } {
  if (v === undefined || v === null || v === false) return { ok: true };
  if (v !== true || !allowed || !ems.some((m) => !["rain", "sideL", "sideR", "corner", "lightning", "pincer", "zoneRain", "encircle", "slideLaser", "uprising", "constellation", "needleRain"].includes(m.t) && m.cr === undefined)) return { ok: false };
  return { ok: true, v: true };
}
/** 弾の色の番号の最後(アプリの Emitter.darkColor と同じ)。0〜4 はテーマの色、5 は 1.4.3 からの黒っぽい暗い色(needs: 8) */
export const DARK_COLOR = 5;
/** 6 は真っ白(1.5.1 から。needs: 10) */
export const WHITE_COLOR = 6;
/** 7・8 はテーマの6色目・7色目(1.5.2 から。needs: 11)。8 が色の番号の最後(アプリの Emitter.lastColor と同じ) */
export const LAST_COLOR = 8;
/** 耐久の段階の秒数の範囲(アプリの Wave.holdRange と同じ) */
const HOLD_MIN = 3, HOLD_MAX = 60;
/** 弾の大きさ(%)と、発射位置のずれ(px)の範囲(アプリの Emitter.sizeRange / jitterRange と同じ) */
const SIZE_MIN = 50, SIZE_MAX = 200, JITTER_MIN = 10, JITTER_MAX = 150;
/** 弾の速さの下限(1.5.4 から 0.1。1 より遅い弾は needs: 12。アプリの Emitter.speedRange と同じ) */
export const SPEED_MIN = 0.1, SPEED_LEGACY_MIN = 1;
/** 発射台の動きの数(アプリの EmitterMove と同じ)と、幅・1周の秒数の標準と範囲(アプリの Emitter.moveWidthDefault など と同じ) */
export const MOVE_KINDS = 7, MOVE_WIDTH_DEFAULT = 60, MOVE_WIDTH_MIN = 10, MOVE_WIDTH_MAX = 150, MOVE_PERIOD_DEFAULT = 4, MOVE_PERIOD_MIN = 1, MOVE_PERIOD_MAX = 10;
const NO_POSITION: readonly string[] = ["rain", "sideL", "sideR", "corner", "lightning", "pincer", "zoneRain", "encircle", "slideLaser", "uprising", "constellation", "needleRain"];
/** 撃つ秒・止める秒の範囲、だんだん大きく・小さくの範囲(アプリの Emitter.burstRange / growSizeRange / growTimeRange と同じ) */
export const BURST_MIN = 0.5, BURST_MAX = 30, GROW_SIZE_MIN = 0, GROW_SIZE_MAX = 300, GROW_TIME_MIN = 0.5, GROW_TIME_MAX = 10, GROW_TIME_DEFAULT = 2;
/** ボスの HP の刻み(1.6.0 から 10。50 で割り切れないものは needs: 14) */
export const BOSS_HP_STEP = 10, LEGACY_BOSS_HP_STEP = 50;

/** 0.1 刻みの数か(範囲の中)。そうでなければ null */
const tenths = (v: unknown, lo: number, hi: number): number | null => {
  if (typeof v !== "number" || !Number.isFinite(v)) return null;
  const r = Math.round(v * 10) / 10;
  return Math.abs(r - v) < 1e-9 && r >= lo && r <= hi ? r : null;
};

/** ボスの段階の数の標準(3)と上限。1.3.0 から 4・5、1.4.2 から 1(段階なし)・2(needs: 7) */
export const PHASE_COUNT_MIN = 3, PHASE_COUNT_MAX = 5, PHASE_COUNT_LOW = 1;
/** 撃つ段階の値を、段階の番号の一覧にする(アプリの Emitter.phases(of:) と同じ)。0 や形の正しくない値は [] */
export function phasesOf(code: number): number[] {
  if (!Number.isInteger(code) || code <= 0) return [];
  const digits = String(code).split("").map(Number);
  if (!digits.every((d) => d >= 1 && d <= PHASE_COUNT_MAX)) return [];
  for (let i = 1; i < digits.length; i++) if (digits[i]! <= digits[i - 1]!) return [];
  return digits;
}
/** 撃つ段階の値が、段階の数 n のボスで正しいか: 0(全部)か、n 以下の段階を小さい順に並べた数で、全部ではないもの */
export const isPhaseCode = (ph: number, n: number): boolean => {
  if (ph === 0) return true;
  const d = phasesOf(ph);
  return d.length > 0 && d.length < n && d.every((x) => x <= n);
};
/** この段階で撃つか(アプリの Emitter.fires(inPhase:) と同じ) */
export const firesInPhase = (ph: number, phase: number): boolean => ph === 0 || phasesOf(ph).includes(phase);
/** 段階ごとの名前と必殺技を検証する。段階の数と同じ長さの配列。名前は1〜16文字・改行なし・NGワードなし。演出の種類は 1 か 2、効果音は 1〜7(どちらも必殺技だけ)。何も付いていなければ undefined */
function phaseInfoVal(v: unknown, n: number, boss: boolean): { ok: true; v?: PhaseInfo[] } | { ok: false; error: string } {
  if (v === undefined || v === null) return { ok: true };
  if (!boss || !Array.isArray(v) || v.length !== n) return { ok: false, error: "phase-info" };
  const out: PhaseInfo[] = [];
  for (const item of v) {
    if (!isObj(item)) return { ok: false, error: "phase-info" };
    const p: PhaseInfo = {};
    if (item.n !== undefined && item.n !== null) {
      if (typeof item.n !== "string") return { ok: false, error: "phase-info" };
      // 見えない文字(ゼロ幅スペースなど)を除いてから、前後の空白を取る。アプリの trim では消えない文字(U+2028 など)だけの名前は、
      // サーバーでは空になる。そのときは「名前なし」として扱う(拒否しない)
      const name = stripInvisible(item.n).trim();
      if (name !== "") {
        if (len(name) > MAX_PHASE_NAME || /[\r\n\u2028\u2029]/.test(name)) return { ok: false, error: "phase-info" };
        if (hasLink(name)) return { ok: false, error: "phase-link" };
        if (containsNgWord(name)) return { ok: false, error: "phase-ng-word" };
        p.n = name;
      }
    }
    if (item.sp !== undefined && item.sp !== null && item.sp !== false) {
      if (item.sp !== true) return { ok: false, error: "phase-info" };
      p.sp = true;
    }
    // 演出の種類: 0(帯のカットイン)は入れない。必殺技でない段階に付いていたら、捨てる(アプリの PhaseInfo.sanitized と同じ)
    if (item.fx !== undefined && item.fx !== null && item.fx !== 0) {
      if (item.fx !== 1 && item.fx !== 2) return { ok: false, error: "phase-info" };
      if (p.sp) p.fx = item.fx;
    }
    // 効果音: 鳴らさない(0)は入れない。必殺技でない段階に付いていたら、捨てる
    if (item.se !== undefined && item.se !== null && item.se !== 0) {
      if (typeof item.se !== "number" || !Number.isInteger(item.se) || item.se < 1 || item.se > MAX_PHASE_SE) return { ok: false, error: "phase-info" };
      if (p.sp) p.se = item.se;
    }
    // 名前を出さない: 必殺技の段階に付いていたら、捨てる(アプリの PhaseInfo.sanitized と同じ)
    if (item.h !== undefined && item.h !== null && item.h !== false) {
      if (item.h !== true) return { ok: false, error: "phase-info" };
      if (!p.sp) p.h = true;
    }
    out.push(p);
  }
  return { ok: true, v: out.some((p) => p.n !== undefined || p.sp || p.h) ? out : undefined };
}
type LevelPart = { bossLook?: number; bossSize?: number; bossMove?: number | null; bossX?: number; bossY?: number; mooksBreakable?: true };
/** 1 つの場面(または 1 面のステージ)が、1.2.0 以降の内容を使うか */
const needsNew = (p: LevelPart): boolean =>
  (p.bossLook ?? 0) >= NEW_BOSS_LOOK_MIN || (p.bossSize ?? 0) >= BOSS_RADIUS_MIN || p.mooksBreakable === true ||
  // 堕天使(1.1.2 からある)でも、動き・位置・大きさを変えたものは、1.2.0 以降でないと同じに動かない
  ((p.bossLook ?? 0) >= BOSS_CHARACTER_MIN && ((p.bossMove ?? 0) !== 0 || p.bossX !== undefined || p.bossY !== undefined || p.bossSize !== undefined));
export function contentLevelOf(bossLook: number | undefined, waves: readonly LevelPart[] | undefined, bossSize?: number, extra: Omit<LevelPart, "bossLook" | "bossSize"> = {}): number {
  // 新しいボス、半径で決めた大きさ(10〜44)、キャラクターのボスの動き・位置・大きさを使うステージは、レベル2
  if (needsNew({ bossLook, bossSize, ...extra })) return 2;
  return (waves ?? []).some(needsNew) ? 2 : 1;
}

/** 時間無制限のボス戦を打ち切る長さ(秒)。アプリの Stage.unlimitedCapSec と同じ */
export const UNLIMITED_CAP_SEC = 600;
/** 実際に使う制限時間(秒) */
export const timeLimitSec = (mode: string, durationSec: number) => (mode === "boss" && durationSec === 0 ? UNLIMITED_CAP_SEC : durationSec);   // 連戦の durationSec は、場面の合計(切り替えの時間を含む)

/** 選べる BGM の数(5・6 は竜王の曲。1.4.0 から。7 はクリスマスの曲。1.5.0 から。アプリの Stage.bgmCount と同じ)。古い版は、知らない番号をいつもの曲で鳴らす */
export const BGM_COUNT = 8;

export const MAX_NAME = 20;
export const MAX_AUTHOR = 12;
/** 発射台の上限(アプリの DanmakuConfig.maxEmitters と同じ)。1.4.0 までは 8 で、9個目からは古い版で捨てられるので needs: 6 にする */
export const MAX_EMITTERS = 40;
/** 1.6.2 までの発射台の上限(17個目からは古い版で捨てられるので needs: 15。1.6.3 から、作る人が買うと 40 まで) */
export const LEGACY_MAX_EMITTERS_162 = 16;
/** 1.4.0 までの発射台の上限(アプリの DanmakuConfig.legacyMaxEmitters と同じ) */
export const LEGACY_MAX_EMITTERS = 8;
/** 段階の名前の長さの上限(アプリの PhaseInfo.maxName と同じ) */
export const MAX_PHASE_NAME = 16;
/** 必殺技の効果音の番号の上限(アプリの PhaseInfo.seRange と同じ) */
export const MAX_PHASE_SE = 7;
export const MAX_REPLAY_CHARS = 120_000;

export type Validated = { ok: true; stage: Stage; clearReplay: string | null } | { ok: false; error: string };

const r2 = (n: number) => Math.round(n * 100) / 100;
const isObj = (v: unknown): v is Record<string, unknown> => typeof v === "object" && v !== null && !Array.isArray(v);
const num = (v: unknown, lo: number, hi: number): number | null =>
  typeof v === "number" && Number.isFinite(v) && v >= lo && v <= hi ? v : null;
const int = (v: unknown, lo: number, hi: number): number | null => {
  const n = num(v, lo, hi);
  return n !== null && Number.isInteger(n) ? n : null;
};
const len = (s: string) => [...s].length;

/** 発射台の一覧を検証して、丸めて返す。timing: 生き残りの場面は、開始と終わりの時間の整合も見る。fireFromPoint: ボスの場面だけ、好きな場所から出せる */
function validateEmitters(raw: unknown, opts: { survive: boolean; limit: number; boss: boolean; phases?: number }): { ok: true; list: Emitter[] } | { ok: false; error: string } {
  if (!Array.isArray(raw) || raw.length < 1 || raw.length > MAX_EMITTERS) return { ok: false, error: "emitter-count" };
  const list: Emitter[] = [];
  for (const item of raw) {
    if (!isObj(item) || !(PATTERNS as readonly unknown[]).includes(item.t)) return { ok: false, error: "emitter-pattern" };
    const x = num(item.x, 0, 1), y = num(item.y, 0, EMITTER_MAX_Y), s = num(item.s, 0, 180), e = num(item.e, 0, 180);
    const i = num(item.i, 0.05, 15), c = int(item.c, 1, EMITTER_MAX_COUNT), v = num(item.v, SPEED_MIN, 5), r = num(item.r, -90, 90);
    // 撃つ段階の値の上限は 2345(段階 5 のボスで、全部ではない並びのいちばん大きいもの)。正しい並びかは isPhaseCode で見る
    const k = int(item.k, 0, LAST_COLOR), ph = int(item.ph ?? 0, 0, 2345);
    if (ph !== null && !isPhaseCode(ph, opts.phases ?? 3)) return { ok: false, error: "emitter-range" };
    const fp = int(item.p ?? 0, 0, 1);
    const ang = int(item.a ?? 0, -180, 180);
    const sh = int(item.sh ?? 0, 0, 3);   // 0 は標準。3(棒)は 1.4.2 から(見た目だけなので、古い版では標準の形になるだけ)
    const mir = int(item.mir ?? 0, 0, 1);
    // 狙い方: 1 か 2 だけ残す(アプリの Emitter.sanitizedAim と同じ。ほかの値は自機狙い)
    const aim = item.aim === 1 || item.aim === 2 ? item.aim : 0;
    if ([x, y, s, e, i, c, v, r, k, ph, fp, ang, sh, mir].some((n) => n === null)) return { ok: false, error: "emitter-range" };
    // 回せないパターン(雨・横切り・隅・掃射)に角度は付けられない
    if (ang !== 0 && ["rain", "needleRain", "sideL", "sideR", "corner", "lightning", "pincer", "zoneRain", "slideLaser", "uprising", "constellation"].includes(item.t as string)) return { ok: false, error: "emitter-range" };
    // 高さの範囲: 左から・右からだけ、1 か 2(アプリの Emitter.sanitizedHeightRange と同じ)
    const yr = item.yr === undefined || item.yr === null ? 0 : item.yr;
    if (yr !== 0 && !((yr === 1 || yr === 2) && (item.t === "sideL" || item.t === "sideR"))) return { ok: false, error: "emitter-range" };
    // 弾の大きさ(50〜300 の 10 刻み。100 は標準なので捨てる)・画面の外でも消さない(1 だけ)・発射位置のずれ(10〜150 の 10 刻み)。1.5.1 から
    const sz = item.sz === undefined || item.sz === null ? 100 : int(item.sz, SIZE_MIN, SIZE_MAX);
    if (sz === null || sz % 10 !== 0) return { ok: false, error: "emitter-range" };
    const om = item.om === undefined || item.om === null ? 0 : item.om === 1 ? 1 : null;
    if (om === null) return { ok: false, error: "emitter-range" };
    const jr = item.jr === undefined || item.jr === null ? 0 : int(item.jr, JITTER_MIN, JITTER_MAX);
    if (jr === null || jr % 10 !== 0) return { ok: false, error: "emitter-range" };
    // 光線の予告・照射の秒数(1.5.2)。0.1 刻み。予告の 1 秒は標準なので捨てる(アプリの sanitizedBeamCharge / sanitizedBeamFire と同じ)
    const bc = item.bc === undefined || item.bc === null ? 1 : tenths(item.bc, 0.3, 3);
    const bf = item.bf === undefined || item.bf === null ? 0 : tenths(item.bf, 0.1, 3);
    if (bc === null || bf === null) return { ok: false, error: "emitter-range" };
    // 逆再生・発射台の動き(1.5.4)。竜王の大技には付けない。動きは、決めた場所から撃つ発射台だけ(ボスの場面は p = 1 のときだけ)
    const bigDragon = (DRAGON_PATTERNS as readonly string[]).includes(item.t as string) || (SHEEP_PATTERNS as readonly string[]).includes(item.t as string);
    const rv = item.rv === undefined || item.rv === null ? 0 : item.rv === 1 && !bigDragon ? 1 : null;
    const mv = item.mv === undefined || item.mv === null ? 0 : int(item.mv, 1, MOVE_KINDS);
    if (rv === null || mv === null) return { ok: false, error: "emitter-range" };
    if (mv !== 0 && (bigDragon || NO_POSITION.includes(item.t as string) || (opts.boss && fp !== 1))) return { ok: false, error: "emitter-range" };
    const mw = item.mw === undefined || item.mw === null ? MOVE_WIDTH_DEFAULT : int(item.mw, MOVE_WIDTH_MIN, MOVE_WIDTH_MAX);
    const mt = item.mt === undefined || item.mt === null ? MOVE_PERIOD_DEFAULT : num(item.mt, MOVE_PERIOD_MIN, MOVE_PERIOD_MAX);
    if (mw === null || mw % 10 !== 0 || mt === null || Math.round(mt * 2) !== mt * 2) return { ok: false, error: "emitter-range" };
    if (mv === 0 && (mw !== MOVE_WIDTH_DEFAULT || mt !== MOVE_PERIOD_DEFAULT)) return { ok: false, error: "emitter-range" };
    // 撃つ・止める(2つそろって。0.5 刻み)・下でもはね返る・回復の弾・だんだん大きく/小さく(1.6.0)。竜王の大技には付けない
    const halves = (x: unknown, lo: number, hi: number): number | null => (typeof x === "number" && Number.isFinite(x) && x >= lo && x <= hi && Math.round(x * 2) === x * 2 ? x : null);
    const hasBn = item.bn !== undefined && item.bn !== null, hasBo = item.bo !== undefined && item.bo !== null;
    if (hasBn !== hasBo || (hasBn && bigDragon)) return { ok: false, error: "emitter-range" };
    const bn = hasBn ? halves(item.bn, BURST_MIN, BURST_MAX) : 0, bo = hasBo ? halves(item.bo, BURST_MIN, BURST_MAX) : 0;
    const bb = item.bb === undefined || item.bb === null ? 0 : item.bb === 1 && !bigDragon ? 1 : null;
    const hl = item.hl === undefined || item.hl === null ? 0 : item.hl === 1 && !bigDragon ? 1 : null;
    const gz = item.gz === undefined || item.gz === null ? -1 : !bigDragon ? int(item.gz, GROW_SIZE_MIN, GROW_SIZE_MAX) : null;
    const gt = item.gt === undefined || item.gt === null ? GROW_TIME_DEFAULT : halves(item.gt, GROW_TIME_MIN, GROW_TIME_MAX);
    if (bn === null || bo === null || bb === null || hl === null || gz === null || gt === null || (gz >= 0 && gz % 10 !== 0)) return { ok: false, error: "emitter-range" };
    if (gz < 0 && gt !== GROW_TIME_DEFAULT) return { ok: false, error: "emitter-range" };
    // 1.6.3: 動きの向き・動き始めの位置(自機を追う以外の動きだけ)、はじける数・曲がり具合・円の広さ・衛星がついていく(効くパターンだけ)
    const turns = mv !== 0 && mv !== 6;
    const mr = item.mr === undefined || item.mr === null ? 0 : item.mr === 1 && turns ? 1 : null;
    const ma = item.ma === undefined || item.ma === null ? 0 : turns ? int(item.ma, 15, 345) : null;
    const bk = item.bk === undefined || item.bk === null ? 0 : !bigDragon && BURST_PATTERNS.includes(item.t as string) ? int(item.bk, BURST_COUNT_MIN, BURST_COUNT_MAX) : null;
    const cv = item.cv === undefined || item.cv === null ? 100 : !bigDragon && CURVE_PATTERNS.includes(item.t as string) ? int(item.cv, 0, CURVE_MAX) : null;
    const ow = item.ow === undefined || item.ow === null ? 100 : RING_PATTERNS.includes(item.t as string) ? int(item.ow, RING_SIZE_MIN, RING_SIZE_MAX) : null;
    const fo = item.fo === undefined || item.fo === null ? 0 : item.fo === 1 && item.t === "orbit" ? 1 : null;
    if (mr === null || ma === null || bk === null || cv === null || ow === null || fo === null || ma % 15 !== 0 || cv % 10 !== 0 || ow % 10 !== 0) return { ok: false, error: "emitter-range" };
    // 1.7.0: ボス戦の撃ち始め・上の端の反射・光線の太さ・弾に載る発射台・弾の演出
    const has = (x: unknown): boolean => x !== undefined && x !== null;
    const bs = has(item.bs) ? (opts.boss ? halves(item.bs, 0.5, BOSS_START_MAX) : null) : 0;
    const ub = has(item.ub) ? (item.ub === 1 && !bigDragon ? 1 : null) : 0;
    const bw = has(item.bw) ? (BEAM_PATTERNS.includes(item.t as string) ? int(item.bw, BEAM_WIDTH_MIN, BEAM_WIDTH_MAX) : null) : 100;
    const cr = has(item.cr) ? (!bigDragon && !NO_POSITION.includes(item.t as string) && mv === 0 && fo === 0 ? int(item.cr, 1, raw.length) : null) : 0;
    const fx = has(item.fx) ? (!bigDragon ? int(item.fx, 1, BULLET_FX_MAX) : null) : 0;
    if (bs === null || ub === null || bw === null || bw % 10 !== 0 || cr === null || fx === null || (fx & 6) === 6) return { ok: false, error: "emitter-range" };
    // 描いた軌道は、custom のときだけ付き、custom には必ず付く
    const isCustom = item.t === "custom";
    const path = isCustom ? validatePath(item.path) : null;
    if (isCustom ? path === null : item.path !== undefined && item.path !== null) return { ok: false, error: "emitter-path" };
    if (opts.survive && fp === 1) return { ok: false, error: "emitter-point" };
    if (opts.survive && ph !== 0) return { ok: false, error: "emitter-range" };
    if (opts.survive && (s! >= opts.limit || e! <= s!)) return { ok: false, error: "emitter-timing" };
    list.push({ t: item.t as Pattern, x: r2(x!), y: r2(y!), s: r2(s!), e: r2(e!), i: r2(i!), c: c!, v: r2(v!), r: Math.round(r!), k: k!, ph: ph!, ...(fp === 1 ? { p: 1 as const } : {}), ...(ang !== 0 ? { a: ang! } : {}), ...(path ? { path } : {}), ...(sh ? { sh: sh as 1 | 2 | 3 } : {}), ...(mir === 1 ? { mir: 1 as const } : {}), ...(aim ? { aim: aim as 1 | 2 } : {}), ...(yr ? { yr: yr as 1 | 2 } : {}), ...(sz !== 100 ? { sz } : {}), ...(om === 1 ? { om: 1 as const } : {}), ...(jr ? { jr } : {}), ...(bc !== 1 ? { bc } : {}), ...(bf ? { bf } : {}), ...(rv === 1 ? { rv: 1 as const } : {}), ...(mv ? { mv, ...(mw !== MOVE_WIDTH_DEFAULT ? { mw } : {}), ...(mt !== MOVE_PERIOD_DEFAULT ? { mt } : {}) } : {}),
      ...(hasBn ? { bn: bn!, bo: bo! } : {}), ...(bb === 1 ? { bb: 1 as const } : {}), ...(hl === 1 ? { hl: 1 as const } : {}),
      ...(gz >= 0 ? { gz, ...(gt !== GROW_TIME_DEFAULT ? { gt } : {}) } : {}),
      ...(mr === 1 ? { mr: 1 as const } : {}), ...(ma ? { ma } : {}), ...(bk ? { bk } : {}), ...(cv !== 100 ? { cv } : {}), ...(ow !== 100 ? { ow } : {}), ...(fo === 1 ? { fo: 1 as const } : {}),
      ...(bs ? { bs } : {}), ...(ub === 1 ? { ub: 1 as const } : {}), ...(bw !== 100 ? { bw } : {}), ...(cr ? { cr } : {}), ...(fx ? { fx } : {}) });
  }
  // 載る先は、自分以外で、ほかの弾に載っていない、弾が飛んでいく発射台だけ(アプリの Emitter.fixedRiders と同じ)
  for (let i = 0; i < list.length; i++) {
    const cr = list[i]!.cr;
    if (cr === undefined) continue;
    const parent = list[cr - 1];
    if (cr - 1 === i || !parent || parent.cr !== undefined || NO_CARRY.includes(parent.t) || parent.t.startsWith("dragon")) return { ok: false, error: "emitter-carrier" };
  }
  return { ok: true, list };
}

/** 竜王の段階ごとの姿: 無し、または 段階の数と同じ長さの 0〜3 の整数。竜王のボスだけ。全部 0 なら入れない(アプリの Wave.sanitizedForms と同じ形) */
function formsVal(v: unknown, n: number, dragon: boolean): { ok: boolean; v?: number[] } {
  if (v === undefined || v === null) return { ok: true };
  if (!dragon || !Array.isArray(v) || v.length !== n || !v.every((x) => Number.isInteger(x) && x >= 0 && x <= 3)) return { ok: false };
  return { ok: true, v: (v as number[]).every((x) => x === 0) ? undefined : [...(v as number[])] };
}

/** 耐久の段階(1.5.2): 無し、または 段階の数と同じ長さの、0(ふつう)か 3〜60 の整数。段階が2つ以上のボス(ダメージ勝負は除く)だけ。
 * 全部 0 なら入れない(アプリの Wave.sanitizedPhaseHolds と同じ形) */
function phaseHoldsVal(v: unknown, n: number, boss: boolean): { ok: boolean; v?: number[] } {
  if (v === undefined || v === null) return { ok: true };
  if (!boss || n < 2 || !Array.isArray(v) || v.length !== n || !v.every((x) => Number.isInteger(x) && (x === 0 || (x >= HOLD_MIN && x <= HOLD_MAX)))) return { ok: false };
  return { ok: true, v: (v as number[]).every((x) => x === 0) ? undefined : [...(v as number[])] };
}

/** 段階ごとのボスの動き(1.5.1): 無し、または 段階の数と同じ長さの 0〜10 の整数。ボスだけで、段階が2つ以上のとき。
 *  全部が bossMove と同じなら入れない(アプリの Wave.sanitizedPhaseMoves と同じ形) */
function phaseMovesVal(v: unknown, n: number, boss: boolean, base: number): { ok: boolean; v?: number[] } {
  if (v === undefined || v === null) return { ok: true };
  if (!boss || n < 2 || !Array.isArray(v) || v.length !== n || !v.every((x) => Number.isInteger(x) && x >= 0 && x <= BOSS_MOVE_COUNT - 1)) return { ok: false };
  return { ok: true, v: (v as number[]).every((x) => x === base) ? undefined : [...(v as number[])] };
}

/** 段階ごとのボスの位置(1.7.0): 無し、または 段階の数と同じ長さの、0.05 刻みの割合が2つそろって。全部が標準の位置と同じなら入れない(アプリの Wave.sanitizedPhaseHomes と同じ形) */
function phaseHomesVal(xs: unknown, ys: unknown, n: number, boss: boolean, baseX: number | undefined, baseY: number | undefined): { ok: boolean; v?: { hx: number[]; hy: number[] } } {
  const none = (v: unknown) => v === undefined || v === null;
  if (none(xs) && none(ys)) return { ok: true };
  if (!boss || n < 2 || !Array.isArray(xs) || !Array.isArray(ys) || xs.length !== n || ys.length !== n) return { ok: false };
  const fix = (v: unknown, lo: number, hi: number): number | null => {
    if (typeof v !== "number" || !Number.isFinite(v) || v < lo - 1e-9 || v > hi + 1e-9) return null;
    const r = Math.round(v * 20) / 20;
    return Math.abs(r - v) > 1e-6 ? null : r;
  };
  const hx = xs.map((v) => fix(v, 0.2, 0.8)), hy = ys.map((v) => fix(v, 0.1, 0.3));
  if (hx.includes(null) || hy.includes(null)) return { ok: false };
  const bx = baseX ?? 0.5, by = baseY ?? 0.2;
  if (hx.every((v) => Math.abs(v! - bx) < 0.001) && hy.every((v) => Math.abs(v! - by) < 0.001)) return { ok: true };
  return { ok: true, v: { hx: hx as number[], hy: hy as number[] } };
}

/** 連戦の場面を検証する */
function validateWaves(raw: unknown): { ok: true; list: Wave[]; total: number } | { ok: false; error: string } {
  if (!Array.isArray(raw) || raw.length < 1 || raw.length > MAX_WAVES) return { ok: false, error: "wave-count" };
  const list: Wave[] = [];
  let total = 0;
  for (const w of raw) {
    if (!isObj(w) || (w.kind !== "survive" && w.kind !== "boss")) return { ok: false, error: "wave-kind" };
    const kind: WaveKind = w.kind;
    const d = int(w.durationSec, 1, 600);
    if (d === null || !(WAVE_DURATIONS[kind] as readonly number[]).includes(d)) return { ok: false, error: "wave-duration" };
    let bossHp: number | null = null, bossMove: number | null = null;
    if (kind === "boss") {
      bossHp = int(w.bossHp, 100, 1000);
      if (bossHp === null || bossHp % BOSS_HP_STEP !== 0) return { ok: false, error: "wave-boss-hp" };
      const mv = int(w.bossMove, 0, BOSS_MOVE_COUNT - 1);
      if (mv === null) return { ok: false, error: "wave-boss-move" };
      bossMove = mv;
    } else if ((w.bossHp ?? null) !== null || (w.bossMove ?? null) !== null) {
      return { ok: false, error: "wave-boss-hp" };
    }
    const wPhases = optInt(w.phases, PHASE_COUNT_LOW, PHASE_COUNT_MAX, PHASE_COUNT_MIN);
    if (!wPhases.ok || (wPhases.v !== undefined && kind !== "boss")) return { ok: false, error: "wave-look" };
    const wN = wPhases.v ?? PHASE_COUNT_MIN;
    const em = validateEmitters(w.emitters, { survive: kind === "survive", limit: d, boss: kind === "boss", phases: wN });
    if (!em.ok) return em;
    const wInfo = phaseInfoVal(w.phaseInfo, wN, kind === "boss");
    if (!wInfo.ok) return wInfo;
    const wOneUp = optInt(w.oneUp, 1, 2, null);
    if (!wOneUp.ok || (wOneUp.v !== undefined && kind !== "boss")) return { ok: false, error: "wave-look" };
    let warning: true | undefined;
    if (w.warning !== undefined && w.warning !== null && w.warning !== false) {
      if (w.warning !== true || kind !== "boss") return { ok: false, error: "wave-warning" };
      warning = true;
    }
    let defeat: number | undefined;
    if (w.defeat !== undefined && w.defeat !== null) {
      const dv = int(w.defeat, 0, 4);
      if (dv === null || kind !== "boss") return { ok: false, error: "wave-defeat" };
      if (dv !== 1) defeat = dv;   // 1(爆発)は標準なので、保存しない
    }
    const wMooks = optInt(w.mooks, 0, 2, null);
    const wBossLook = optInt(w.bossLook, 0, BOSS_LOOK_MAX, 0);
    const wSize = sizeValFor(wBossLook.ok ? wBossLook.v : undefined, w.bossSize);
    const wMookLook = optInt(w.mookLook, 0, MOOK_LOOK_MAX, 0);
    const wAwaken = optInt(w.awaken, 1, wN, null);
    const wHx = homeVal(w.bossX, 0.2, 0.8, 0.5), wHy = homeVal(w.bossY, 0.1, 0.3, 0.2);
    if (!wHx.ok || !wHy.ok || ((wHx.v !== undefined || wHy.v !== undefined) && kind !== "boss")) return { ok: false, error: "wave-look" };
    if (!wSize.ok || !wMooks.ok || !wBossLook.ok || !wMookLook.ok || !wAwaken.ok) return { ok: false, error: "wave-look" };
    if (wAwaken.v !== undefined && kind !== "boss") return { ok: false, error: "wave-look" };
    // 専用の絵を持つボスも、1.2.0 から動き・位置・大きさを選べる(大きさの範囲は sizeValFor で検査済み)
    if ((wSize.v !== undefined || wBossLook.v !== undefined) && kind !== "boss") return { ok: false, error: "wave-look" };
    // 堕天使・九尾の技は、そのボスの場面にだけ置ける
    if (wrongBossPattern(em.list, kind === "boss" ? wBossLook.v : undefined)) return { ok: false, error: "emitter-pattern" };
    if (wMookLook.v !== undefined && wMooks.v === undefined && w.mooks === undefined) return { ok: false, error: "wave-look" };
    // 雑魚を倒せる: true か無し。雑魚を出す場面だけ
    const wBreak = w.mooksBreakable;
    if (wBreak !== undefined && wBreak !== null && wBreak !== true && wBreak !== false) return { ok: false, error: "wave-look" };
    if (wBreak === true && w.mooks === undefined) return { ok: false, error: "wave-look" };
    const wHits = mookHitsVal(w.mookHits, wBreak === true);
    if (!wHits.ok) return { ok: false, error: "wave-look" };
    const wClear = mooksClearVal(w.mooksClear, kind === "survive" && wBreak === true, em.list);
    if (!wClear.ok) return { ok: false, error: "wave-look" };
    const wBody = (w as { bodyHit?: unknown }).bodyHit;
    if (wBody !== undefined && wBody !== null && wBody !== true && wBody !== false) return { ok: false, error: "wave-look" };
    if (wBody === true && kind !== "boss") return { ok: false, error: "wave-look" };
    const wDragon = kind === "boss" && isGiantLook(wBossLook.v);
    const wForms = formsVal((w as { forms?: unknown }).forms, wN, wDragon);
    // 竜王は、覚醒の代わりに段階ごとの姿を選ぶ(覚醒は使わない)
    if (!wForms.ok || (wDragon && wAwaken.v !== undefined)) return { ok: false, error: "wave-look" };
    // カットインを出さない: 竜王でなければ、捨てる(アプリの sanitized と同じ)
    const wCut = (w as { noCutIn?: unknown }).noCutIn;
    if (wCut !== undefined && wCut !== null && wCut !== true && wCut !== false) return { ok: false, error: "wave-look" };
    const wPm = phaseMovesVal((w as { pm?: unknown }).pm, wN, kind === "boss", bossMove ?? 0);
    if (!wPm.ok) return { ok: false, error: "wave-look" };
    const wHomes = phaseHomesVal((w as { hx?: unknown }).hx, (w as { hy?: unknown }).hy, wN, kind === "boss", wHx.v, wHy.v);
    const wBmo = optInt((w as { bmo?: unknown }).bmo, 1, ENEMY_MOTION_MAX, null), wMmo = optInt((w as { mmo?: unknown }).mmo, 1, ENEMY_MOTION_MAX, null);
    if (!wHomes.ok || !wBmo.ok || !wMmo.ok || (wBmo.v !== undefined && kind !== "boss") || (wMmo.v !== undefined && wMooks.v === undefined)) return { ok: false, error: "wave-look" };
    const wPd = phaseHoldsVal((w as { pd?: unknown }).pd, wN, kind === "boss");
    if (!wPd.ok) return { ok: false, error: "wave-look" };
    const wKb = keepVal((w as { kb?: unknown }).kb, kind === "boss");
    if (!wKb.ok) return { ok: false, error: "wave-look" };
    const wTalk = talkVal((w as { talk?: unknown }).talk, kind === "boss");
    if (!wTalk.ok) return wTalk;
    const wDtalk = talkVal((w as { dtalk?: unknown }).dtalk, kind === "boss");
    if (!wDtalk.ok) return wDtalk;
    total += d;
    list.push({ kind, durationSec: d, bossHp, bossMove, emitters: em.list, ...(warning ? { warning } : {}), ...(defeat !== undefined ? { defeat } : {}),
      ...(wSize.v !== undefined ? { bossSize: wSize.v } : {}), ...(wMooks.v !== undefined ? { mooks: wMooks.v } : {}), ...(w.mooksBreakable === true && wMooks.v !== undefined ? { mooksBreakable: true as const, ...(wHits.v !== undefined ? { mookHits: wHits.v } : {}), ...(wClear.v ? { mooksClear: true as const } : {}) } : {}),
      ...(wBossLook.v !== undefined ? { bossLook: wBossLook.v } : {}), ...(wMookLook.v !== undefined ? { mookLook: wMookLook.v } : {}),
      ...(wAwaken.v !== undefined ? { awaken: wAwaken.v } : {}),
      ...(wHx.v !== undefined ? { bossX: wHx.v } : {}), ...(wHy.v !== undefined ? { bossY: wHy.v } : {}),
      ...(wBody === true ? { bodyHit: true as const } : {}),
      ...(wPhases.v !== undefined ? { phases: wPhases.v } : {}), ...(wInfo.v ? { phaseInfo: wInfo.v } : {}),
      ...(wForms.v ? { forms: wForms.v } : {}), ...(wDragon && wCut === true ? { noCutIn: true as const } : {}),
      ...(wOneUp.v !== undefined ? { oneUp: wOneUp.v as 1 | 2 } : {}), ...(wPm.v ? { pm: wPm.v } : {}), ...(wPd.v ? { pd: wPd.v } : {}), ...(wHomes.v ?? {}), ...(wBmo.v !== undefined ? { bmo: wBmo.v } : {}), ...(wMmo.v !== undefined ? { mmo: wMmo.v } : {}),
      ...(wKb.v ? { kb: true as const } : {}), ...(wTalk.v ? { talk: wTalk.v } : {}), ...(wDtalk.v ? { dtalk: wDtalk.v } : {}) });
  }
  // 1UP は、次の場面があるボスだけ(最後のボスを倒したらクリア)
  if (list[list.length - 1]?.oneUp !== undefined) return { ok: false, error: "wave-look" };
  return { ok: true, list, total: total + INTERMISSION_BUDGET * (list.length - 1) };
}

/** クライアントから届いたデータを検証する。範囲外は丸めずに拒否し、通ったものは小数2桁に揃える */
export function validatePublish(input: unknown): Validated {
  if (!isObj(input)) return { ok: false, error: "invalid-data" };

  const name = typeof input.name === "string" ? input.name.trim() : "";
  if (len(name) < 1 || len(name) > MAX_NAME) return { ok: false, error: "name-length" };
  // URL は名前にも書けない(コメント・説明と同じ)。古いアプリ(1.2.1)は知らない理由なので、「公開できませんでした」と出る
  if (hasLink(name)) return { ok: false, error: "name-link" };
  if (containsNgWord(name)) return { ok: false, error: "name-ng-word" };

  const authorName = typeof input.authorName === "string" ? input.authorName.trim() : "";
  if (len(authorName) < 1 || len(authorName) > MAX_AUTHOR) return { ok: false, error: "author-length" };
  if (hasLink(authorName)) return { ok: false, error: "author-link" };
  if (containsNgWord(authorName)) return { ok: false, error: "author-ng-word" };

  // ステージの説明(なくてもよい)
  const dv = validateDesc((input as { desc?: unknown }).desc);
  if (!dv.ok) return dv;
  const desc = dv.desc;

  if (input.mode !== "survive" && input.mode !== "boss" && input.mode !== "damage" && input.mode !== "sequence") return { ok: false, error: "mode" };
  const mode: Mode = input.mode;
  const durationSec = int(input.durationSec, 0, 1200);   // 0 はボス戦の「時間無制限」。連戦は、場面の合計
  let waves: Wave[] | undefined;
  if (mode === "sequence") {
    const w = validateWaves(input.waves);
    if (!w.ok) return w;
    waves = w.list;
    if (durationSec !== w.total) return { ok: false, error: "duration" };   // 場面の合計と一致していること
  } else if (input.waves !== undefined && input.waves !== null) {
    return { ok: false, error: "waves" };
  } else if (durationSec === null || !(DURATIONS[mode] as readonly number[]).includes(durationSec)) return { ok: false, error: "duration" };

  let bossHp: number | null = null;
  let bossMove: number | null = null;
  if (mode === "boss") {
    bossHp = int(input.bossHp, 100, 1000);
    if (bossHp === null || bossHp % BOSS_HP_STEP !== 0) return { ok: false, error: "boss-hp" };
  }
  if (mode === "boss" || mode === "damage") {
    const mv = int(input.bossMove, 0, BOSS_MOVE_COUNT - 1);
    if (mv === null) return { ok: false, error: "boss-move" };
    bossMove = mv;
  }

  // 自機の耐久(未指定はライフ1)。標準と同じ指定は入れない(アプリの丸め方と同じ)
  let lifeMode: LifeMode | undefined;
  let lifeCount: number | undefined;
  if (input.lifeMode !== undefined && input.lifeMode !== null) {
    if (input.lifeMode !== "lives" && input.lifeMode !== "hp") return { ok: false, error: "life-mode" };
    const [lo, hi] = input.lifeMode === "lives" ? LIVES_RANGE : HP_RANGE;
    const c = int(input.lifeCount ?? 1, lo, hi);
    if (c === null) return { ok: false, error: "life-count" };
    if (!(input.lifeMode === "lives" && c === 1)) { lifeMode = input.lifeMode; lifeCount = c; }
  } else if (input.lifeCount !== undefined && input.lifeCount !== null && input.lifeCount !== 1) {
    return { ok: false, error: "life-count" };
  }

  // ボスの段階の数(ボス戦・ダメージ勝負だけ。3 は標準なので入れない)
  const bPhases = optInt(input.phases, PHASE_COUNT_LOW, PHASE_COUNT_MAX, PHASE_COUNT_MIN);
  if (!bPhases.ok || (bPhases.v !== undefined && mode !== "boss" && mode !== "damage")) return { ok: false, error: "look" };
  const bN = bPhases.v ?? PHASE_COUNT_MIN;
  const bInfo = phaseInfoVal(input.phaseInfo, bN, mode === "boss" || mode === "damage");
  if (!bInfo.ok) return bInfo;

  let emitters: Emitter[] = [];
  if (mode === "sequence") {
    if (Array.isArray(input.emitters) && input.emitters.length > 0) return { ok: false, error: "emitter-count" };
  } else {
    const em = validateEmitters(input.emitters, { survive: mode === "survive", limit: durationSec!, boss: mode !== "survive", phases: bN });
    if (!em.ok) return em;
    emitters = em.list;
  }

  // BGM(未指定は、モードごとの標準: 生き残り=0、それ以外=1)。標準と同じ指定は入れない
  let bgm: number | undefined;
  if (input.bgm !== undefined && input.bgm !== null) {
    const b = int(input.bgm, 0, BGM_COUNT - 1);
    if (b === null) return { ok: false, error: "bgm" };
    if (b !== (mode === "survive" ? 0 : 1)) bgm = b;
  }

  // ステージの見た目(未指定・classic は標準)
  const look: { themeBullets?: Theme; themeBackground?: Theme; themeShip?: Theme } = {};
  for (const key of ["themeBullets", "themeBackground", "themeShip"] as const) {
    const v = input[key];
    if (v === undefined || v === null || v === "classic") continue;
    if (typeof v !== "string" || !(THEMES as readonly string[]).includes(v)) return { ok: false, error: "theme" };
    look[key] = v as Theme;
  }

  // 発射位置の予告を出さない設定(生き残りだけ)
  let hideMarkers: true | undefined;
  if (input.hideMarkers !== undefined && input.hideMarkers !== null && input.hideMarkers !== false) {
    if (input.hideMarkers !== true || (mode !== "survive" && mode !== "sequence")) return { ok: false, error: "markers" };
    hideMarkers = true;
  }

  // ボス戦・ダメージ勝負の警告と、ボス戦の撃破の演出(連戦は、場面ごと)
  let bossWarning: true | undefined;
  if (input.bossWarning !== undefined && input.bossWarning !== null && input.bossWarning !== false) {
    if (input.bossWarning !== true || (mode !== "boss" && mode !== "damage")) return { ok: false, error: "warning" };
    bossWarning = true;
  }
  let bossDefeat: number | undefined;
  if (input.bossDefeat !== undefined && input.bossDefeat !== null) {
    const dv = int(input.bossDefeat, 0, 4);
    if (dv === null || mode !== "boss") return { ok: false, error: "defeat" };
    if (dv !== 1) bossDefeat = dv;
  }

  const bMooks = optInt(input.mooks, 0, 2, null);
  const bBossLook = optInt(input.bossLook, 0, BOSS_LOOK_MAX, 0);
  const bSize = sizeValFor(bBossLook.ok ? bBossLook.v : undefined, input.bossSize);
  const bMookLook = optInt(input.mookLook, 0, MOOK_LOOK_MAX, 0);
  const bAwaken = optInt(input.awaken, 1, bN, null);
  const bHx = homeVal(input.bossX, 0.2, 0.8, 0.5), bHy = homeVal(input.bossY, 0.1, 0.3, 0.2);
  if (!bHx.ok || !bHy.ok || ((bHx.v !== undefined || bHy.v !== undefined) && mode !== "boss" && mode !== "damage")) return { ok: false, error: "look" };
  if (!bSize.ok || !bMooks.ok || !bBossLook.ok || !bMookLook.ok || !bAwaken.ok) return { ok: false, error: "look" };
  if (bAwaken.v !== undefined && mode !== "boss" && mode !== "damage") return { ok: false, error: "look" };
  // 専用の絵を持つボスも、1.2.0 から動き・位置・大きさを選べる(大きさの範囲は sizeValFor で検査済み)
  if ((bSize.v !== undefined || bBossLook.v !== undefined) && mode !== "boss" && mode !== "damage") return { ok: false, error: "look" };
  // 堕天使・九尾の技は、そのボスにだけ置ける
  if (wrongBossPattern(emitters, mode === "boss" || mode === "damage" ? bBossLook.v : undefined)) return { ok: false, error: "emitter-pattern" };
  if (mode === "sequence" && (bMooks.v !== undefined || bMookLook.v !== undefined)) return { ok: false, error: "look" };
  if (bMookLook.v !== undefined && input.mooks === undefined) return { ok: false, error: "look" };
  const bBreak = input.mooksBreakable;
  if (bBreak !== undefined && bBreak !== null && bBreak !== true && bBreak !== false) return { ok: false, error: "look" };
  if (bBreak === true && input.mooks === undefined) return { ok: false, error: "look" };
  const bHits = mookHitsVal(input.mookHits, bBreak === true);
  if (!bHits.ok) return { ok: false, error: "look" };
  const bClear = mooksClearVal(input.mooksClear, mode === "survive" && bBreak === true, emitters);
  if (!bClear.ok) return { ok: false, error: "look" };
  const bBody = (input as { bodyHit?: unknown }).bodyHit;
  if (bBody !== undefined && bBody !== null && bBody !== true && bBody !== false) return { ok: false, error: "look" };
  if (bBody === true && mode !== "boss" && mode !== "damage") return { ok: false, error: "look" };
  const bDragon = (mode === "boss" || mode === "damage") && isGiantLook(bBossLook.v);
  const bForms = formsVal((input as { forms?: unknown }).forms, bN, bDragon);
  if (!bForms.ok || (bDragon && bAwaken.v !== undefined)) return { ok: false, error: "look" };
  const bCut = (input as { noCutIn?: unknown }).noCutIn;
  if (bCut !== undefined && bCut !== null && bCut !== true && bCut !== false) return { ok: false, error: "look" };
  const bPm = phaseMovesVal((input as { pm?: unknown }).pm, bN, mode === "boss" || mode === "damage", bossMove ?? 0);
  if (!bPm.ok) return { ok: false, error: "look" };
  const isB = mode === "boss" || mode === "damage";
  const bHomes = phaseHomesVal((input as { hx?: unknown }).hx, (input as { hy?: unknown }).hy, bN, isB, bHx.v, bHy.v);
  const bBmo = optInt((input as { bmo?: unknown }).bmo, 1, ENEMY_MOTION_MAX, null), bMmo = optInt((input as { mmo?: unknown }).mmo, 1, ENEMY_MOTION_MAX, null);
  if (!bHomes.ok || !bBmo.ok || !bMmo.ok || (bBmo.v !== undefined && !isB) || (bMmo.v !== undefined && bMooks.v === undefined)) return { ok: false, error: "look" };
  const bPd = phaseHoldsVal((input as { pd?: unknown }).pd, bN, mode === "boss");
  if (!bPd.ok) return { ok: false, error: "look" };
  const bKb = keepVal((input as { kb?: unknown }).kb, mode === "boss" || mode === "damage");
  if (!bKb.ok) return { ok: false, error: "look" };
  const bTalk = talkVal((input as { talk?: unknown }).talk, mode === "boss" || mode === "damage");
  if (!bTalk.ok) return bTalk;
  // やられる直前のせりふは、ボス戦だけ(ダメージ勝負はボスを倒さない)
  const bDtalk = talkVal((input as { dtalk?: unknown }).dtalk, mode === "boss");
  if (!bDtalk.ok) return bDtalk;
  // 遊べるアプリの版: 体当たり(1.2.1〜)は 3、新しいボスなど(1.2.0〜)は 2
  // 2つの段階で撃つ発射台(1.2.1〜)も 3
  // 狙い方・4〜5段階・1UP(1.3.0〜)は 4(1.2.1 は 3 まで遊べるので、それより上にする)
  const allEms = [...emitters, ...(waves ?? []).flatMap((w) => w.emitters)];
  const multiPhase = allEms.some((m) => m.ph > 3 && m.ph < 100 && phasesOf(m.ph).every((x) => x <= 3));
  const uses130 = allEms.some((m) => m.aim !== undefined || phasesOf(m.ph).some((x) => x > 3)) || bPhases.v !== undefined
    || (waves ?? []).some((w) => w.phases !== undefined || w.oneUp !== undefined);
  // 竜王(1.4.0〜)は 5
  const usesDragon = bBossLook.v === DRAGON_LOOK || (waves ?? []).some((w) => w.bossLook === DRAGON_LOOK);
  // 発射台を9個以上(1.4.1〜)使うものは 6(1.4.0 までは9個目から捨てるので、同じに動かない)
  const manyEmitters = emitters.length > LEGACY_MAX_EMITTERS || (waves ?? []).some((w) => w.emitters.length > LEGACY_MAX_EMITTERS);
  // 弾幕パック3・段階なし/2段階のボス・左右からの弾の高さ(1.4.2〜)は 7(古い版は知らないパターンを読めない・3段階になる・高さが標準になる)
  const uses142 = allEms.some((m) => isPack3Pattern(m.t) || m.yr !== undefined)
    || (bPhases.v !== undefined && bPhases.v < PHASE_COUNT_MIN) || (waves ?? []).some((w) => w.phases !== undefined && w.phases !== null && w.phases < PHASE_COUNT_MIN);
  // 黒っぽい暗い色の弾(1.4.3〜)は 8(色の番号は乱数の種に入る。古い版は 4 に丸めるので、弾の動きが変わる)
  const usesDark = allEms.some((m) => m.k === DARK_COLOR);
  // サンタ娘(1.5.0〜)は 9(古い版は、この番号のボスを知らない。8 は 1.4.3 の暗い色で使ったので、その次)
  const usesSanta = bBossLook.v === SANTA_LOOK || (waves ?? []).some((w) => w.bossLook === SANTA_LOOK);
  // 弾の大きさ・白い弾・画面の外でも消さない・発射位置のずれ・段階ごとの動き(1.5.1〜)は 10(古い版は読み飛ばして、違う動きになる)
  const uses151 = allEms.some((m) => m.sz !== undefined || m.om !== undefined || m.jr !== undefined || m.k === WHITE_COLOR)
    || bPm.v !== undefined || (waves ?? []).some((w) => w.pm !== undefined);
  // 耐久の段階・8色目と9色目の弾・光線の予告と照射の秒数(1.5.2〜)は 11
  const uses152 = allEms.some((m) => m.k > WHITE_COLOR || m.bc !== undefined || m.bf !== undefined) || bPd.v !== undefined || (waves ?? []).some((w) => w.pd !== undefined);
  // 逆再生・発射台の動き・1 より遅い弾(1.5.4〜)は 12(古い版は読み飛ばす・遅い弾を作れない)
  const uses154 = allEms.some((m) => m.rv !== undefined || m.mv !== undefined || m.v < SPEED_LEGACY_MIN);
  // 動かない(キャラクターのボスもゆれない。1.5.6〜)は 13(古い版は 10 に丸めて、横に動いてしまう)
  const usesStill = bossMove === BOSS_MOVE_STILL || (bPm.v ?? []).includes(BOSS_MOVE_STILL)
    || (waves ?? []).some((w) => w.bossMove === BOSS_MOVE_STILL || (w.pm ?? []).includes(BOSS_MOVE_STILL));
  // 撃つ・止める・下でもはね返る・回復の弾・大きさの変化・ボスが自機を追う・最初から覚醒・弾を消さない・50 で割り切れない HP(1.6.0〜)は 14
  const uses160 = allEms.some((m) => isPack4Pattern(m.t) || m.bn !== undefined || m.bb !== undefined || m.hl !== undefined || m.gz !== undefined)
    || bossMove === BOSS_MOVE_CHASE_V || (bPm.v ?? []).includes(BOSS_MOVE_CHASE_V) || bAwaken.v === 1 || bKb.v === true || (bossHp !== null && bossHp % LEGACY_BOSS_HP_STEP !== 0)
    || (waves ?? []).some((w) => w.bossMove === BOSS_MOVE_CHASE_V || (w.pm ?? []).includes(BOSS_MOVE_CHASE_V) || w.awaken === 1 || w.kb === true || (w.bossHp !== null && w.bossHp % LEGACY_BOSS_HP_STEP !== 0));
  // 発射台の動きの向き・動き始めの位置・螺旋・はじける数・曲がり具合・円の広さ・衛星がついていく・画面の下のほうの発射台・37発以上(1.6.3〜)は 15
  const uses163 = allEms.some((m) => m.mr !== undefined || m.ma !== undefined || m.mv === MOVE_SPIRAL || m.bk !== undefined || m.cv !== undefined || m.ow !== undefined || m.fo !== undefined
    || m.y > LEGACY_EMITTER_MAX_Y + 1e-9 || m.c > LEGACY_EMITTER_MAX_COUNT)
    || emitters.length > LEGACY_MAX_EMITTERS_162 || (waves ?? []).some((w) => w.emitters.length > LEGACY_MAX_EMITTERS_162);
  // 段階ごとのボスの位置・ボス戦の撃ち始め・首ふり扇の向き・上の端の反射・光線の太さ・弾に載る発射台・弾幕パック5(1.7.0〜)は 16
  const uses170 = allEms.some((m) => isPack5Pattern(m.t) || m.bs !== undefined || m.ub !== undefined || m.bw !== undefined || m.cr !== undefined || (m.t === "sweep" && (m.a ?? 0) !== 0))
    || bHomes.v !== undefined || (waves ?? []).some((w) => w.hx !== undefined);
  // 羊王(1.8.0〜)は 17(古い版は、この番号のボスも技も知らない)
  const usesSheep = bBossLook.v === SHEEP_LOOK || (waves ?? []).some((w) => w.bossLook === SHEEP_LOOK);
  const needs = usesSheep ? 17 : uses170 ? 16 : uses163 ? 15 : uses160 ? 14 : usesStill ? 13 : uses154 ? 12 : uses152 ? 11 : uses151 ? 10 : usesSanta ? 9 : usesDark ? 8 : uses142 ? 7 : manyEmitters ? 6 : usesDragon ? 5 : uses130 ? 4 : bBody === true || multiPhase || (waves ?? []).some((w) => w.bodyHit === true) ? 3
    : contentLevelOf(bBossLook.v, waves, bSize.v, { bossMove, bossX: bHx.v, bossY: bHy.v, ...(input.mooksBreakable === true && bMooks.v !== undefined ? { mooksBreakable: true as const } : {}) });
  // 自機の絵の ID(形だけ確かめる)
  const skinRaw = (input as { shipSkin?: unknown }).shipSkin;
  if (skinRaw !== undefined && skinRaw !== null && (typeof skinRaw !== "string" || !/^[a-z0-9_]{1,40}$/.test(skinRaw))) return { ok: false, error: "look" };
  const shipSkin = typeof skinRaw === "string" ? skinRaw : undefined;

  let shot: "spread" | "heavy" | undefined;
  if (input.shot !== undefined && input.shot !== null && input.shot !== "standard") {
    if (input.shot !== "spread" && input.shot !== "heavy") return { ok: false, error: "shot" };
    shot = input.shot;
  }

  // 毎日のごほうびの演出(0〜364。5個ごとに 軌跡・火花・オーラ・爆発・称号 と種類が回る。称号と同じ種類の重複は不正)
  let rewardFx: number[] | undefined;
  if (input.rewardFx !== undefined && input.rewardFx !== null) {
    if (!Array.isArray(input.rewardFx) || input.rewardFx.length > REWARD_FX_KINDS) return { ok: false, error: "reward-fx" };
    const byKind = new Map<number, number>();
    for (const raw of input.rewardFx) {
      const r = int(raw, 0, REWARD_TOTAL - 1);
      if (r === null || r % REWARD_KIND_COUNT >= REWARD_FX_KINDS || byKind.has(r % REWARD_KIND_COUNT)) return { ok: false, error: "reward-fx" };
      byKind.set(r % REWARD_KIND_COUNT, r);
    }
    if (byKind.size > 0) rewardFx = [...byKind.entries()].sort((a, b) => a[0] - b[0]).map((e) => e[1]);
  }

  // 一覧のプレビュー(見た目だけ)。開始秒は長さの30%まで(切り捨て)。「見せない」と開始秒は、同時に指定できない
  let previewStart: number | undefined;
  let noPreview: true | undefined;
  if (input.noPreview !== undefined && input.noPreview !== null && input.noPreview !== false) {
    if (input.noPreview !== true) return { ok: false, error: "preview" };
    noPreview = true;
  }
  if (input.previewStart !== undefined && input.previewStart !== null) {
    const maxStart = Math.floor(durationSec! * 0.3);
    const ps = int(input.previewStart, 0, maxStart);
    if (ps === null || noPreview) return { ok: false, error: "preview" };
    if (ps > 0) previewStart = ps;
  }

  // 「URLを知っている人だけ」の投稿(unlisted)は、クリア記録がなくてもよい。一覧には載らない
  const replay = input.unlisted === true ? null : input.clearReplay;
  if (replay !== null && (typeof replay !== "string" || replay.length < 8 || replay.length > MAX_REPLAY_CHARS || !/^[A-Za-z0-9+/]+={0,2}$/.test(replay))) {
    return { ok: false, error: "replay" };
  }

  return {
    ok: true,
    clearReplay: replay,
    stage: { name, authorName, mode, durationSec, bossHp, bossMove, emitters, formatVersion: 1, ...(needs > 1 ? { needs } : {}), ...(lifeMode ? { lifeMode, lifeCount } : {}), ...(bgm !== undefined ? { bgm } : {}), ...look, ...(shipSkin ? { shipSkin } : {}), ...(hideMarkers ? { hideMarkers } : {}), ...(waves ? { waves } : {}), ...(bossWarning ? { bossWarning } : {}), ...(bossDefeat !== undefined ? { bossDefeat } : {}),
      ...(bSize.v !== undefined ? { bossSize: bSize.v } : {}), ...(bMooks.v !== undefined ? { mooks: bMooks.v } : {}), ...(input.mooksBreakable === true && bMooks.v !== undefined ? { mooksBreakable: true as const, ...(bHits.v !== undefined ? { mookHits: bHits.v } : {}), ...(bClear.v ? { mooksClear: true as const } : {}) } : {}),
      ...(bBossLook.v !== undefined ? { bossLook: bBossLook.v } : {}), ...(bMookLook.v !== undefined ? { mookLook: bMookLook.v } : {}),
      ...(bAwaken.v !== undefined ? { awaken: bAwaken.v } : {}),
      ...(bHx.v !== undefined ? { bossX: bHx.v } : {}), ...(bHy.v !== undefined ? { bossY: bHy.v } : {}),
      ...(shot ? { shot } : {}), ...(rewardFx ? { rewardFx } : {}),
      ...(previewStart !== undefined ? { previewStart } : {}), ...(noPreview ? { noPreview } : {}),
      ...(bBody === true ? { bodyHit: true as const } : {}), ...(desc ? { desc } : {}),
      ...(bPhases.v !== undefined ? { phases: bPhases.v } : {}), ...(bInfo.v ? { phaseInfo: bInfo.v } : {}),
      ...(bForms.v ? { forms: bForms.v } : {}), ...(bDragon && bCut === true ? { noCutIn: true as const } : {}), ...(bPm.v ? { pm: bPm.v } : {}), ...(bPd.v ? { pd: bPd.v } : {}), ...(bHomes.v ?? {}), ...(bBmo.v !== undefined ? { bmo: bBmo.v } : {}), ...(bMmo.v !== undefined ? { mmo: bMmo.v } : {}),
      ...(bKb.v ? { kb: true as const } : {}), ...(bTalk.v ? { talk: bTalk.v } : {}), ...(bDtalk.v ? { dtalk: bDtalk.v } : {}) },
  };
}

/**
 * ランキングとコメントに出す名前(投稿者名)の検査。未指定・空は「匿名で出す」ので undefined。
 * 長さ(1〜12文字)とNGワード・URL を検査する。不正なら ok: false
 */
export function validateDisplayName(raw: unknown): { ok: true; name: string | undefined } | { ok: false } {
  if (raw === undefined || raw === null) return { ok: true, name: undefined };
  if (typeof raw !== "string") return { ok: false };
  const name = raw.replace(/\s+/g, " ").trim();
  if (name === "") return { ok: true, name: undefined };
  if (len(name) > MAX_AUTHOR || containsNgWord(name) || hasLink(name)) return { ok: false };
  return { ok: true, name };
}

export const REPORT_REASONS = ["inappropriate_name", "impossible", "other"] as const;
export type ReportReason = (typeof REPORT_REASONS)[number];


export const MAX_COMMENT = 80;
export type CommentCheck = { ok: true; text: string } | { ok: false; error: string };

/** コメントの行数の上限(改行は 1.3.0 から) */
export const MAX_COMMENT_LINES = 5;

/**
 * 改行を残して整える。行ごとに空白を1つにまとめて前後を除き、空行は続けて1つまで、最初と最後の空行は消す。
 * 行数が maxLines を超えたら null
 */
export function normalizeMultiline(raw: unknown, maxLines: number): string | null {
  if (typeof raw !== "string") return "";
  const kept: string[] = [];
  for (const line of raw.replace(/\r\n?/g, "\n").split("\n").map((l) => l.replace(/\s+/g, " ").trim())) {
    if (line === "" && (kept.length === 0 || kept[kept.length - 1] === "")) continue;
    kept.push(line);
  }
  while (kept.length > 0 && kept[kept.length - 1] === "") kept.pop();
  return kept.length > maxLines ? null : kept.join("\n");
}

// www. は、後ろに「名前.英字」が続くときだけ(「草www…」「ｗｗｗ．２回目」「www.Nice」のような笑いの表現を、URL と間違えないように。
// 「www.example.com」「www.example.xyz」は URL とみなす)
const LINK_RE = /https?:|www\.[a-z0-9-]+\.[a-z]|[a-z0-9-]+\.(com|net|org|jp|io|co|me|ly|gg|xyz)\b|\/\//i;
/**
 * URL が書かれているか。全角の点(．)・小さな点(․)・全角の英字・見えない文字を挟んだ書き方も、そろえてから調べる。
 * 改行をまたいで書いたもの(example\n.com)も見る
 */
export function hasLink(text: string): boolean {
  // 「…」「‥」は NFKC で「...」「..」になり、点に見えてしまうので、先に別の記号にしておく
  const t = stripInvisible(text.replace(/[\u2026\u2025]/g, "・").normalize("NFKC"));
  return LINK_RE.test(t) || LINK_RE.test(t.replace(/\n/g, ""));
}
/** NGワード(改行をまたいで書いたものも見る) */
const hasNg = (text: string) => containsNgWord(text) || containsNgWord(text.replace(/\n/g, ""));

/** コメントの検証。前後の空白を除き、1〜80文字・5行まで、NGワードとURLは拒否する */
export function validateComment(raw: unknown): CommentCheck {
  const text = normalizeMultiline(raw, MAX_COMMENT_LINES);
  if (text === null) return { ok: false, error: "comment-length" };
  if (len(text) < 1 || len(text) > MAX_COMMENT) return { ok: false, error: "comment-length" };
  if (hasLink(text)) return { ok: false, error: "comment-link" };
  if (hasNg(text)) return { ok: false, error: "comment-ng-word" };
  return { ok: true, text };
}

/** ステージの説明(1.3.0 から。なくてもよい)の長さと行数 */
export const MAX_DESC = 200;
export const MAX_DESC_LINES = 10;
/** ステージの説明の検証。空は「なし」(undefined)。200文字・10行まで、NGワードとURLは拒否する */
export function validateDesc(raw: unknown): { ok: true; desc: string | undefined } | { ok: false; error: string } {
  if (raw === undefined || raw === null) return { ok: true, desc: undefined };
  if (typeof raw !== "string") return { ok: false, error: "desc-length" };
  const text = normalizeMultiline(raw, MAX_DESC_LINES);
  if (text === null || len(text) > MAX_DESC) return { ok: false, error: "desc-length" };
  if (text === "") return { ok: true, desc: undefined };
  if (hasLink(text)) return { ok: false, error: "desc-link" };
  if (hasNg(text)) return { ok: false, error: "desc-ng-word" };
  return { ok: true, desc: text };
}
