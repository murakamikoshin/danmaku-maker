import Foundation

// 羊王(BossCharacter.sheep。2027 年・未年のお正月の期間限定)の技。試射場(art/bosses/patterns/engine.js の R.sheep*)の移植。
// 竜王(Dragon.swift)と同じ仕組みに乗る: DragonState の 構え → 技 → 硬直 → 休み、範囲攻撃(zones)、予告の印(marks)、本体のずれ(boff)、
// 当たったあとの無敵(inv)。羊王だけの状態(昼夜・夢・雲・餅・独楽・おみくじ・初日の出)は SheepState に持つ。
// サーバー(firebase/functions/src/sheep.ts)にも同じ計算がある。乱数を引く順番・計算の順番を変えるときは、両方を直す。
//
// 試射場との違い(本体は 360×540 で、自機は画面のどこへでも行ける。速さの上限もない):
// - 子羊の壁・独楽・大玉は、画面の上から下まで全部を使う(上に逃げ場を作らない)
// - まどろみの「自機が動いた分だけ進む」は、動いた距離を夢の時間として貯めて使う(1 ステップに大きく動いても、弾はその分あとで進む)
// - 独楽のはね返りは、+ − × ÷ と平方根だけで計算する(三角関数は機種で最後の桁が違い、玉突きはその差を大きくするため)

/// 羊王の技の種類(Pattern の sheep* と同じ並び)
public enum SheepMove: Int, CaseIterable, Sendable {
    /// 初夢「羊が一匹、羊が二匹」
    case count
    /// 微睡「まどろみの刻」
    case doze
    /// 夢現「正夢・逆夢」
    case flip
    /// 雲隠「もこもこ雲海」
    case clouds
    /// 縁起「一富士二鷹三茄子」
    case omen
    /// 運試し「おみくじ」
    case kuji
    /// 餅つき「のびる餅」
    case mochi
    /// 独楽「喧嘩独楽」
    case koma
    /// 毛玉「金羊毛の大玉」
    case roll
    /// 元旦「初日の出」
    case dawn

    public var pattern: Pattern { Pattern.sheep[rawValue] }
}

extension Pattern {
    /// 羊王の技(並びは SheepMove と同じ)
    public static let sheep: [Pattern] = [.sheepCount, .sheepDoze, .sheepFlip, .sheepClouds, .sheepOmen,
                                          .sheepKuji, .sheepMochi, .sheepKoma, .sheepRoll, .sheepDawn]
    public var sheepMove: SheepMove? { Pattern.sheep.firstIndex(of: self).flatMap { SheepMove(rawValue: $0) } }
    /// 竜王・羊王の大技か(弾を出すだけではない。1 つずつ使う。弾の設定・位置・左右反転などは使わない)
    public var isGiantMove: Bool { dragonMove != nil || sheepMove != nil }
}

/// 羊王だけの状態
public struct SheepState: Equatable, Sendable {
    /// ひつじ雲(見た目だけ。下を通る弾が見えなくなる)
    public struct Cloud: Equatable, Sendable {
        public var x: Double, y: Double, w: Double, h: Double, vx: Double, seed: Double, a: Double
    }
    /// 餅(2 つの塊と、あいだにのびた線)。stage: 0 飛んでいる(線は予告)・1 のびている・2 切れて縮んでいる
    public struct Pair: Equatable, Sendable {
        public var id: Int
        public var up: Bool
        public var stage = -1
        var i = 0
        var hlx = 0.0, hly = 0.0, hrx = 0.0, hry = 0.0
        var d = 0.0, tx = 0.0, ty = 0.0, tilt = 0.0, sink = 0.0, sp = 0.0, lmax = 0.0
        var fly = 0
        public var ax = 0.0, ay = 0.0, bx = 0.0, by = 0.0
        var avx = 0.0, avy = 0.0, bvx = 0.0, bvy = 0.0
        /// 線の向き(A から B)・長さ(切れたあとは、それぞれの塊から伸びる長さ)・のびきった割合(0〜1)
        public var a = 0.0, len = 0.0, thin = 0.0
    }
    /// 独楽。位置と速さ(px/フレーム)は 60Hz で進める。life は残りフレーム(-1 は、まだ回っている)
    public struct Top: Equatable, Sendable {
        public var x: Double, y: Double, vx: Double, vy: Double, r: Double
        public var life = -1
        public var dead = false
    }
    /// おみくじの 1 本。f は 0 大吉・1 吉・2 凶・3 大凶
    public struct Slip: Equatable, Sendable {
        public var f: Int, lane: Int, x: Double, arc: Double
    }
    public struct Kuji: Equatable, Sendable {
        public var slips: [Slip]
        /// 表が見えているか・自機の列を見ている間か(pt がその進み 0〜1)・引いたくじ(slips の番号。まだなら -1)
        public var open = true
        public var pick = false
        public var pt = 0.0
        public var got = -1
        public var t = 0
    }
    /// 初日の出。影の向き th(真下が 0)・影の半分の幅 al(ラジアン)・影の根元・太陽の位置
    public struct Dawn: Equatable, Sendable {
        public var th: Double, al: Double
        public var piv: Point
        public var sun: Point
        var ph0: Double
    }
    /// 演出の合図(見た目だけ)。seq は通し番号(アプリは、前に見た番号より新しいものだけ使う)
    public struct Event: Equatable, Sendable {
        public enum Kind: Int, Sendable { case flip, wake, puff, stompStart, stomp, snap, wall, clash, bounce, kuji, burn, hawk }
        public var seq: Int
        public var kind: Kind
        public var x = 0.0, y = 0.0, r = 0.0
    }

    /// 昼(0)か夜(1)か。昼の弾は昼だけ、夜の弾は夜だけ当たる。flipIn は、入れ替わるまでの残りフレーム(0 は「正夢・逆夢」の最中ではない)
    public internal(set) var phase = 0
    public internal(set) var flipIn = 0
    /// 夢の中か(「まどろみの刻」の間)。毛玉の弾は、自機が動いた分だけ進む
    public internal(set) var dreaming = false
    /// 貯まっている夢の時間(秒)・このステップで進む夢の時間(秒)・直前のフレームで進んだ夢の時間(フレーム)
    var dreamBank = 0.0
    public internal(set) var dreamStep = 0.0
    var dreamAcc = 0.0
    var dreamFrames = 0.0
    /// 本体の大きさ(大玉。1 がふつう)と、丸まっているか
    public internal(set) var bscale = 1.0
    public internal(set) var rolling = false
    public internal(set) var clouds: [Cloud] = []
    public internal(set) var pairs: [Pair] = []
    var nextPairID = 1
    public internal(set) var tops: [Top] = []
    public internal(set) var kuji: Kuji?
    /// おみくじの凶・大凶で降る、くじの雨(残りの数・間隔・次までのフレーム)
    var rainLeft = 0, rainGap = 1, rainWait = 0
    public internal(set) var dawn: Dawn?
    /// 餅つきの、前足を振り上げ始めたフレーム(絵を合わせる)
    public internal(set) var stompAt = -1000
    public internal(set) var events: [Event] = []
    var eventSeq = 0

    public init() {}

    /// 夢の時間の速さ: 自機がこの速さ(px/秒)で動くと、弾はふつうの速さで進む(試射場の自機の速さ 3.3px/フレーム)
    public static let dreamSpeed = 198.0
    /// 夢の時間は、ふつうの時間の何倍まで速く進むか・何秒分まで貯まるか
    public static let dreamMaxRate = 2.5, dreamMaxBank = 1.0

    mutating func emit(_ k: Event.Kind, x: Double = 0, y: Double = 0, r: Double = 0) {
        eventSeq += 1
        events.append(Event(seq: eventSeq, kind: k, x: x, y: y, r: r))
        if events.count > 24 { events.removeFirst(events.count - 24) }
    }

