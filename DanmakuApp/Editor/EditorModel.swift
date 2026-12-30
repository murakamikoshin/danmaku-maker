import FirebaseAuth
import SwiftUI
import DanmakuCore

extension Emitter {
    /// パターンごとの初期値（試作の DEF と同じ）
    static func make(_ t: Pattern, end: Double) -> Emitter {
        switch t {
        case .ring: return Emitter(t: t, e: end, i: 1, c: 16, v: 2, r: 6)
        case .spiral: return Emitter(t: t, e: end, i: 0.1, c: 3, v: 2, r: 11)
        case .aim: return Emitter(t: t, e: end, i: 0.8, c: 5, v: 3, r: 40)
        case .rain: return Emitter(t: t, y: 0, e: end, i: 0.25, c: 2, v: 2, r: 0)
        case .sweep: return Emitter(t: t, e: end, i: 0.15, c: 5, v: 2.5, r: 60)
        case .sideL, .sideR: return Emitter(t: t, e: end, i: 0.5, c: 2, v: 2.5, r: 10)
        case .corner: return Emitter(t: t, e: end, i: 1.2, c: 3, v: 2.5, r: 30)
        case .homing: return Emitter(t: t, e: end, i: 1.6, c: 2, v: 1.6, r: 45)
        case .flower: return Emitter(t: t, e: end, i: 0.9, c: 30, v: 2, r: 6)
        case .star: return Emitter(t: t, e: end, i: 0.9, c: 30, v: 2, r: 6)
        case .heart: return Emitter(t: t, e: end, i: 1.0, c: 36, v: 2, r: 0)
        case .beam: return Emitter(t: t, e: end, i: 0.9, c: 8, v: 2, r: 0)
        case .cross: return Emitter(t: t, e: end, i: 0.4, c: 8, v: 1.8, r: 8)
        case .accel: return Emitter(t: t, e: end, i: 0.8, c: 5, v: 2.2, r: 50)
        case .bounce: return Emitter(t: t, e: end, i: 0.7, c: 4, v: 2.4, r: 40)
        case .stopgo: return Emitter(t: t, e: end, i: 1.0, c: 5, v: 2.4, r: 60)
        case .split: return Emitter(t: t, e: end, i: 1.1, c: 3, v: 2.4, r: 50)
        case .timed: return Emitter(t: t, e: end, i: 1.6, c: 16, v: 2.0, r: 8)
        case .angelTwin: return Emitter(t: t, e: end, i: 0.1, c: 4, v: 2.3, r: 10)
        case .angelFeather: return Emitter(t: t, e: end, i: 0.5, c: 7, v: 3.8, r: 0)
        case .angelHalo: return Emitter(t: t, e: end, i: 2.0, c: 22, v: 4.2, r: 0)
        case .angelCross: return Emitter(t: t, e: end, i: 2.0, c: 1, v: 2.0, r: 0)
        case .angelParadise: return Emitter(t: t, e: end, i: 1.2, c: 23, v: 1.05, r: 29)
        case .puniPoyon: return Emitter(t: t, e: end, i: 0.05, c: 1, v: 1.0, r: 0)
        case .puniShower: return Emitter(t: t, e: end, i: 0.05, c: 3, v: 1.2, r: 0)
        case .puniKorokoro: return Emitter(t: t, e: end, i: 0.05, c: 2, v: 2.0, r: 0)
        case .puniPurupuru: return Emitter(t: t, e: end, i: 0.05, c: 8, v: 1.0, r: 0)
        case .puniOsusowake: return Emitter(t: t, e: end, i: 0.05, c: 1, v: 1.0, r: 0)
        case .hireSukui: return Emitter(t: t, e: end, i: 0.65, c: 8, v: 2.0, r: 0)
        case .hireYoyo: return Emitter(t: t, e: end, i: 1.2, c: 6, v: 2.2, r: 0)
        case .hireHanabi: return Emitter(t: t, e: end, i: 0.6, c: 1, v: 4.0, r: 0)
        case .hireRipple: return Emitter(t: t, e: end, i: 0.5, c: 14, v: 1.5, r: 0)
        case .hireKaiyu: return Emitter(t: t, e: end, i: 3.2, c: 20, v: 1.0, r: 0)
        // ノエルの技(1.5.0)
        case .santaGift: return Emitter(t: t, e: end, i: 1.6, c: 3, v: 1.3, r: 0)
        case .santaBell: return Emitter(t: t, e: end, i: 0.73, c: 16, v: 1.6, r: 0)
        case .santaCane: return Emitter(t: t, e: end, i: 0.12, c: 4, v: 2.4, r: 0)
        case .santaTree: return Emitter(t: t, e: end, i: 3.4, c: 7, v: 1.5, r: 0)
        case .santaDelivery: return Emitter(t: t, e: end, i: 1.33, c: 4, v: 4.0, r: 0)
        // 竜王の自由な技(1.4.0)
        case .dragonWings: return Emitter(t: t, e: end, i: 1.6, c: 6, v: 2.2, r: 0)
        case .dragonGeyser: return Emitter(t: t, e: end, i: 2.4, c: 4, v: 3.0, r: 0)
        case .dragonClaw: return Emitter(t: t, e: end, i: 2.6, c: 9, v: 2.4, r: 0)
        case .dragonTwister: return Emitter(t: t, e: end, i: 0.35, c: 5, v: 1.8, r: 0)
        case .dragonJaws: return Emitter(t: t, e: end, i: 3.0, c: 9, v: 1.6, r: 0)
        case .mechLockOn: return Emitter(t: t, e: end, i: 2.0, c: 2, v: 2.6, r: 0)
        case .mechMissiles: return Emitter(t: t, e: end, i: 2.0, c: 12, v: 3.0, r: 0)
        case .mechGatling: return Emitter(t: t, e: end, i: 0.05, c: 2, v: 3.4, r: 0)
        case .mechGrid: return Emitter(t: t, e: end, i: 0.4, c: 6, v: 2.4, r: 0)
        case .mechOverload: return Emitter(t: t, e: end, i: 0.3, c: 24, v: 1.2, r: 0)
        case .witchAbyss: return Emitter(t: t, e: end, i: 0.15, c: 7, v: 1.8, r: 0)
        case .witchBubbles: return Emitter(t: t, e: end, i: 0.75, c: 4, v: 1.2, r: 0)
        case .witchTentacles: return Emitter(t: t, e: end, i: 0.05, c: 8, v: 2.0, r: 0)
        case .witchMaelstrom: return Emitter(t: t, e: end, i: 0.05, c: 5, v: 1.9, r: 0)
        case .witchInk: return Emitter(t: t, e: end, i: 0.85, c: 3, v: 1.0, r: 0)
        case .reaperScythe: return Emitter(t: t, e: end, i: 2.5, c: 28, v: 1.0, r: 0)
        case .reaperSouls: return Emitter(t: t, e: end, i: 3.5, c: 10, v: 1.4, r: 0)
        case .reaperChains: return Emitter(t: t, e: end, i: 1.15, c: 3, v: 4.0, r: 0)
        case .reaperDeadline: return Emitter(t: t, e: end, i: 1.15, c: 14, v: 1.0, r: 56)
        case .reaperRiver: return Emitter(t: t, e: end, i: 0.15, c: 5, v: 2.4, r: 0)
        case .iceCage: return Emitter(t: t, e: end, i: 0.85, c: 6, v: 2.0, r: 0)
        case .iceIcicles: return Emitter(t: t, e: end, i: 0.85, c: 6, v: 1.0, r: 0)
        case .iceBlizzard: return Emitter(t: t, e: end, i: 0.05, c: 8, v: 1.6, r: 0)
        case .iceFreeze: return Emitter(t: t, e: end, i: 0.5, c: 20, v: 2.5, r: 0)
        case .iceMirror: return Emitter(t: t, e: end, i: 0.35, c: 5, v: 3.0, r: 0)
        case .kitsuneLanterns: return Emitter(t: t, e: end, i: 0.1, c: 9, v: 3.2, r: 0)
        case .kitsuneBarrier: return Emitter(t: t, e: end, i: 0.65, c: 12, v: 2.0, r: 0)
        case .kitsuneSunshower: return Emitter(t: t, e: end, i: 0.05, c: 8, v: 2.2, r: 0)
        case .kitsuneTorii: return Emitter(t: t, e: end, i: 0.45, c: 22, v: 1.4, r: 60)
        case .kitsuneDance: return Emitter(t: t, e: end, i: 0.05, c: 9, v: 2.2, r: 0)
        case .dragonBreath, .dragonRaid, .dragonGale, .dragonInhale, .dragonGlide, .dragonRoar, .dragonQuake, .dragonTail, .dragonRampage, .dragonEnd:
            // 竜王の技は 1 つずつ(ほかの技の途中なら待つ)。間隔は「次に出せるまでの最短の時間」。技が交互に出るよう、長めにしておく
            return Emitter(t: t, e: end, i: 5.0, c: 1, v: 1.0, r: 0)
        case .sheepCount, .sheepDoze, .sheepFlip, .sheepClouds, .sheepOmen, .sheepKuji, .sheepMochi, .sheepKoma, .sheepRoll, .sheepDawn:
            // 羊王の技も、竜王と同じく 1 つずつ
            return Emitter(t: t, e: end, i: 5.0, c: 1, v: 1.0, r: 0)
        default:
            // 広告で解放するパターン: 表の初期値
            let d = t.tableDefaults ?? (i: 1.0, c: 8, v: 2.0, r: 0)
            return Emitter(t: t, e: end, i: d.i, c: d.c, v: d.v, r: d.r)
        }
    }

    /// 「初期値に戻す」: パターン・位置・タイミング・段階・撃つ場所は残して、弾の設定(間隔・数・速さ・角度・向き・色・形・狙い方・反転・高さ)を初期値に戻す
    mutating func resetSettings() {
        let old = self
        defer { keepLocked(old, samePattern: true) }
        let d = Emitter.make(t, end: e)
        i = d.i; c = d.c; v = d.v; r = d.r
        a = 0; k = 0; sh = nil; aim = nil; mir = nil; yr = nil
        sz = nil; om = nil; jr = nil; bc = nil; bf = nil; rv = nil
        bk = nil; cv = nil; ow = nil; fo = nil
        ub = nil; bw = nil; fx = nil
    }

    // MARK: 編集のロック(1.7.0)
    static let lockAll = "all"
    var isLocked: Bool { lk?.contains(Emitter.lockAll) == true }
    func isLocked(_ key: String) -> Bool { lk?.contains(key) == true }
    mutating func toggleLock(_ key: String) {
        var l = lk ?? []
        if let i = l.firstIndex(of: key) { l.remove(at: i) } else { l.append(key) }
        lk = l.isEmpty ? nil : l
    }
    /// ロックした項目は、パターンを変えても・初期値に戻しても、そのまま残す(新しいパターンで使わない項目は除く)
    private mutating func keepLocked(_ old: Emitter, samePattern: Bool) {
        if old.isLocked("i") { i = old.i }
        if old.isLocked("c") { c = old.c }
        if old.isLocked("v") { v = old.v }
        if old.isLocked("a"), canRotate { a = old.a }
        if old.isLocked("k") { k = old.k }
        if old.isLocked("sh") { sh = old.sh }
        if old.isLocked("sz"), !t.isGiantMove { sz = old.sz }
        if old.isLocked("fx") { fx = old.fx }
        if samePattern {
            if old.isLocked("aim") { aim = old.aim }
            if old.isLocked("r") { r = old.r }
            if old.isLocked("beam") { bc = old.bc; bf = old.bf; bw = old.bw }
        }
    }