    /// 技が終わったとき(弾や餅は残す)
    mutating func endMove() {
        flipIn = 0; dreaming = false; dreamBank = 0; dreamStep = 0; bscale = 1; rolling = false; clouds = []; kuji = nil; dawn = nil
    }
    /// 場面・段階が変わったとき: 全部やめる(合図の通し番号は続ける)
    mutating func reset() {
        let seq = eventSeq, ev = events
        self = SheepState()
        eventSeq = seq; events = ev
    }
}

// MARK: - 弾

extension Bullet {
    /// 子羊。まっすぐ走る。柵(x = u0)から u1 px 以内にいる間は、跳び越えていて当たらない(u2 == 1 の黒い子羊は跳ばない)。当たっても消えない
    public static let sheepLambScript = 60
    /// 夢の中の毛玉。自機が動いた分だけ進む(動かすのは Simulation)
    public static let sheepDreamScript = 61
    /// 悪夢。速さはそのままで、自機のほうへ曲がり続ける(turn ラジアン/秒)。fuse 秒で消える。当たっても消えない
    public static let sheepChaseScript = 62
    /// 昼の弾(u0 == 0)・夜の弾(u0 == 1)。いまの時間と同じ色のときだけ当たる
    public static let sheepPolScript = 63
    /// 茄子。富士の斜面を転がり(向きは (u0, u1)、速さ maxSpeed px/フレームがだんだん上がる)、ふもとで (u2, u3) px/フレームではねる(homeLeft == 1 がはねたあと)
    public static let sheepNasuScript = 64
    /// 餅の塊(u0 が餅の番号、u1 が 0 = 左・1 = 右)。位置は Simulation が合わせる。当たっても消えない
    public static let sheepHeldScript = 65
    /// 独楽(u0 が独楽の番号)。位置は Simulation が合わせる。当たっても消えない
    public static let sheepTopScript = 66

    public var isSheep: Bool { script >= Bullet.sheepLambScript && script <= Bullet.sheepTopScript }
    /// 当たっても消えない羊王の弾(子羊・悪夢・餅の塊・独楽)
    public var sheepPersistent: Bool {
        script == Bullet.sheepLambScript || script == Bullet.sheepChaseScript || script == Bullet.sheepHeldScript || script == Bullet.sheepTopScript
    }
    /// 子羊が柵を跳び越えている高さ(0〜1。0 は地面)
    public var lambAir: Double {
        guard script == Bullet.sheepLambScript, u2 == 0 else { return 0 }
        let d = abs(x - u0)
        return d < u1 ? cos(d / u1 * Double.pi / 2) : 0
    }
    /// 子羊が柵を跳び越えている間か(当たらない)
    public var lambInAir: Bool { script == Bullet.sheepLambScript && u2 == 0 && abs(x - u0) < u1 }

    mutating func advanceSheepScript(dt: Double, playerX: Double, playerY: Double) -> BulletMotion? {
        switch script {
        case Bullet.sheepLambScript, Bullet.sheepPolScript:
            age += dt
            x += vx * dt; y += vy * dt
            return .alive
        case Bullet.sheepDreamScript:
            age += dt
            return .alive
        case Bullet.sheepChaseScript:
            age += dt
            if fuse > 0 && age >= fuse { return .gone }
            // 自機のすぐそば(12px 以内)では曲がらず、まっすぐ通り抜ける。重なった瞬間は「自機の向き」が定まらず、
            // 端末とサーバーの計算の最後の桁の差で、曲がる向きが分かれてしまうため。通り抜けて自機が真後ろになったときは、いつも同じ向き(右まわり)に曲がる
            let ex = playerX - x, ey = playerY - y
            if ex * ex + ey * ey >= 144 {
                var d = atan2(ey, ex) - atan2(vy, vx)
                while d > Double.pi { d -= 2 * Double.pi }
                while d < -Double.pi { d += 2 * Double.pi }
                if abs(d) > Double.pi - 0.02 { d = Double.pi - 0.02 }
                let m = turn * dt, da = min(m, max(-m, d))
                let c = cos(da), s = sin(da), nvx = vx * c - vy * s
                vy = vx * s + vy * c; vx = nvx
            }
            x += vx * dt; y += vy * dt
            return .alive
        case Bullet.sheepNasuScript:
            age += dt
            if homeLeft == 0 {
                maxSpeed += 3.3 * dt
                vx = u0 * maxSpeed * 60; vy = u1 * maxSpeed * 60
                x += vx * dt; y += vy * dt
                if y > DanmakuConfig.height - 26 { homeLeft = 1; vx = u2 * 60; vy = u3 * 60 }
            } else {
                vy += 324 * dt
                if (vx > 0 && x > DanmakuConfig.width - 8) || (vx < 0 && x < 8) { vx = -vx }
                x += vx * dt; y += vy * dt
            }
            return .alive
        case Bullet.sheepHeldScript, Bullet.sheepTopScript:
            age += dt
            return fuse < 0 ? .gone : .alive
        default:
            return nil
        }
    }
}

// MARK: - 羊王を進める(Simulation から呼ぶ)

extension Simulation {
    private var W: Double { DanmakuConfig.width }
    private var H: Double { DanmakuConfig.height }
    private var L: Int { dragon.lv }
    private static let tau = 2 * Double.pi
    /// 小数 6 桁に丸める(独楽の最初の位置と速さ。機種ごとの三角関数の最後の桁の差を、ここで消す)
    static func round6(_ v: Double) -> Double { (v * 1e6 + 0.5).rounded(.down) / 1e6 }

    // 絵(240×200 を 2 倍)の上の点。中心からのずれ
    public var sheepMouth: Point { dragonPoint(-2, 44) }
    public var sheepChest: Point { dragonPoint(0, 30) }
    public var sheepFruit: Point { dragonPoint(-2, 82) }
    public func sheepHorn(_ right: Bool) -> Point { right ? dragonPoint(74, -18) : dragonPoint(-82, -16) }
    public func sheepHoof(_ right: Bool) -> Point { right ? dragonPoint(28, 140) : dragonPoint(-28, 140) }
    public var sheepHalo: Point { dragonPoint(0, -36) }
    /// 丸まった本体(大玉)の中心と半径
    public var sheepBall: Point { let b = bossPosition; return Point(x: b.x, y: b.y + 24 * dragon.sheep.bscale * bossScale) }
    public var sheepBallRadius: Double { 56 * dragon.sheep.bscale * bossScale }

    mutating func sheepStart(_ move: SheepMove) {
        dragon.sheepMove = move
        dragon.lv = dragonForm
        dragon.pc = 0
        dragon.setStage(.windup)
    }

    /// 毎ステップ(120Hz)。偶数ステップで 60Hz の 1 フレームを進め、夢の弾・餅・独楽・本体の当たり判定を合わせる
    mutating func sheepStep(movedX: Double, movedY: Double) {
        let dt = DanmakuConfig.step
        // 夢の時間: 自機が動いた距離を貯めて、少しずつ使う
        if dragon.sheep.dreaming {
            let dist = (movedX * movedX + movedY * movedY).squareRoot()
            let bank = min(SheepState.dreamMaxBank, dragon.sheep.dreamBank + dist / SheepState.dreamSpeed)
            let use = min(bank, dt * SheepState.dreamMaxRate)
            dragon.sheep.dreamBank = bank - use
            dragon.sheep.dreamStep = use
            dragon.sheep.dreamAcc += use * 60
        } else {
            dragon.sheep.dreamStep = 0
        }
        if tick % 2 == 0 { dragonFrame() }
        let odd = tick % 2 != 0
        let ball = sheepBall, ballR = sheepBallRadius, use = dragon.sheep.dreamStep
        for i in bullets.indices {
            switch bullets[i].script {
            case Bullet.sheepDreamScript:
                bullets[i].x += bullets[i].vx * use; bullets[i].y += bullets[i].vy * use
            case Bullet.dragonBodyScript:
                bullets[i].x = ball.x; bullets[i].y = ball.y; bullets[i].radius = ballR
            case Bullet.sheepHeldScript:
                if let p = dragon.sheep.pairs.first(where: { $0.id == Int(bullets[i].u0) }), p.stage >= 0 {
                    if bullets[i].u1 == 0 { bullets[i].x = p.ax; bullets[i].y = p.ay } else { bullets[i].x = p.bx; bullets[i].y = p.by }
                } else { bullets[i].fuse = -1 }
            case Bullet.sheepTopScript:
                let k = Int(bullets[i].u0)
                if k < dragon.sheep.tops.count, !dragon.sheep.tops[k].dead {
                    let t = dragon.sheep.tops[k]
                    bullets[i].x = odd ? t.x + t.vx * 0.5 : t.x
                    bullets[i].y = odd ? t.y + t.vy * 0.5 : t.y
                    bullets[i].vx = t.vx * 60; bullets[i].vy = t.vy * 60
                } else { bullets[i].fuse = -1 }
            default: break
            }
        }
    }