    /// パターンを変えたとき、位置・タイミング・色は残して、弾の設定だけ初期値に戻す
    mutating func changePattern(to p: Pattern) {
        let old = self
        defer { keepLocked(old, samePattern: false) }
        let d = Emitter.make(p, end: e)
        t = p; i = d.i; c = d.c; v = d.v; r = d.r
        if p != .custom { path = nil }
        if !canRotate { a = 0 }
        if p != .sideL && p != .sideR { yr = nil }
        // 位置を使わないパターンは、発射位置をずらせない。竜王の大技は、弾の設定を使わない
        if Emitter.positionless.contains(p) { jr = nil; mv = nil; mw = nil; mt = nil }
        if p.isGiantMove { sz = nil; om = nil; jr = nil; rv = nil; mv = nil; mw = nil; mt = nil }
        if !Emitter.beamPatterns.contains(p) { bc = nil; bf = nil }   // 光線を撃たないパターンでは使わない
        // 1.6.3: はじける数・曲がり具合・円の広さ・衛星がついていくは、効くパターンでだけ残す。動きを外したら向き・始まりの位置も外す
        if !Emitter.burstPatterns.contains(p) { bk = nil }
        if !Emitter.curvePatterns.contains(p) { cv = nil }
        if !Emitter.ringPatterns.contains(p) { ow = nil }
        if p != .orbit { fo = nil }
        // 1.7.0: 上ではね返る・光線の太さ・弾に乗せるは、効くパターンでだけ残す
        if !Emitter.bouncePatterns.contains(p) { bb = nil; ub = nil }
        if !Emitter.beamPatterns.contains(p) { bw = nil }
        if !Emitter.canRide(p) { cr = nil }
        if p.isGiantMove { fx = nil }
        if mv == nil || mv == EmitterMove.chase.rawValue { mr = nil; ma = nil }
        // 狙い方が効かないパターンでは外す(雨のように、ランダムだけ効くものは固定を外す)
        switch aimSupport {
        case .none: aim = nil
        case .randomOnly: if aim == 1 { aim = nil }
        case .full: break
        }
    }
}

/// 連戦の1つの場面(編集中の形)
struct DraftWave: Codable, Equatable, Identifiable {
    var id = UUID()
    var kind: WaveKind
    var duration: Int
    var bossHp = 400
    var bossMove = 1
    var warning = true
    var defeat = DefeatEffect.standard.rawValue
    /// ボスの大きさ(0=小 1=中 2=大)と見た目、雑魚の姿の大きさ(nil は出さない)と見た目。なければ標準
    var bossSize: Int?
    var bossLook: Int?
    var mooks: Int?
    var mookLook: Int?
    /// 雑魚を倒せるか(nil・false は倒せない)
    var mooksBreakable: Bool?
    /// 倒せる雑魚を倒すのに当てる回数(nil は標準の 20)
    var mookHits: Int?
    /// 雑魚を全部倒したら次の場面へ(耐える場面だけ)
    var mooksClear: Bool?
    /// ボスの体に触れるとダメージ(ボスの場面だけ。nil・false は当たらない)
    var bodyHit: Bool?
    /// ボスの位置(動きの中心。画面に対する割合。nil は標準)
    var bossX: Double? { didSet { EditorPhaseHomes.followX(&hx, hy, old: oldValue, new: bossX, baseY: bossY) } }
    var bossY: Double? { didSet { EditorPhaseHomes.followY(hx, &hy, old: oldValue, new: bossY, baseX: bossX) } }
    /// 覚醒する段階(2〜段階の数)。nil は覚醒しない
    var awaken: Int?
    /// ボスの段階の数(4・5。nil は3段階)と、段階ごとの名前・必殺技(見た目だけ)
    var phases: Int?
    var phaseInfo: [PhaseInfo]?
    /// 竜王だけ: 段階ごとの姿(0 通常・1 蒼炎・2 紫電・3 白金)。nil はすべて通常
    var forms: [Int]?
    /// 竜王だけ: 姿が変わるときのカットインを出さない(true だけ入れる)
    var noCutIn: Bool?
    /// このボスを倒したときの1UP(1 = 拾う、2 = 自動。nil は出さない。最後の場面では使わない)
    var oneUp: Int?
    /// 段階ごとのボスの動き(1.5.1。段階1は bossMove)。nil は全部 bossMove
    var pm: [Int]?
    /// 耐久の段階(1.5.2)の秒数(段階1から。0 はふつう)。nil は全部ふつう
    var pd: [Int]?
    /// 段階が変わっても、弾を消さない(1.6.0。ボスの場面だけ)
    var kb: Bool?
    /// ボスが出る前の会話(1.6.0。ボスの場面だけ)
    var talk: [TalkLine]?
    /// やられる直前のせりふ(1.6.0。ボスの場面だけ)
    var dtalk: [TalkLine]?
    /// 段階ごとのボスの位置(1.7.0。段階1は bossX / bossY)。nil は全部同じ位置
    var hx: [Double]?
    var hy: [Double]?
    /// ボス・雑魚の、絵だけの動き(1.7.0。EnemyMotion の番号。nil は動かない)
    var bmo: Int?
    var mmo: Int?
    var emitters: [Emitter]

    init(kind: WaveKind) {
        self.kind = kind
        duration = kind == .boss ? 60 : 20
        warning = kind == .boss
        emitters = [Emitter.make(kind == .boss ? .ring : .swirl, end: Double(kind == .boss ? 60 : 20))]
    }