    /// のびた餅(線)が自機に当たっているか
    func sheepStrandHits() -> Bool {
        let px = player.x, py = player.y
        for p in dragon.sheep.pairs where p.stage >= 1 && p.len > 0 {
            let ux = cos(p.a), uy = sin(p.a)
            var ox = px - p.ax, oy = py - p.ay, pr = ox * ux + oy * uy
            if pr > 0 && pr < p.len && abs(ox * uy - oy * ux) < 5 { return true }
            if p.stage == 2 {
                // 切れたあと: 右の塊からも、同じ長さだけ左へ伸びている
                ox = px - p.bx; oy = py - p.by; pr = -(ox * ux + oy * uy)
                if pr > 0 && pr < p.len && abs(ox * uy - oy * ux) < 5 { return true }
            }
        }
        return false
    }

    /// 羊王の弾を出す。速さは px/フレーム
    @discardableResult
    mutating func sheepFire(_ kind: BulletLook.Kind, _ x: Double, _ y: Double, _ a: Double, _ s: Double, r: Double,
                            life: Int = 0, script: Int = Bullet.dragonPlainScript, gravity: Double = 0) -> Int? {
        guard bullets.count < DanmakuConfig.maxBullets else { return nil }
        dragonFire(kind, x, y, a, s, r: r, life: life, script: script, gravity: gravity)
        return bullets.count - 1
    }

    /// 60Hz の 1 フレームごとに進める、技の外のもの(餅・くじの雨・独楽・悪夢の残り時間)。技(runSheepMove)のあとに呼ぶ
    mutating func sheepEntities() {
        let lv = dragon.lv
        // 餅
        var i = 0
        while i < dragon.sheep.pairs.count {
            var p = dragon.sheep.pairs[i]
            if p.stage < 0 {
                // 搗いた瞬間: 前足の所から、自機の少し上(下)の左右へ飛ぶ
                let hl = sheepHoof(false), hr = sheepHoof(true)
                p.hlx = hl.x; p.hly = hl.y; p.hrx = hr.x; p.hry = hr.y
                p.d = Simulation.dv(lv, 70, 84, 98, 112)
                p.tx = Simulation.clampD(player.x, p.d + 16, W - p.d - 16)
                p.ty = p.up ? Simulation.clampD(player.y + 84, 300, H - 30) : Simulation.clampD(player.y - Simulation.dv(lv, 74, 68, 62, 56), 246, H - 130)
                p.tilt = (rng.next() - 0.5) * 50
                p.fly = p.up ? 34 : 24
                p.sink = Simulation.dv(lv, 1.4, 1.8, 2.2, 2.6) * (p.up ? -0.7 : 1)
                p.sp = Simulation.dv(lv, 1.0, 1.2, 1.4, 1.6)
                p.lmax = Simulation.dv(lv, 230, 262, 292, 320)
                p.ax = hl.x; p.ay = hl.y; p.bx = hr.x; p.by = hr.y
                for side in 0..<2 {
                    if let k = sheepFire(.mochi, side == 0 ? hl.x : hr.x, side == 0 ? hl.y : hr.y, 0, 0, r: 9, script: Bullet.sheepHeldScript) {
                        bullets[k].u0 = Double(p.id); bullets[k].u1 = Double(side)
                    }
                }
                p.stage = 0; p.i = 0
            }
            var done = false
            if p.stage == 0 && p.i >= p.fly { p.stage = 1 }     // 飛び終わった次のフレームから、のびる(線が当たるようになる)
            if p.stage == 0 {
                p.i += 1
                let q = Double(p.i) / Double(p.fly), e = 1 - (1 - q) * (1 - q), h = sin(q * Double.pi) * 30
                p.ax = p.hlx + (p.tx - p.d - p.hlx) * e; p.ay = p.hly + (p.ty - p.tilt / 2 - p.hly) * e - h
                p.bx = p.hrx + (p.tx + p.d - p.hrx) * e; p.by = p.hry + (p.ty + p.tilt / 2 - p.hry) * e - h
                p.a = atan2(p.by - p.ay, p.bx - p.ax)
                p.len = ((p.bx - p.ax) * (p.bx - p.ax) + (p.by - p.ay) * (p.by - p.ay)).squareRoot()
            } else {
                if p.stage == 1 {
                    if p.len < p.lmax && p.ay < H - 40 && p.by < H - 40 && p.ay > 236 && p.by > 236 && !(p.ax <= 13 && p.bx >= W - 13) {
                        p.ax = max(12, p.ax - p.sp); p.bx = min(W - 12, p.bx + p.sp)
                        p.ay += p.sink; p.by += p.sink
                        p.a = atan2(p.by - p.ay, p.bx - p.ax)
                        p.len = ((p.bx - p.ax) * (p.bx - p.ax) + (p.by - p.ay) * (p.by - p.ay)).squareRoot()
                        p.thin = p.len / p.lmax
                    } else {
                        // のびきった: 真ん中から切れて、それぞれの塊へ縮む
                        p.len /= 2
                        dragon.sheep.emit(.snap, x: (p.ax + p.bx) / 2, y: (p.ay + p.by) / 2)
                        p.avy = max(0, p.sink); p.bvy = p.avy; p.avx = -0.4; p.bvx = 0.4
                        p.stage = 2
                    }
                }
                if p.stage == 2 {
                    if p.len > 0 {
                        p.len = max(0, p.len - 7)
                        p.avy += 0.07; p.bvy += 0.07
                        p.a = atan2(p.by - p.ay, p.bx - p.ax)
                        p.ax += p.avx; p.ay += p.avy; p.bx += p.bvx; p.by += p.bvy
                    } else {
                        // 縮みきった: 塊は、ふつうの弾になって落ちる
                        for side in 0..<2 {
                            let vx = side == 0 ? p.avx : p.bvx, vy = side == 0 ? p.avy : p.bvy
                            if let k = sheepFire(.mochi, side == 0 ? p.ax : p.bx, side == 0 ? p.ay : p.by, 0, 0, r: 9, life: 200, gravity: 0.07) {
                                bullets[k].vx = vx * 60; bullets[k].vy = vy * 60
                            }
                        }
                        done = true
                    }
                }
            }
            if done { dragon.sheep.pairs.remove(at: i) } else { dragon.sheep.pairs[i] = p; i += 1 }
        }
        // くじの雨
        if dragon.sheep.rainLeft > 0 {
            if dragon.sheep.rainWait > 0 { dragon.sheep.rainWait -= 1 }
            if dragon.sheep.rainWait == 0 {
                let x = 8 + rng.next() * (W - 16), a = Double.pi / 2 + (rng.next() - 0.5) * 0.16
                let s = Simulation.dv(lv, 2.2, 2.5, 2.8, 3.1) + rng.next() * 0.8
                sheepFire(.kuji, x, -8, a, s, r: 3)
                dragon.sheep.rainLeft -= 1
                dragon.sheep.rainWait = dragon.sheep.rainGap
            }
        }
        // 独楽: 動かす。倒れたら消す
        if !dragon.sheep.tops.isEmpty {
            var alive = false
            for k in dragon.sheep.tops.indices where !dragon.sheep.tops[k].dead {
                dragon.sheep.tops[k].x += dragon.sheep.tops[k].vx
                dragon.sheep.tops[k].y += dragon.sheep.tops[k].vy
                if dragon.sheep.tops[k].life > 0 {
                    dragon.sheep.tops[k].life -= 1
                    if dragon.sheep.tops[k].life == 0 { dragon.sheep.tops[k].dead = true }
                }
                if !dragon.sheep.tops[k].dead { alive = true }
            }
            if !alive { dragon.sheep.tops = [] }
        }
        if let k = dragon.sheep.kuji { dragon.sheep.kuji?.t = k.t + 1 }
    }

    /// 1 フレーム分進める。技が終わったら false
    mutating func runSheepMove(_ m: SheepMove) -> Bool {
        while true {
            let r: Int?
            switch m {
            case .count: r = sheepCount()
            case .doze: r = sheepDoze()
            case .flip: r = sheepFlip()
            case .clouds: r = sheepClouds()
            case .omen: r = sheepOmen()
            case .kuji: r = sheepKuji()
            case .mochi: r = sheepMochi()
            case .koma: r = sheepKoma()
            case .roll: r = sheepRoll()
            case .dawn: r = sheepDawn()
            }
            guard let n = r else { return false }
            if n == 0 { continue }
            dragon.resumeAt = dragon.frame + max(1, n)
            return true
        }
    }

    // MARK: 1. 初夢「羊が一匹、羊が二匹」

    /// 子羊の壁(2 列)。画面の上から下まで。blacks 匹は黒い(跳ばない)
    private mutating func sheepWall(dir: Int, fenceX fx: Double, jump: Double, speed v: Double, blacks: Int) {
        var ys: [Double] = []
        var y = 10.0
        while y < H + 8 { ys.append(y); y += 24 }
        var black = [Bool](repeating: false, count: ys.count * 2), n = 0
        while n < blacks {
            let k = Int(rng.next() * Double(ys.count * 2))
            if !black[k] { black[k] = true; n += 1 }
        }
        var k = 0
        for col in 0..<2 {
            for y in ys {
                let c = Double(col)
                if bullets.count < DanmakuConfig.maxBullets {
                    var b = Bullet(x: dir > 0 ? -16 - c * 22 : W + 16 + c * 22, y: y + c * 12, vx: Double(dir) * v * 60, vy: 0, color: 0)
                    b.look = BulletLook.code(.lamb, awakened: dragon.lv > 0)
                    b.script = Bullet.sheepLambScript
                    b.radius = 8
                    b.u0 = fx; b.u1 = jump; b.u2 = black[k] ? 1 : 0
                    bullets.append(b)
                }
                k += 1
            }
        }
    }

    private mutating func sheepCount() -> Int? {
        let total = Simulation.dv(L, 5, 6, 8, 9), v = Simulation.dv(L, 2.5, 3.1, 3.7, 4.3), jump = Simulation.dv(L, 44.0, 40, 38, 36)
        let blacks = Simulation.dv(L, 0, 0, 4, 7), rest = Simulation.dv(L, 96, 84, 74, 66)
        func pass(_ d: Double) -> Double { (d + 22 + jump) / v }      // 壁が出てから、柵を通り過ぎるまで
        switch dragon.pc {
        case 0:
            dragon.c0 = 0; dragon.c1 = rng.next() < 0.5 ? 1 : -1; dragon.pc = 1; return 0
        case 1:
            if dragon.c0 >= total { dragon.pc = 9; return 150 }
            dragon.c0 += 1; dragon.c1 = -dragon.c1
            let side = dragon.c1
            let sgn = rng.next() < 0.5 ? -1.0 : 1.0
            let fx = Simulation.clampD(player.x + sgn * (50 + rng.next() * 90), 44, W - 44), d1 = side > 0 ? fx + 16 : W - fx + 16
            // 走って間に合うだけ、先に柵を見せる
            let lead = max(Simulation.dv(L, 30, 24, 20, 16), Int((abs(fx - player.x) / 3.3 + Simulation.dv(L, 34.0, 28, 24, 20) - (d1 - jump) / v).rounded()))
            dragon.marks.append(DragonMark(kind: .fence, x: fx, r: jump, n: dragon.c0, dir: side, life: lead + Int(pass(d1)) + 6))
            dragon.d0 = fx; dragon.d1 = d1
            dragon.pc = 2; return lead
        case 2:
            let side = dragon.c1, fx = dragon.d0, d1 = dragon.d1
            sheepWall(dir: side, fenceX: fx, jump: jump, speed: v, blacks: blacks)
            if L >= 1 && dragon.c0 % 3 == 0 && dragon.c0 < total {
                // 覚醒: 3 匹目ごとに、反対からも来る。柵は別の場所(1 つ目を見送ってから走って間に合う所)
                dragon.c0 += 1
                let fx2 = Simulation.clampD(fx + (fx < W / 2 ? 1 : -1) * (90 + rng.next() * 60), 44, W - 44), d2 = side > 0 ? W - fx2 + 16 : fx2 + 16
                let wait = max(8, Int((pass(d1) + abs(fx2 - fx) / 3.3 + Simulation.dv(L, 0.0, 22, 18, 14) - (d2 - jump) / v).rounded()))
                dragon.marks.append(DragonMark(kind: .fence, x: fx2, r: jump, n: dragon.c0, wait: Int(pass(d1).rounded()) - 6, dir: -side, life: wait + Int(pass(d2)) + 6))
                dragon.d2 = fx2; dragon.d3 = d2
                dragon.pc = 3; return wait
            }
            // 次の柵は、この壁が柵を通り過ぎるころに出す(通常の姿では、通り過ぎてから。覚醒するほど、前の壁が残っているうちに出る)
            dragon.pc = 1; return max(rest, Int(pass(d1).rounded()) - Simulation.dv(L, 0, 12, 24, 40))
        case 3:
            sheepWall(dir: -dragon.c1, fenceX: dragon.d2, jump: jump, speed: v, blacks: blacks)
            dragon.pc = 4; return max(1, Int((pass(dragon.d3) * 0.5).rounded()))
        case 4:
            dragon.pc = 1; return rest
        default:
            return nil
        }
    }

    // MARK: 2. 微睡「まどろみの刻」

    private mutating func sheepDoze() -> Int? {
        let T = Simulation.dv(L, 420, 450, 480, 500)
        switch dragon.pc {
        case 0:
            dragon.sheep.dreaming = true; dragon.sheep.dreamBank = 0; dragon.sheep.dreamAcc = 0; dragon.sheep.dreamFrames = 0
            dragon.d0 = 0; dragon.d1 = 0; dragon.c0 = 0
            let o = sheepMouth
            for i in 0..<Simulation.dv(L, 1, 1, 2, 2) {
                let off = (i == 1 ? 50.0 : -50.0) * Simulation.dv(L, 0.0, 0, 1, 1)
                if let k = sheepFire(.nmare, o.x + off, o.y + 20, Double.pi / 2, Simulation.dv(L, 1.0, 1.2, 1.3, 1.5), r: 6, life: T, script: Bullet.sheepChaseScript) {
                    bullets[k].turn = 0.035 * 60
                }
            }
            dragon.pc = 1; return 0
        case 1:
            if dragon.c0 >= T {
                // 目覚め: 通常・覚醒1 は毛玉がはじけて消える。覚醒2 からは、残った毛玉がいっせいにふつうの弾として動き出す
                if L >= 2 {
                    for i in bullets.indices where bullets[i].script == Bullet.sheepDreamScript {
                        bullets[i].script = Bullet.dragonPlainScript; bullets[i].vx *= 1.25; bullets[i].vy *= 1.25
                    }
                } else {
                    bullets.removeAll { $0.script == Bullet.sheepDreamScript }
                }
                dragon.sheep.dreaming = false; dragon.sheep.dreamBank = 0; dragon.sheep.dreamStep = 0
                dragon.sheep.emit(.wake)
                dragon.pc = 2; return L >= 2 ? 150 : 60
            }
            dragon.d0 += dragon.sheep.dreamFrames; dragon.d1 += dragon.sheep.dreamFrames
            if dragon.d0 >= Simulation.dv(L, 30.0, 26, 22, 19) {
                dragon.d0 = 0
                let o = sheepMouth, n = Simulation.dv(L, 9, 11, 13, 15), a0 = rng.next() * Simulation.tau
                for i in 0..<n { sheepFire(.wool, o.x, o.y, a0 + Double(i) * Simulation.tau / Double(n), Simulation.dv(L, 1.7, 1.9, 2.1, 2.3), r: 6, script: Bullet.sheepDreamScript) }
            }
            if dragon.d1 >= Simulation.dv(L, 10.0, 9, 8, 7) {
                dragon.d1 = 0
                let x = 10 + rng.next() * (W - 20), a = Double.pi / 2 + (rng.next() - 0.5) * 0.5
                sheepFire(.wool, x, -8, a, Simulation.dv(L, 1.6, 1.8, 2.0, 2.2), r: 5, script: Bullet.sheepDreamScript)
            }
            dragon.c0 += 1
            return 1
        default:
            return nil
        }
    }