    var wave: Wave {
        var w = Wave(kind: kind, durationSec: duration, bossHp: kind == .boss ? bossHp : nil, bossMove: kind == .boss ? bossMove : nil,
             emitters: kind == .boss ? Emitter.withoutLocks(Emitter.withoutHiddenStart(emitters)) : Emitter.withoutLocks(emitters), warning: kind == .boss && warning ? true : nil, defeat: kind == .boss ? defeat : nil,
             bossSize: bossSize, mooks: mooks, bossLook: bossLook, mookLook: mookLook, awaken: kind == .boss ? awaken : nil,
             bossX: kind == .boss ? bossX : nil, bossY: kind == .boss ? bossY : nil)
        w.mooksBreakable = mooksBreakable == true ? true : nil
        w.mookHits = mooksBreakable == true ? mookHits : nil
        w.mooksClear = (kind == .survive && mooksBreakable == true && mooksClear == true) ? true : nil
        w.bodyHit = (kind == .boss && bodyHit == true) ? true : nil
        w.phases = kind == .boss ? phases : nil
        w.phaseInfo = kind == .boss ? phaseInfo : nil
        w.forms = kind == .boss ? forms : nil
        w.noCutIn = (kind == .boss && noCutIn == true) ? true : nil
        w.oneUp = kind == .boss ? oneUp : nil
        w.pm = kind == .boss ? EditorPhaseMoves.fixed(pm, base: bossMove) : nil
        w.pd = kind == .boss ? pd : nil
        w.kb = kind == .boss && kb == true ? true : nil
        w.talk = kind == .boss ? talk : nil
        w.dtalk = kind == .boss ? dtalk : nil
        if kind == .boss, let h = EditorPhaseHomes.fixed(hx, hy, baseX: bossX, baseY: bossY, count: phases ?? 3) { w.hx = h.x; w.hy = h.y }
        w.bmo = kind == .boss ? bmo : nil
        w.mmo = mooks != nil ? mmo : nil
        return w
    }

    /// ボスの段階の数を変える。覚醒の段階と、発射台の撃つ段階も、新しい数に収める(段階を減らしたとき、気づかないうちに覚醒が消えないように)
    mutating func setPhaseCount(_ n: Int) {
        phases = n == 3 ? nil : n
        if let a = awaken, a > n { awaken = n >= 2 ? n : nil }
        emitters = emitters.map { var e = $0; e.ph = Emitter.sanitizedPhase(e.ph, count: n); return e }
    }

    var durations: [Int] { kind == .boss ? Wave.bossDurations : Wave.surviveDurations }

    mutating func setKind(_ k: WaveKind) {
        guard k != kind else { return }
        kind = k
        if !durations.contains(duration) { duration = k == .boss ? 60 : 20 }
        warning = k == .boss
        for i in emitters.indices where k == .survive { emitters[i].ph = 0; emitters[i].p = 0 }
    }

    /// 時間を変えたとき、「最後まで」の発射台は新しい終わりに追従する
    mutating func setDuration(_ n: Int) {
        let old = Double(duration)
        for i in emitters.indices where emitters[i].e >= old { emitters[i].e = Double(n) }
        duration = n
    }
}

struct Draft: Codable, Equatable {
    var name = ""
    var authorName = ""
    var mode: Mode = .survive
    var duration = 20
    var bossHp = 400
    var bossMove = 1
    /// 自機の耐久。標準はライフ1(1回当たったら終わり)
    var lifeMode: LifeMode = .lives
    var lifeCount = 1
    /// 選んだ BGM の番号(nil はモードごとの標準)
    var bgm: Int?
    /// ステージの見た目(作者が決める。遊ぶ全員に、そう見える)
    var themeBullets: Theme = .classic
    var themeBackground: Theme = .classic
    var themeShip: Theme = .classic
    /// ステージの自機に使う、招待などでもらったドット絵の自機(nil は使わない)
    var shipSkin: String?
    /// 発射位置の予告(点線)を出さない(生き残りだけ)
    var hideMarkers = false
    /// 世界のステージ一覧のプレビュー: 開始秒(0 は最初から)と、見せない設定(ネタバレ防止)
    var previewStart = 0
    var noPreview = false
    /// じぶんの画像を使うか(この端末で遊ぶときだけ。投稿すると外れる)
    var customBoss = false
    var customBullet = false
    var customShip = false
    var customMook = false
    var emitters: [Emitter] = [Emitter.make(.swirl, end: 20)]
    /// 連戦の場面(モードが連戦のとき)
    var waves: [DraftWave] = [DraftWave(kind: .survive), DraftWave(kind: .boss)]
    /// ボス戦・ダメージ勝負の、開始前の警告と、撃破の演出(DefeatEffect の番号)
    var bossWarning = false
    /// ボスの体に触れるとダメージ(ボス戦・ダメージ勝負)
    var bodyHit = false
    var bossDefeat = DefeatEffect.standard.rawValue
    /// 自機の撃ち方(ステージごと。遊ぶ全員が、この撃ち方になる)
    var shot = ShotType.standard
    /// 毎日のごほうびの演出(Reward の番号。種類ごとに1つまで。遊ぶ全員に出る)
    var rewardFx: [Int] = []
    /// ボスの大きさ・見た目、雑魚の姿の大きさ(nil は出さない)・見た目
    var bossSize = 1
    var bossLook = 0
    var mooks: Int?
    var mookLook = 0
    /// 雑魚を倒せるか
    var mooksBreakable = false
    /// 倒せる雑魚を倒すのに当てる回数
    var mookHits = DanmakuConfig.mookHp
    /// 雑魚を全部倒したらクリア(耐久だけ)
    var mooksClear = false
    /// ボスの位置(動きの中心。画面に対する割合。nil は標準)
    var bossX: Double? { didSet { EditorPhaseHomes.followX(&hx, hy, old: oldValue, new: bossX, baseY: bossY) } }
    var bossY: Double? { didSet { EditorPhaseHomes.followY(hx, &hy, old: oldValue, new: bossY, baseX: bossX) } }
    /// 覚醒する段階(2〜段階の数)。nil は覚醒しない
    var awaken: Int?
    /// ボスの段階の数(4・5。nil は3段階)と、段階ごとの名前・必殺技(ボス戦・ダメージ勝負。見た目だけ)
    var phases: Int?
    var phaseInfo: [PhaseInfo]?
    /// 竜王だけ: 段階ごとの姿(0 通常・1 蒼炎・2 紫電・3 白金)。nil はすべて通常
    var forms: [Int]?
    /// 竜王だけ: 姿が変わるときのカットインを出さない(true だけ入れる)
    var noCutIn: Bool?
    /// 段階ごとのボスの動き(1.5.1。段階1は bossMove)。nil は全部 bossMove
    var pm: [Int]?
    /// 耐久の段階(1.5.2)の秒数(段階1から。0 はふつう)。nil は全部ふつう
    var pd: [Int]?
    /// 段階が変わっても、弾を消さない(1.6.0。ボス戦・ダメージ勝負)
    var kb: Bool?
    /// ボスが出る前の会話(1.6.0。ボス戦・ダメージ勝負)
    var talk: [TalkLine]?
    /// やられる直前のせりふ(1.6.0。ボス戦だけ)
    var dtalk: [TalkLine]?
    /// 段階ごとのボスの位置(1.7.0。段階1は bossX / bossY)。nil は全部同じ位置
    var hx: [Double]?
    var hy: [Double]?
    /// ボス・雑魚の、絵だけの動き(1.7.0。EnemyMotion の番号。nil は動かない)
    var bmo: Int?
    var mmo: Int?

    init() {}

    /// 前のバージョンで保存した下書き(耐久の項目がない)も読めるようにする
    init(from decoder: Decoder) throws {
        enum K: String, CodingKey { case name, authorName, mode, duration, bossHp, bossMove, lifeMode, lifeCount, bgm, emitters, themeBullets, themeBackground, themeShip, hideMarkers, customBoss, customBullet, customShip, customMook, waves, bossWarning, bossDefeat, shot, rewardFx, bossSize, bossLook, mooks, mookLook, awaken, previewStart, noPreview, bossX, bossY, mooksBreakable, mookHits, mooksClear, shipSkin, bodyHit, phases, phaseInfo, forms, noCutIn, pm, pd, kb, talk, dtalk, hx, hy, bmo, mmo }
        let c = try decoder.container(keyedBy: K.self)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        authorName = try c.decodeIfPresent(String.self, forKey: .authorName) ?? ""
        mode = try c.decodeIfPresent(Mode.self, forKey: .mode) ?? .survive
        duration = try c.decodeIfPresent(Int.self, forKey: .duration) ?? 20
        bossHp = try c.decodeIfPresent(Int.self, forKey: .bossHp) ?? 400
        bossMove = try c.decodeIfPresent(Int.self, forKey: .bossMove) ?? 1
        lifeMode = try c.decodeIfPresent(LifeMode.self, forKey: .lifeMode) ?? .lives
        lifeCount = try c.decodeIfPresent(Int.self, forKey: .lifeCount) ?? 1
        bgm = try c.decodeIfPresent(Int.self, forKey: .bgm)
        themeBullets = (try? c.decodeIfPresent(Theme.self, forKey: .themeBullets)) ?? .classic
        themeBackground = (try? c.decodeIfPresent(Theme.self, forKey: .themeBackground)) ?? .classic
        themeShip = (try? c.decodeIfPresent(Theme.self, forKey: .themeShip)) ?? .classic
        shipSkin = try? c.decodeIfPresent(String.self, forKey: .shipSkin)
        hideMarkers = try c.decodeIfPresent(Bool.self, forKey: .hideMarkers) ?? false
        previewStart = try c.decodeIfPresent(Int.self, forKey: .previewStart) ?? 0
        noPreview = try c.decodeIfPresent(Bool.self, forKey: .noPreview) ?? false
        customBoss = try c.decodeIfPresent(Bool.self, forKey: .customBoss) ?? false
        customBullet = try c.decodeIfPresent(Bool.self, forKey: .customBullet) ?? false
        customShip = try c.decodeIfPresent(Bool.self, forKey: .customShip) ?? false
        customMook = try c.decodeIfPresent(Bool.self, forKey: .customMook) ?? false
        waves = try c.decodeIfPresent([DraftWave].self, forKey: .waves) ?? [DraftWave(kind: .survive), DraftWave(kind: .boss)]
        bossWarning = try c.decodeIfPresent(Bool.self, forKey: .bossWarning) ?? false
        bodyHit = try c.decodeIfPresent(Bool.self, forKey: .bodyHit) ?? false
        bossDefeat = try c.decodeIfPresent(Int.self, forKey: .bossDefeat) ?? DefeatEffect.standard.rawValue
        shot = (try? c.decodeIfPresent(ShotType.self, forKey: .shot)) ?? .standard
        rewardFx = (try? c.decodeIfPresent([Int].self, forKey: .rewardFx)) ?? []
        bossSize = try c.decodeIfPresent(Int.self, forKey: .bossSize) ?? 1
        bossLook = try c.decodeIfPresent(Int.self, forKey: .bossLook) ?? 0
        mooks = try c.decodeIfPresent(Int.self, forKey: .mooks)
        mookLook = try c.decodeIfPresent(Int.self, forKey: .mookLook) ?? 0
        mooksBreakable = try c.decodeIfPresent(Bool.self, forKey: .mooksBreakable) ?? false
        mookHits = try c.decodeIfPresent(Int.self, forKey: .mookHits) ?? DanmakuConfig.mookHp
        mooksClear = try c.decodeIfPresent(Bool.self, forKey: .mooksClear) ?? false
        awaken = try c.decodeIfPresent(Int.self, forKey: .awaken)
        bossX = try c.decodeIfPresent(Double.self, forKey: .bossX)
        bossY = try c.decodeIfPresent(Double.self, forKey: .bossY)
        emitters = try c.decodeIfPresent([Emitter].self, forKey: .emitters) ?? [Emitter.make(.swirl, end: 20)]
        phases = try? c.decodeIfPresent(Int.self, forKey: .phases)
        phaseInfo = try? c.decodeIfPresent([PhaseInfo].self, forKey: .phaseInfo)
        forms = try? c.decodeIfPresent([Int].self, forKey: .forms)
        noCutIn = try? c.decodeIfPresent(Bool.self, forKey: .noCutIn)
        pm = try? c.decodeIfPresent([Int].self, forKey: .pm)
        pd = try? c.decodeIfPresent([Int].self, forKey: .pd)
        kb = try? c.decodeIfPresent(Bool.self, forKey: .kb)
        talk = try? c.decodeIfPresent([TalkLine].self, forKey: .talk)
        dtalk = try? c.decodeIfPresent([TalkLine].self, forKey: .dtalk)
        hx = try? c.decodeIfPresent([Double].self, forKey: .hx)
        hy = try? c.decodeIfPresent([Double].self, forKey: .hy)
        bmo = try? c.decodeIfPresent(Int.self, forKey: .bmo)
        mmo = try? c.decodeIfPresent(Int.self, forKey: .mmo)
    }