    // MARK: 3. 夢現「正夢・逆夢」

    private mutating func sheepFlip() -> Int? {
        let period = Simulation.dv(L, 150, 132, 114, 98), T = period * Simulation.dv(L, 4, 5, 6, 7), arms = Simulation.dv(L, 4, 5, 6, 7)
        switch dragon.pc {
        case 0:
            dragon.sheep.phase = 0; dragon.c0 = 0; dragon.pc = 1; return 0
        case 1:
            let t = dragon.c0
            if t >= T { dragon.sheep.flipIn = 0; dragon.pc = 2; return 90 }
            dragon.sheep.flipIn = period - (t % period)
            if t > 0 && t % period == 0 { dragon.sheep.phase ^= 1; dragon.sheep.emit(.flip) }
            if t % Simulation.dv(L, 9, 8, 6, 5) == 0 {
                for pol in 0..<2 {
                    let o = sheepHorn(pol == 1)
                    let w = (pol == 1 ? -1.0 : 1.0) * Double(t) * Simulation.dv(L, 0.021, 0.024, 0.027, 0.030) + Double(pol) * 0.7
                    for i in 0..<arms {
                        if let k = sheepFire(pol == 1 ? .night : .day, o.x, o.y, w + Double(i) * Simulation.tau / Double(arms), Simulation.dv(L, 1.7, 1.9, 2.1, 2.3), r: 4, script: Bullet.sheepPolScript) {
                            bullets[k].u0 = Double(pol)
                        }
                    }
                }
            }
            if L >= 3 && dragon.sheep.flipIn == 50 {
                // 入れ替わる直前に、次に当たる色の自機狙い
                let o = sheepChest, pol = dragon.sheep.phase ^ 1, a = aimFrom(o)
                for i in -2...2 {
                    if let k = sheepFire(pol == 1 ? .night : .day, o.x, o.y, a + Double(i) * 0.22, 2.6, r: 4, script: Bullet.sheepPolScript) { bullets[k].u0 = Double(pol) }
                }
            }
            dragon.c0 = t + 1
            return 1
        case 2:
            dragon.sheep.phase = 0; dragon.pc = 3; return 0
        default:
            return nil
        }
    }

    // MARK: 4. 雲隠「もこもこ雲海」

    private mutating func sheepClouds() -> Int? {
        let T = Simulation.dv(L, 420, 450, 480, 510), n = Simulation.dv(L, 4, 4, 5, 5)
        switch dragon.pc {
        case 0:
            dragon.sheep.clouds = []
            for i in 0..<n {
                let dir = i % 2 == 1 ? 1.0 : -1.0, w = Simulation.dv(L, 190.0, 205, 220, 235), fi = Double(i)
                let y = 240 + (fi + 0.5) * (290 / Double(n)) + (rng.next() - 0.5) * 24
                let vx = dir * Simulation.dv(L, 0.7, 0.85, 1.0, 1.15) * (0.8 + rng.next() * 0.5)
                let seed = rng.next() * 99
                dragon.sheep.clouds.append(SheepState.Cloud(x: dir > 0 ? -w * 0.6 - fi * 50 : W + w * 0.6 + fi * 50, y: y, w: w,
                                                            h: Simulation.dv(L, 84, 90, 96, 102), vx: vx, seed: seed, a: 1))
            }
            dragon.c0 = 0; dragon.pc = 1; return 0
        case 1:
            let t = dragon.c0
            if t >= T + 50 { dragon.sheep.clouds = []; dragon.pc = 2; return 30 }
            for i in dragon.sheep.clouds.indices {
                var c = dragon.sheep.clouds[i]
                c.x += c.vx
                if t < T {
                    if c.vx > 0 && c.x > W + c.w * 0.6 { c.x = -c.w * 0.6 }
                    if c.vx < 0 && c.x < -c.w * 0.6 { c.x = W + c.w * 0.6 }
                } else { c.a = max(0, 1 - Double(t - T) / 50) }
                dragon.sheep.clouds[i] = c
            }
            if t > 50 && t < T {
                if t % Simulation.dv(L, 44, 38, 32, 28) == 0 {
                    for s in 0..<2 {
                        let o = sheepHorn(s == 1), a = aimFrom(o)
                        let spread: [Double] = L >= 2 ? [-0.36, -0.18, 0, 0.18, 0.36] : [-0.22, 0, 0.22]
                        for d in spread { sheepFire(.fluff, o.x, o.y, a + d, Simulation.dv(L, 2.0, 2.2, 2.4, 2.6), r: 3) }
                    }
                }
                if t % Simulation.dv(L, 90, 80, 70, 60) == 45 {
                    let o = sheepChest, m = Simulation.dv(L, 14, 16, 18, 20), a0 = rng.next() * Simulation.tau
                    for i in 0..<m { sheepFire(.fluff, o.x, o.y, a0 + Double(i) * Simulation.tau / Double(m), Simulation.dv(L, 1.5, 1.6, 1.8, 1.9), r: 3) }
                }
            }
            dragon.c0 = t + 1
            return 1
        default:
            return nil
        }
    }

    // MARK: 5. 縁起「一富士二鷹三茄子」