    /// ボスの段階の数を変える。覚醒の段階と、発射台の撃つ段階も、新しい数に収める(段階を減らしたとき、気づかないうちに覚醒が消えないように)
    mutating func setPhaseCount(_ n: Int) {
        phases = n == 3 ? nil : n
        if let a = awaken, a > n { awaken = n >= 2 ? n : nil }
        emitters = emitters.map { var e = $0; e.ph = Emitter.sanitizedPhase(e.ph, count: n); return e }
    }

    /// 遊べる・投稿できるステージのデータ(丸めた内容)。じぶんの画像の設定は、含まれない
    var stage: Stage {
        let isSeq = mode == .sequence
        // 名前が空のとき(試しに遊ぶだけ。投稿は名前が要る)は、端末の言語で「名前なし」にする(DanmakuCore の予備の名前は日本語なので)
        var st = Stage(name: name.trimmingCharacters(in: .whitespaces).isEmpty ? L("mystage.unnamed") : name, mode: mode, durationSec: isSeq ? 0 : duration,
              bossHp: mode == .boss ? bossHp : nil,
              bossMove: (mode == .boss || mode == .damage) ? bossMove : nil,
              emitters: isSeq ? [] : Emitter.withoutLocks(mode == .survive ? emitters : Emitter.withoutHiddenStart(emitters)),
              lifeMode: lifeMode, lifeCount: lifeCount, bgm: bgm,
              themeBullets: themeBullets, themeBackground: themeBackground, themeShip: themeShip,
              hideMarkers: hideMarkers ? true : nil,
              waves: isSeq ? waves.map(\.wave) : nil,
              bossWarning: bossWarning ? true : nil,
              bossDefeat: mode == .boss ? bossDefeat : nil,
              bossSize: bossSize, mooks: isSeq ? nil : mooks, bossLook: bossLook, mookLook: mookLook,
              shot: shot, rewardFx: rewardFx, awaken: awaken,
              previewStart: previewStart > 0 ? previewStart : nil, noPreview: noPreview ? true : nil,
              bossX: bossX, bossY: bossY)
        st.mooksBreakable = (!isSeq && mooksBreakable) ? true : nil
        st.mookHits = (!isSeq && mooksBreakable) ? mookHits : nil
        st.mooksClear = (mode == .survive && mooksBreakable && mooksClear) ? true : nil
        st.bodyHit = ((mode == .boss || mode == .damage) && bodyHit) ? true : nil
        st.shipSkin = shipSkin
        st.phases = (mode == .boss || mode == .damage) ? phases : nil
        st.phaseInfo = (mode == .boss || mode == .damage) ? phaseInfo : nil
        st.forms = (mode == .boss || mode == .damage) ? forms : nil
        st.noCutIn = ((mode == .boss || mode == .damage) && noCutIn == true) ? true : nil
        st.pm = (mode == .boss || mode == .damage) ? EditorPhaseMoves.fixed(pm, base: bossMove) : nil
        st.pd = mode == .boss ? pd : nil
        st.kb = ((mode == .boss || mode == .damage) && kb == true) ? true : nil
        st.talk = (mode == .boss || mode == .damage) ? talk : nil
        st.dtalk = mode == .boss ? dtalk : nil
        if mode == .boss || mode == .damage {
            if let h = EditorPhaseHomes.fixed(hx, hy, baseX: bossX, baseY: bossY, count: phases ?? 3) { st.hx = h.x; st.hy = h.y }
            st.bmo = bmo
        }
        st.mmo = (!isSeq && mooks != nil) ? mmo : nil
        return st.sanitized()
    }

    /// このステージで使う、じぶんの画像の設定(この端末で遊ぶときだけ)
    var customImages: CustomImageChoice { CustomImageChoice(boss: customBoss, bullet: customBullet, ship: customShip, mook: customMook) }
}

/// じぶんの画像を、どこに使うか
struct CustomImageChoice: Equatable {
    var boss = false
    var bullet = false
    var ship = false
    var mook = false
    static let none = CustomImageChoice()
}

@MainActor
final class EditorModel: ObservableObject {
    static let maxName = 20
    static let maxAuthor = 12