    private mutating func sheepOmen() -> Int? {
        switch dragon.pc {
        case 0:
            dragon.c0 = 0; dragon.pc = 1; return 0
        case 1:
            if dragon.c0 >= Simulation.dv(L, 1, 1, 2, 2) { dragon.pc = 8; return 40 }
            let cx = Simulation.clampD(player.x, 116, W - 116), bw = Simulation.dv(L, 200.0, 212, 224, 232), hh = Simulation.dv(L, 230.0, 244, 256, 266)
            let warn = Simulation.dv(L, 62, 56, 52, 48), dur = Simulation.dv(L, 330, 345, 350, 350), steps = 8
            // 山 = 8 段の四角
            for i in 0..<steps {
                let w = bw * (Double(i) + 0.5) / Double(steps)
                var z = DragonZone(shape: .rect, style: .fuji)
                z.x = cx - w / 2; z.y = H - hh + Double(i) * hh / Double(steps); z.w = w; z.h = hh / Double(steps) + 1
                z.warn = warn; z.dur = dur
                dragonZone(z)
            }
            dragon.marks.append(DragonMark(kind: .fuji, x: cx, y: H - hh, r: bw, wait: warn, life: warn + dur))
            dragon.d0 = cx; dragon.d1 = hh; dragon.d2 = bw; dragon.c1 = 0
            dragon.pc = 2; return warn + 20
        case 2:
            // 鷹: 画面の横から、自機めがけて急降下(線で予告)
            if dragon.c1 >= Simulation.dv(L, 3, 4, 5, 6) { dragon.c1 = 0; dragon.pc = 4; return 0 }
            let sx = dragon.c1 % 2 == 1 ? W + 10 : -10, sy = 196 + rng.next() * 50
            dragon.marks.append(DragonMark(kind: .line, x: sx, y: sy, x2: player.x, y2: player.y, life: 26))
            dragon.d3 = sx; dragon.d4 = sy; dragon.d5 = atan2(player.y - sy, player.x - sx)
            dragon.pc = 3; return 26
        case 3:
            let a = dragon.d5
            for j in 0..<Simulation.dv(L, 1, 1, 2, 2) {
                if let k = sheepFire(.taka, dragon.d3 - cos(a) * Double(j) * 30, dragon.d4 - sin(a) * Double(j) * 30, a, Simulation.dv(L, 5.2, 5.8, 6.4, 7.0), r: 6) {
                    bullets[k].wideCull = true
                }
            }
            dragon.sheep.emit(.hawk, x: dragon.d3, y: dragon.d4)
            dragon.c1 += 1
            dragon.pc = 2; return Simulation.dv(L, 30, 24, 20, 16)
        case 4:
            // 茄子: 山頂から斜面を転がって、ふもとではねる
            if dragon.c1 >= Simulation.dv(L, 4, 6, 8, 10) { dragon.c0 += 1; dragon.pc = 1; return 110 }
            let s = dragon.c1 % 2 == 1 ? 1.0 : -1.0, sl = atan2(dragon.d1, dragon.d2 / 2)
            let bx = s * (1.4 + rng.next() * 1.2), by = -(3.6 + rng.next() * 1.8)
            if let k = sheepFire(.nasu, dragon.d0 + s * 8, H - dragon.d1 - 12, 0, 0, r: 7, script: Bullet.sheepNasuScript) {
                bullets[k].u0 = s * cos(sl); bullets[k].u1 = sin(sl); bullets[k].maxSpeed = 0.6
                bullets[k].u2 = bx; bullets[k].u3 = by
            }
            dragon.c1 += 1
            return Simulation.dv(L, 30, 24, 20, 17)
        default:
            return nil
        }
    }

    // MARK: 6. 運試し「おみくじ」

    private mutating func sheepKuji() -> Int? {
        let lw = W / 4
        switch dragon.pc {
        case 0:
            dragon.c0 = 0; dragon.pc = 1; return 0
        case 1:
            if dragon.c0 >= Simulation.dv(L, 2, 2, 3, 3) { dragon.pc = 20; return 40 }
            // 覚醒2 からは、吉が無くなる
            var f = Simulation.dv(L, [0, 1, 2, 3], [0, 1, 2, 3], [0, 2, 2, 3], [0, 2, 3, 3])
            for i in stride(from: 3, to: 0, by: -1) { let j = Int(rng.next() * Double(i + 1)); f.swapAt(i, j) }
            dragon.sheep.kuji = SheepState.Kuji(slips: (0..<4).map { SheepState.Slip(f: f[$0], lane: $0, x: (Double($0) + 0.5) * lw, arc: 0) })
            dragon.pc = 2; return Simulation.dv(L, 54, 46, 40, 34)
        case 2:
            dragon.sheep.kuji?.open = false; dragon.c1 = 0
            dragon.pc = 3; return 14
        case 3:
            if dragon.c1 >= Simulation.dv(L, 2, 3, 4, 6) { dragon.sheep.kuji?.pick = true; dragon.c2 = 0; dragon.pc = 5; return 0 }
            let a = Int(rng.next() * 4)
            var b = Int(rng.next() * 3)
            if b >= a { b += 1 }
            dragon.c2 = a; dragon.c3 = b; dragon.d0 = 0
            dragon.pc = 4; return 0
        case 4:
            // 2 本を入れ替える
            guard var q = dragon.sheep.kuji, let ia = q.slips.firstIndex(where: { $0.lane == dragon.c2 }), let ib = q.slips.firstIndex(where: { $0.lane == dragon.c3 }) else { return nil }
            dragon.d0 += 1
            let n = Simulation.dv(L, 26.0, 22, 18, 14), e = dragon.d0 / n, k = e * e * (3 - 2 * e), a = Double(dragon.c2), b = Double(dragon.c3)
            q.slips[ia].x = (a + 0.5) * lw + (b - a) * lw * k; q.slips[ib].x = (b + 0.5) * lw + (a - b) * lw * k
            q.slips[ia].arc = sin(e * Double.pi); q.slips[ib].arc = -sin(e * Double.pi)
            if dragon.d0 >= n {
                q.slips[ia].lane = dragon.c3; q.slips[ib].lane = dragon.c2; q.slips[ia].arc = 0; q.slips[ib].arc = 0
                dragon.sheep.kuji = q
                dragon.c1 += 1; dragon.pc = 3; return 5
            }
            dragon.sheep.kuji = q
            return 1
        case 5:
            // 入れ替えが終わってから少しの間に、自機がいた列のくじを引く
            let wait = Simulation.dv(L, 64, 54, 48, 42)
            if dragon.c2 >= wait {
                guard var q = dragon.sheep.kuji else { return nil }
                let lane = min(3, max(0, Int(player.x / lw)))
                let g = q.slips.firstIndex(where: { $0.lane == lane }) ?? 0
                q.pick = false; q.open = true; q.got = g; q.t = 0
                dragon.sheep.kuji = q
                dragon.c3 = q.slips[g].f
                dragon.sheep.emit(.kuji, x: q.slips[g].x, r: Double(dragon.c3))
                dragon.pc = 6; return 24
            }
            dragon.sheep.kuji?.pt = Double(dragon.c2) / Double(wait)
            dragon.c2 += 1
            return 1
        case 6:
            dragon.c2 = 0
            switch dragon.c3 {
            case 0: dragon.pc = 7; return 0
            case 1: dragon.pc = 9; return 0
            case 2:
                dragon.sheep.rainLeft = Simulation.dv(L, 30, 38, 46, 54); dragon.sheep.rainGap = Simulation.dv(L, 4, 3, 3, 2); dragon.sheep.rainWait = 0
                dragon.pc = 15; return 150
            default:
                dragon.sheep.rainLeft = Simulation.dv(L, 44, 54, 64, 74); dragon.sheep.rainGap = Simulation.dv(L, 3, 3, 2, 2); dragon.sheep.rainWait = 0
                dragon.pc = 11; return 0
            }
        case 7:
            // 大吉: ゆっくりした小判の輪が 2 つだけ
            if dragon.c2 >= 2 { dragon.pc = 15; return 30 }
            let p = sheepFruit, a0 = rng.next() * Simulation.tau
            for i in 0..<6 { sheepFire(.koban, p.x, p.y, a0 + Double(i) * Simulation.tau / 6, 1.0, r: 4) }
            dragon.c2 += 1
            return 50
        case 9:
            // 吉: 自機狙いの 3 本を 3 回
            if dragon.c2 >= 3 { dragon.pc = 15; return 40 }
            let p = sheepFruit, a = aimFrom(p)
            for d in [-0.2, 0, 0.2] { sheepFire(.kuji, p.x, p.y, a + d, Simulation.dv(L, 2.4, 2.6, 2.8, 3.0), r: 3) }
            dragon.c2 += 1
            return 34
        case 11:
            // 大凶: くじの雨に、自機狙いの 5 本を 4 回、最後に小判の輪
            let p = sheepFruit
            if dragon.c2 >= 4 {
                let a0 = rng.next() * Simulation.tau
                for i in 0..<16 { sheepFire(.koban, p.x, p.y, a0 + Double(i) * Simulation.tau / 16, 1.8, r: 4) }
                dragon.pc = 15; return 40
            }
            let a = aimFrom(p)
            for i in -2...2 { sheepFire(.kuji, p.x, p.y, a + Double(i) * 0.2, Simulation.dv(L, 2.8, 3.0, 3.2, 3.4), r: 3) }
            dragon.c2 += 1
            return 36
        case 15:
            dragon.sheep.kuji = nil
            dragon.c0 += 1
            dragon.pc = 1; return 40
        default:
            return nil
        }
    }

    // MARK: 7. 餅つき「のびる餅」

    private mutating func sheepMochi() -> Int? {
        switch dragon.pc {
        case 0:
            dragon.c0 = 0; dragon.pc = 1; return 0
        case 1:
            if dragon.c0 >= Simulation.dv(L, 3, 4, 5, 6) { dragon.pc = 9; return 190 }
            // 前足が着く瞬間に合わせる(技中の絵を頭から)
            dragon.sheep.stompAt = dragon.frame
            dragon.sheep.emit(.stompStart)
            dragon.pc = 2; return 12
        case 2:
            let s = dragon.c0
            dragon.sheep.emit(.stomp)
            // 搗くたび、餅が 2 つに分かれて飛ぶ。覚醒2 からは、1 回おきに下からものぼってくる(上から沈む餅とはさむ)
            dragon.sheep.pairs.append(SheepState.Pair(id: dragon.sheep.nextPairID, up: false)); dragon.sheep.nextPairID += 1
            if L >= 2 && s % 2 == 1 { dragon.sheep.pairs.append(SheepState.Pair(id: dragon.sheep.nextPairID, up: true)); dragon.sheep.nextPairID += 1 }
            for k in 0..<Simulation.dv(L, 0, 3, 4, 6) {
                let h = sheepHoof(k % 2 == 1)
                let a = -Double.pi / 2 + (rng.next() - 0.5) * 2.2, sp = 2.2 + rng.next() * 1.8
                sheepFire(.mochi, h.x, h.y, a, sp, r: 4, gravity: 0.06)
            }
            let wait = 44 + Simulation.dv(L, 40, 26, 16, 6)
            dragon.c0 = s + 1
            dragon.pc = 1; return wait + ((L < 3 && s % 2 == 1) ? 56 - wait % 56 : 0)
        default:
            return nil
        }
    }

    // MARK: 8. 独楽「喧嘩独楽」

    private mutating func sheepKoma() -> Int? {
        let n = Simulation.dv(L, 3, 4, 5, 6), T = Simulation.dv(L, 400, 440, 480, 520), m = Simulation.dv(L, 8, 10, 12, 14)
        let x0 = 4.0, x1 = W - 4, y0 = 4.0, y1 = H - 4, cap = Simulation.dv(L, 3.2, 3.6, 4.0, 4.4)
        switch dragon.pc {
        case 0:
            dragon.sheep.tops = []; dragon.c0 = 0; dragon.pc = 1; return 0
        case 1:
            if dragon.c0 >= n { dragon.c1 = 0; dragon.pc = 3; return 0 }
            let o = sheepChest, fi = Double(dragon.c0)
            let a = Double.pi / 2 + (fi - Double(n - 1) / 2) * (2.0 / Double(n)) + (rng.next() - 0.5) * 0.24
            dragon.marks.append(DragonMark(kind: .line, x: o.x, y: o.y + 30, x2: o.x + cos(a) * 50, y2: o.y + 30 + sin(a) * 50, life: 22))
            dragon.d0 = a
            dragon.pc = 2; return 12
        case 2:
            let o = sheepChest, sp = Simulation.dv(L, 2.0, 2.3, 2.6, 2.9), a = dragon.d0
            let top = SheepState.Top(x: Simulation.round6(o.x), y: Simulation.round6(o.y + 30), vx: Simulation.round6(cos(a) * sp), vy: Simulation.round6(sin(a) * sp), r: 13)
            if let k = sheepFire(.koma, top.x, top.y, 0, 0, r: 13, script: Bullet.sheepTopScript) {
                bullets[k].u0 = Double(dragon.sheep.tops.count)
            }
            dragon.sheep.tops.append(top)
            dragon.c0 += 1
            dragon.pc = 1; return 0
        case 3:
            if dragon.c1 >= T {
                // 回転が落ちて、倒れて消える
                for k in dragon.sheep.tops.indices { dragon.sheep.tops[k].life = 46 }
                dragon.pc = 4; return 90
            }
            // 壁ではね返る(火花が 3 つ散る)
            for k in dragon.sheep.tops.indices {
                var b = dragon.sheep.tops[k]
                var hitW = false
                if (b.x < x0 + b.r && b.vx < 0) || (b.x > x1 - b.r && b.vx > 0) { b.vx = -b.vx; hitW = true }
                if (b.y < y0 + b.r && b.vy < 0) || (b.y > y1 - b.r && b.vy > 0) { b.vy = -b.vy; hitW = true }
                if hitW {
                    let a = atan2(b.vy, b.vx)
                    for d in [-0.6, 0, 0.6] { sheepFire(.kospark, b.x, b.y, a + d, 2.4, r: 2.5, life: 120) }
                    dragon.sheep.emit(.wall, x: b.x, y: b.y)
                }
                let s = (b.vx * b.vx + b.vy * b.vy).squareRoot()
                if s < 1.3 {
                    if s > 0.05 { b.vx = b.vx / s * 1.3; b.vy = b.vy / s * 1.3 }
                    else { let a = rng.next() * Simulation.tau; b.vx = Simulation.round6(cos(a) * 1.3); b.vy = Simulation.round6(sin(a) * 1.3) }
                }
                dragon.sheep.tops[k] = b
            }
            // 独楽どうし: 同じ重さなので、ぶつかった向きの速さを入れ替える。ぶつかるたびに少し速くなり、火花の輪が散る
            let cnt = dragon.sheep.tops.count
            for i in 0..<cnt {
                for j in (i + 1)..<max(i + 1, cnt) {
                    var a = dragon.sheep.tops[i], b = dragon.sheep.tops[j]
                    let dx = b.x - a.x, dy = b.y - a.y, d = (dx * dx + dy * dy).squareRoot()
                    if d >= a.r + b.r || d < 0.01 { continue }
                    let nx = dx / d, ny = dy / d, rv = (b.vx - a.vx) * nx + (b.vy - a.vy) * ny
                    if rv >= 0 { continue }
                    a.vx += rv * nx; a.vy += rv * ny; b.vx -= rv * nx; b.vy -= rv * ny
                    var s = (a.vx * a.vx + a.vy * a.vy).squareRoot(), k = min(cap, s * 1.06) / (s == 0 ? 1 : s)
                    a.vx *= k; a.vy *= k
                    s = (b.vx * b.vx + b.vy * b.vy).squareRoot(); k = min(cap, s * 1.06) / (s == 0 ? 1 : s)
                    b.vx *= k; b.vy *= k
                    dragon.sheep.tops[i] = a; dragon.sheep.tops[j] = b
                    let mx = (a.x + b.x) / 2, my = (a.y + b.y) / 2, a0 = rng.next() * Simulation.tau
                    for q in 0..<m { sheepFire(.kospark, mx, my, a0 + Double(q) * Simulation.tau / Double(m), 2.2, r: 2.5, life: 150) }
                    dragon.sheep.emit(.clash, x: mx, y: my)
                }
            }
            dragon.c1 += 1
            return 1
        default:
            return nil
        }
    }

    // MARK: 9. 毛玉「金羊毛の大玉」