    @Published var draft: Draft
    /// 置ける発射台の数(1.6.3。16 に、ショップの「発射台を増やす」で 8 ずつ。画面が持っている課金の状態から入れる)
    @Published var emitterLimit = DanmakuConfig.freeEmitters
    /// エディタで試聴中の BGM の番号(テストプレイから戻ったとき、続きを流すため。画面の更新には使わない)
    var previewingBGM: Int?
    /// 「元に戻す」の戻り先。画面を開いたとき、またはクリア・投稿したときの内容
    private var baseline: Draft
    private var entry: SavedStage
    private let store: LocalStageStore

    init(entry: SavedStage, store: LocalStageStore = .shared) {
        self.entry = entry
        self.store = store
        var d = entry.draft
        // 作者名は全ステージ共通
        if !AuthorName.current.isEmpty { d.authorName = AuthorName.current }
        draft = d
        baseline = d
    }

    var canRevert: Bool { draft != baseline }
    func revert() { draft = baseline }

    var entryID: UUID { entry.id }
    var stage: Stage { draft.stage }

    /// テストプレイでクリアした内容と、いまの内容が同じか(変えると、自動で外れる)
    var isVerified: Bool { SavedStage.isVerified(stage, against: entry.verifiedStage, month: entry.verifiedMonth) }
    var clearReplay: Replay? { entry.verifiedReplay.flatMap { Replay(encoded: $0) } }
    var clearMonth: Int { entry.verifiedMonth ?? 0 }
    /// いまの内容を、すでに投稿したか
    var isPublished: Bool { entry.publishedStage != nil && entry.publishedStage == stage && entry.publishedID != nil }
    var publishedID: String? { isPublished ? entry.publishedID : nil }

    var durations: [Int] { Stage.durations[draft.mode] ?? [] }
    var canAdd: Bool { draft.emitters.count < emitterLimit }

    /// 自動保存(内容が変わるたびに、マイステージへ書く)
    func save() {
        AuthorName.set(draft.authorName)
        entry.draft = draft
        store.update(entry)
    }

    /// 遅らせている保存を、すぐ書き出す(エディタを閉じたとき)
    func flushSave() { store.flush() }

    func setMode(_ m: Mode) {
        guard m != draft.mode else { return }
        draft.mode = m
        if m == .sequence { return }   // 連戦の長さは、場面の合計
        // 選べない長さになったら、標準(生き残りは20秒、ボス戦とダメージ勝負は60秒)にする
        if !durations.contains(draft.duration) { setDuration(m == .survive ? 20 : 60) }
        if m != .survive && m != .sequence { draft.hideMarkers = false }   // 予告を出さない設定は、生き残りと連戦(の雑魚の場面)だけ
    }

    /// 耐久の方式を変えたとき、数はその方式の標準(ライフ3 / HP10)にする。ライフ1の標準に戻したいときは数を1にする
    func setLifeMode(_ m: LifeMode) {
        guard m != draft.lifeMode else { return }
        draft.lifeMode = m
        draft.lifeCount = m == .lives ? 3 : 10
    }

    /// 時間を変えたとき、「最後まで」の発射台は新しい終わりに追従する(時間無制限=0 のときは、長い時間の終わりにしておく)
    func setDuration(_ n: Int) {
        let old = Double(draft.duration == 0 ? Stage.unlimitedCapSec : draft.duration)
        let new = Double(n == 0 ? Stage.unlimitedCapSec : n)
        for i in draft.emitters.indices where draft.emitters[i].e >= old || draft.emitters[i].e >= 180 { draft.emitters[i].e = min(new, 180) }
        draft.duration = n
    }

    // MARK: 連戦の場面

    var canAddWave: Bool { draft.waves.count < Wave.maxWaves }

    func addWave(_ kind: WaveKind) {
        guard canAddWave else { return }
        draft.waves.append(DraftWave(kind: kind))
    }

    func removeWave(_ id: UUID) {
        guard draft.waves.count > 1 else { return }
        draft.waves.removeAll { $0.id == id }
    }

    func moveWave(_ id: UUID, by delta: Int) {
        guard let i = draft.waves.firstIndex(where: { $0.id == id }) else { return }
        let j = i + delta
        guard draft.waves.indices.contains(j) else { return }
        draft.waves.swapAt(i, j)
    }

    /// ボスの見た目を変えるとき: キャラクター専用の技を、ふつうの放射(ring)に置き換える
    func convertCharacterPatterns() {
        for i in draft.emitters.indices where draft.emitters[i].t.bossCharacter != nil { draft.emitters[i].changePattern(to: .ring) }
    }

    func convertCharacterPatterns(inWave id: UUID) {
        guard let w = draft.waves.firstIndex(where: { $0.id == id }) else { return }
        for i in draft.waves[w].emitters.indices where draft.waves[w].emitters[i].t.bossCharacter != nil { draft.waves[w].emitters[i].changePattern(to: .ring) }
    }

    /// コピーした発射台を、ふつうのステージに貼り付ける(上限まで)。生き残りでは段階・撃つ場所を外す(保存のときと同じ丸め方)
    func pasteEmitter(_ m: Emitter) {
        guard canAdd else { return }
        draft.emitters.append(m.fitted(boss: draft.mode != .survive, end: Double(min(draft.duration == 0 ? 180 : draft.duration, 180))))
    }

    /// コピーした発射台を、連戦の場面に貼り付ける
    func pasteEmitter(_ m: Emitter, toWave id: UUID) {
        guard let i = draft.waves.firstIndex(where: { $0.id == id }), draft.waves[i].emitters.count < emitterLimit else { return }
        draft.waves[i].emitters.append(m.fitted(boss: draft.waves[i].kind == .boss, end: Double(draft.waves[i].duration)))
    }

    func addEmitter(toWave id: UUID) {
        guard let i = draft.waves.firstIndex(where: { $0.id == id }), draft.waves[i].emitters.count < emitterLimit else { return }
        draft.waves[i].emitters.append(Emitter.make(.ring, end: Double(draft.waves[i].duration)))
    }