    private mutating func sheepRoll() -> Int? {
        let bounces = Simulation.dv(L, 5, 6, 7, 8), x0 = 0.0, x1 = W, y0 = 0.0, y1 = H
        let lead = Simulation.dv(L, 26, 22, 18, 15)
        switch dragon.pc {
        case 0:
            dragon.sheep.rolling = true
            // 本体の当たり判定(位置と大きさは、毎ステップ合わせる)
            if bullets.count < DanmakuConfig.maxBullets {
                let c = sheepBall
                var b = Bullet(x: c.x, y: c.y, vx: 0, vy: 0, color: 0)
                b.script = Bullet.dragonBodyScript; b.radius = sheepBallRadius; b.fuse = 9999
                bullets.append(b)
            }
            dragon.c0 = 0; dragon.pc = 1; return 0
        case 1:
            // ぎゅっと縮む
            dragon.c0 += 1
            let q = Double(dragon.c0) / 14
            dragon.sheep.bscale = 1 - 0.5 * q * q
            if dragon.c0 >= 14 {
                dragon.d0 = aimFrom(sheepBall); dragon.d1 = Simulation.dv(L, 5.0, 5.8, 6.6, 7.4); dragon.c1 = 0
                dragon.pc = 2
            }
            return 1
        case 2:
            // 次に当たる壁まで(進む先を線で予告)
            let c = sheepBall, r = sheepBallRadius, ux = cos(dragon.d0), uy = sin(dragon.d0), sp = dragon.d1
            let tx = ux > 0 ? (x1 - r - c.x) / ux : ux < 0 ? (x0 + r - c.x) / ux : 1e9
            let ty = uy > 0 ? (y1 - r - c.y) / uy : uy < 0 ? (y0 + r - c.y) / uy : 1e9
            let d = max(0, min(tx, ty)), n = max(1, Int((d / sp).rounded(.up)))
            dragon.marks.append(DragonMark(kind: .path, x: c.x, y: c.y, r: r, x2: c.x + ux * d, y2: c.y + uy * d, life: lead + n))
            dragon.c2 = n; dragon.c3 = tx < ty ? 1 : 0; dragon.d2 = ux * d; dragon.d3 = uy * d
            dragon.d5 = dragon.boff.x; dragon.d6 = dragon.boff.y; dragon.c0 = 0
            dragon.pc = 3; return lead
        case 3:
            dragon.c0 += 1
            let q = Double(dragon.c0) / Double(dragon.c2)
            dragon.boff = Point(x: dragon.d5 + dragon.d2 * q, y: dragon.d6 + dragon.d3 * q)
            if dragon.c0 >= dragon.c2 { dragon.pc = 4 }
            return 1
        case 4:
            if dragon.c1 >= bounces { dragon.pc = 5; return 0 }
            // 壁に当たった: 金の毛が散って残る。はね返って、少しだけ自機のほうへ曲がる。大きく、速くなる
            let c = sheepBall, r = sheepBallRadius, ux = cos(dragon.d0), uy = sin(dragon.d0), side = dragon.c3 == 1
            dragon.sheep.emit(.bounce, x: c.x + ux * r, y: c.y + uy * r, r: r)
            let nx = side ? (ux > 0 ? -1.0 : ux < 0 ? 1.0 : 0.0) : 0.0, ny = side ? 0.0 : (uy > 0 ? -1.0 : uy < 0 ? 1.0 : 0.0)
            let na = atan2(ny, nx), m = Simulation.dv(L, 7, 9, 11, 13)
            for k in 0..<m {
                sheepFire(.fleece, c.x + ux * r * 0.8, c.y + uy * r * 0.8, na + (Double(k) / Double(m - 1) - 0.5) * 2.7, 1.0 + rng.next() * 0.7,
                          r: 4, life: Simulation.dv(L, 200, 230, 260, 290))
            }
            var a = side ? Double.pi - dragon.d0 : -dragon.d0
            var dd = aimFrom(sheepBall) - a
            while dd > Double.pi { dd -= Simulation.tau }
            while dd < -Double.pi { dd += Simulation.tau }
            let bend = Simulation.dv(L, 0.25, 0.35, 0.45, 0.55)
            a += Simulation.clampD(dd, -bend, bend)
            dragon.d0 = a
            dragon.sheep.bscale = min(1, dragon.sheep.bscale + Simulation.dv(L, 0.10, 0.10, 0.09, 0.08))
            dragon.d1 += Simulation.dv(L, 0.3, 0.35, 0.4, 0.45)
            // 大きくなった分、壁にめりこまないように戻す
            let c2 = sheepBall, r2 = sheepBallRadius
            dragon.boff.x += Simulation.clampD(c2.x, x0 + r2, x1 - r2) - c2.x
            dragon.boff.y += Simulation.clampD(c2.y, y0 + r2, y1 - r2) - c2.y
            dragon.c1 += 1
            dragon.pc = 2; return 4
        case 5:
            bullets.removeAll { $0.script == Bullet.dragonBodyScript }
            dragon.d2 = dragon.sheep.bscale; dragon.d5 = dragon.boff.x; dragon.d6 = dragon.boff.y; dragon.c0 = 0
            dragon.pc = 6; return 0
        case 6:
            // 元の場所へ戻りながら、ほどける
            dragon.c0 += 1
            let e = Double(dragon.c0) / 34, k = e * e * (3 - 2 * e)
            dragon.boff = Point(x: dragon.d5 * (1 - k), y: dragon.d6 * (1 - k))
            dragon.sheep.bscale = dragon.d2 + (1 - dragon.d2) * k
            if dragon.c0 >= 34 {
                dragon.sheep.rolling = false; dragon.sheep.bscale = 1; dragon.boff = Point(x: 0, y: 0)
                dragon.pc = 7; return 30
            }
            return 1
        default:
            return nil
        }
    }

    // MARK: 10. 元旦「初日の出」

    /// 影(安全な円のつながり)と太陽を、影の向きに合わせて置く
    private func sheepShadow(_ d: SheepState.Dawn) -> (safe: [DragonZone.Safe], sun: Point) {
        let sa = sin(d.al), g = 1 + 1.15 * sa, st = sin(d.th), ct = cos(d.th)
        var out: [DragonZone.Safe] = [], l = 84.0
        for _ in 0..<9 {
            out.append(DragonZone.Safe(x: d.piv.x + st * l, y: d.piv.y + ct * l, r: l * sa, vx: 0))
            l *= g
        }
        return (out, Point(x: d.piv.x - st * 150, y: d.piv.y - ct * 30 - 84))
    }

    private mutating func sheepDawn() -> Int? {
        let warn = Simulation.dv(L, 84, 72, 62, 54), D = Simulation.dv(L, 380, 400, 420, 440), Tp = Simulation.dv(L, 680.0, 620, 570, 530), A = 0.85
        switch dragon.pc {
        case 0:
            // 影は、いま自機がいる向きから動き始める
            let b = bossPosition, piv = Point(x: b.x, y: b.y + 8 * bossScale)
            let pa = Simulation.clampD(atan2(player.x - piv.x, player.y - piv.y), -A * 0.9, A * 0.9)
            var d = SheepState.Dawn(th: pa, al: Simulation.dv(L, 0.36, 0.32, 0.28, 0.25), piv: piv, sun: piv, ph0: asin(pa / A))
            let s = sheepShadow(d)
            d.sun = s.sun
            dragon.sheep.dawn = d
            var z = DragonZone(shape: .safe, style: .dawn)
            z.safe = s.safe; z.warn = warn; z.dur = D
            dragonZone(z)
            dragon.c1 = dragon.zones[dragon.zones.count - 1].id
            dragon.c0 = 0; dragon.pc = 1; return 0
        case 1:
            let t = dragon.c0
            guard var d = dragon.sheep.dawn, t < warn + D else { dragon.sheep.dawn = nil; dragon.pc = 2; return 60 }
            d.th = A * sin(d.ph0 + max(0, Double(t) - Double(warn) * 0.6) * Simulation.tau / Tp)
            let s = sheepShadow(d)
            d.sun = s.sun
            dragon.sheep.dawn = d
            if let zi = dragon.zones.firstIndex(where: { $0.id == dragon.c1 }) { dragon.zones[zi].safe = s.safe }
            if t == warn { dragon.sheep.emit(.burn) }
            // 日輪から広がる光の玉(羊王に近いほど密)
            if t > warn && (t - warn) % Simulation.dv(L, 54, 46, 40, 34) == 0 {
                let o = sheepHalo, n = Simulation.dv(L, 10, 12, 14, 16), a0 = rng.next() * Simulation.tau
                for i in 0..<n { sheepFire(.day, o.x, o.y, a0 + Double(i) * Simulation.tau / Double(n), Simulation.dv(L, 1.5, 1.7, 1.9, 2.1), r: 4) }
            }
            dragon.c0 = t + 1
            return 1
        default:
            return nil
        }
    }
}