    func removeEmitter(_ index: Int, fromWave id: UUID) {
        guard let i = draft.waves.firstIndex(where: { $0.id == id }), draft.waves[i].emitters.count > 1, draft.waves[i].emitters.indices.contains(index) else { return }
        draft.waves[i].emitters.remove(at: index)
        draft.waves[i].emitters = Emitter.ridersAfterRemoving(draft.waves[i].emitters, removed: index)
    }

    func addEmitter() {
        guard canAdd else { return }
        draft.emitters.append(Emitter.make(.ring, end: Double(min(draft.duration == 0 ? 180 : draft.duration, 180))))
    }

    func removeEmitter(at index: Int) {
        guard draft.emitters.count > 1, draft.emitters.indices.contains(index) else { return }
        draft.emitters.remove(at: index)
        draft.emitters = Emitter.ridersAfterRemoving(draft.emitters, removed: index)
    }

    /// 投稿には、ステージ名と作者名が必要
    var canPublish: Bool {
        !draft.name.trimmingCharacters(in: .whitespaces).isEmpty && !draft.authorName.trimmingCharacters(in: .whitespaces).isEmpty
    }

    /// 投稿が済んだら、投稿した内容と ID を残す(ステージは、マイステージに残る)
    func published(id: String) {
        entry.publishedStage = stage
        entry.publishedID = id
        entry.publishedUid = Backend.isAvailable ? Auth.auth().currentUser?.uid : nil
        entry.publishedAt = Date()
        entry.draft = draft
        baseline = draft
        store.update(entry)
    }

    func markVerified(stage: Stage, replay: Replay, month: Int) {
        entry.verifiedStage = stage
        entry.verifiedReplay = replay.encoded()
        entry.verifiedMonth = month
        entry.draft = draft
        baseline = draft
        store.update(entry)
        objectWillChange.send()
    }
}

extension Emitter {
    /// ボス戦(ダメージ勝負・連戦のボスの場面も)では、エディタに「開始」の欄がない。
    /// 耐える(開始秒を決められる)からボス戦に変えると、見えない開始秒が残り、その秒数まで撃たなかった
    /// (プレビューはすぐ撃つので「テストプレイだけ弾が出ない」と見えた)。ボス戦では、開始を 0 秒にそろえる
    static func withoutHiddenStart(_ list: [Emitter]) -> [Emitter] {
        list.map { var m = $0; m.s = 0; return m }
    }

    /// 編集のロック(1.7.0)は作る人の手元だけのもの。遊ぶ・投稿するステージには入れない
    static func withoutLocks(_ list: [Emitter]) -> [Emitter] {
        list.map { var m = $0; m.lk = nil; return m }
    }
}


/// 発射台のコピー(貼り付けるまで、アプリを開いている間だけ覚えておく。ほかのステージ・場面にも貼り付けられる)
@MainActor final class EmitterClipboard: ObservableObject {
    static let shared = EmitterClipboard()
    @Published var emitter: Emitter?
}

extension Emitter {
    /// 貼り付け先に合わせる。生き残りは段階・撃つ場所を使わない。時間は貼り付け先の長さに収める
    func fitted(boss: Bool, end: Double) -> Emitter {
        var m = self
        if !boss { m.ph = 0; m.p = 0; m.bs = nil }
        m.cr = nil   // 乗せている発射台の番号は、貼り付け先では別のものを指すので外す
        m.lk = nil
        m.s = min(m.s, max(0, end - 0.5))
        m.e = min(max(m.e, m.s + 0.5), max(end, m.s + 0.5))
        return m
    }
}


/// 段階ごとのボスの位置(1.7.0)の編集の決まり: 段階1は、いつもボスの位置の欄の値。足りない段階は、段階1と同じ
enum EditorPhaseHomes {
    static let stdX = 0.5, stdY = 0.2

    /// ボスの位置(段階1)を動かしたとき、別の位置にしていない段階も一緒に動かす
    static func followX(_ xs: inout [Double]?, _ ys: [Double]?, old: Double?, new: Double?, baseY: Double?) {
        guard var x = xs, let ys, x.count == ys.count else { return }
        for i in x.indices where abs(x[i] - (old ?? stdX)) < 0.001 && abs(ys[i] - (baseY ?? stdY)) < 0.001 { x[i] = new ?? stdX }
        xs = x
    }
    static func followY(_ xs: [Double]?, _ ys: inout [Double]?, old: Double?, new: Double?, baseX: Double?) {
        guard let xs, var y = ys, xs.count == y.count else { return }
        for i in y.indices where abs(y[i] - (old ?? stdY)) < 0.001 && abs(xs[i] - (baseX ?? stdX)) < 0.001 { y[i] = new ?? stdY }
        ys = y
    }

    static func fixed(_ xs: [Double]?, _ ys: [Double]?, baseX: Double?, baseY: Double?, count: Int) -> (x: [Double], y: [Double])? {
        guard let xs, let ys, xs.count == ys.count, xs.count > 1, count > 1 else { return nil }
        let bx = baseX ?? stdX, by = baseY ?? stdY
        var x = [bx], y = [by]
        for i in 1..<count { x.append(i < xs.count ? xs[i] : bx); y.append(i < ys.count ? ys[i] : by) }
        if zip(x, y).allSatisfy({ abs($0 - bx) < 0.001 && abs($1 - by) < 0.001 }) { return nil }
        return (x, y)
    }
}

/// 段階ごとの動き(1.5.1)の編集の決まり: 段階1は、いつもボスの動きの欄の値にそろえる(あとで動きの欄を変えても、ずれない)
enum EditorPhaseMoves {
    static func fixed(_ pm: [Int]?, base: Int) -> [Int]? {
        guard var p = pm, !p.isEmpty else { return nil }
        p[0] = base
        return p
    }
}
