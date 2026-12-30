import Foundation

public struct Point: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public init(x: Double, y: Double) { self.x = x; self.y = y }
}

public struct Bullet: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var vx: Double
    public var vy: Double
    public var color: Int
    /// 追尾弾の曲がる速さ(ラジアン/秒。0 なら追尾しない)と、追尾の残り時間(秒)
    public var turn: Double = 0
    public var homeLeft: Double = 0
    /// 加速弾: 1秒あたりに速さが増える割合(0 なら加速しない)と、速さの上限(px/秒)
    public var accel: Double = 0
    public var maxSpeed: Double = 0
    /// 反射弾: 左右の壁で、あと何回はね返るか
    public var bounces: Int = 0
    /// 時間で動きが変わる弾: 1=停止弾 2=分裂弾 3=時差弾(0 なら、ふつうの弾)と、出てからの経過秒
    public var script: Int = 0
    public var age: Double = 0
    /// 弾幕作成モードで描いた軌道に沿って進む弾(nil なら、ふつうの弾)
    public var follow: PathFollow?
    /// 下向きの重力(px/秒²。重力弾)
    public var gravity: Double = 0
    /// 当たる範囲の広さ(ふつうの弾より何px広いか)と、1秒あたりに広がる量・上限(膨らむ泡)。爆風は、この広さの円
    public var radius: Double = 0
    public var grow: Double = 0
    public var growMax: Double = 0
    /// 地雷: 出てから爆発するまで(秒)。爆風: 予告の円を出している時間(秒。この間は当たらない)
    public var fuse: Double = 0
    /// すでにかすった(1 発につき 1 回だけ数える。スワイプ弾幕の点数に使う。弾の動きや当たり判定には関わらない)
    public var grazed = false
    /// 見た目だけ: 0 は標準、1 は「くの字」で描く、2 は丸で描く(発射台の sh から付く。動きや当たり判定には関わらない)
    public var look: UInt8 = 0
    /// 発射台の「弾の大きさ」の倍率(1.5.1。1 は標準)。当たる広さ・かする広さ・光線の太さに掛ける。撃ったときに付け、分裂などで生まれた弾には付けない
    public var scale: Double = 1
    /// 画面の外へ出ても、Emitter.wideMargin px 離れるまで消さない(発射台の om。1.5.1)
    public var wideCull = false
    /// 光線の、予告線が出てから撃つまでの秒数(発射台の bc。1.5.2)
    public var charge: Double = DanmakuConfig.beamCharge
    /// 逆再生の弾(発射台の rv。1.5.4): 発射台に戻り着くまでの残り秒数(0 は、ふつうの弾)。戻り着いたら消える
    public var revLeft: Double = 0
    /// 画面の下の端でもはね返る(発射台の bb。1.6.0)
    public var floorBounce = false
    /// 画面の上の端でもはね返る(発射台の ub。1.7.0)
    public var ceilBounce = false
    /// ほかの発射台を載せた弾(1.7.0): 撃った発射台の番号(-1 は載せていない)と、載せて飛んでいる秒数
    public var carrier: Int = -1
    public var rideAge: Double = 0
    /// 弾の演出(発射台の fx。1.7.0。見た目だけ。BulletFx)と、出てからの秒数(見た目だけ)
    public var fx: UInt8 = 0
    public var fxAge: Double = 0
    /// 直前に動いた速さ(px/秒。演出の尾の向きと長さに使う。見た目だけ)。描いた軌道や円を描く弾は vx, vy が動きと合わないので、位置の差から出す
    public var fxVX: Double = 0
    public var fxVY: Double = 0
    /// これより速い動き(px/秒)は、瞬間移動とみなす
    static let fxJumpSpeed = 2000.0
    /// 演出つきの弾の、見た目だけの時間と速さを進める(ゲーム・見本で同じ)。from は動く前の位置
    public mutating func stepFx(dt: Double, from: Point) {
        guard fx != 0, dt > 0 else { return }
        fxAge += dt
        // 瞬間移動・反対の端への移動は、速さに数えない(尾が一瞬だけ画面を横切るのを防ぐ)。直前の速さのままにする
        let dx = x - from.x, dy = y - from.y
        guard (dx * dx + dy * dy).squareRoot() / dt < Bullet.fxJumpSpeed else { return }
        fxVX = dx / dt; fxVY = dy / dt
    }
    /// 回復の弾(発射台の hl。1.6.0): 触れると消えて、ライフ・HP が1回復する。当たってもやられない
    public var heal = false
    /// だんだん大きく・小さく(発射台の gz。1.6.0): 1秒あたりの大きさの倍率の変化と、行き着く倍率(0 は消える)
    public var scaleRate: Double = 0
    public var scaleTo: Double = 1
    /// はじける数(発射台の bk。1.6.3): 分裂・地雷・近接信管がはじけて出す弾の数。0 はパターンの標準
    public var burstN: Int = 0
    /// ついていく発射台の番号(発射台の fo。1.6.3): 衛星がまわっている間、その発射台(ボス)が動いたぶんだけ一緒に動く。-1 はついていかない
    public var anchor: Int = -1
    /// はじけて生まれた弾に、親の弾の大きさ(だんだん大きく・小さくの途中も)・画面の外でも消さない・形を引き継ぐ(1.6.3。サーバーの inherit と同じ)。
    /// 1.6.2 までは引き継がず、はじけると大きさが 100% に戻っていた
    func inherit(into c: inout Bullet) {
        c.scale = scale; c.scaleRate = scaleRate; c.scaleTo = scaleTo
        c.wideCull = wideCull
        if look < BulletLook.firstSpecial { c.look = look }
        c.fx = fx
    }
    /// だんだん大きく・小さく(1.6.0)の1ステップ。0 まで小さくなって消えたら false(ゲーム・見本・サーバーで同じ)
    public mutating func stepScale(dt: Double) -> Bool {
        if scaleRate == 0 { return true }
        scale += scaleRate * dt
        if (scaleRate > 0 && scale >= scaleTo) || (scaleRate < 0 && scale <= scaleTo) { scale = scaleTo; scaleRate = 0 }
        return scale > 0
    }
    /// 堕天使の技だけが使う、予備の数値(羽・破片・閉じる輪。意味は印ごとに違う)
    public var u0: Double = 0
    public var u1: Double = 0
    public var u2: Double = 0
    public var u3: Double = 0

    /// 羽の印。出てすぐ減速して止まり、そのあと揺れながら落ちる。fuse が揺れの位相、maxSpeed が落ちる速さの上限(px/秒)、u0 が落ち始めたか(0/1)
    public static let featherScript = 11
    /// 破片の印(砕けし光輪)。(u0, u1) を中心に、半径 maxSpeed の輪へ広がって回り、homeLeft 秒で自機へ突進する。
    /// u2 が最初の角度、turn が回る速さ(ラジアン/秒)、u3 が突進の速さ(px/秒)
    public static let shardScript = 12
    /// 閉じてくる輪の印(失楽園)。(u0, u1) を中心に、半径 radiusStart から u3 px/秒で縮む。u2 が最初の角度、turn が回る速さ、fuse 秒で消える
    public static let ringScript = 13
    /// 閉じてくる輪の最初の半径
    public static let ringStartRadius = 240.0
    /// 羽が減速する間(秒)と、1ステップごとの速さの倍率(1/60 秒あたり 0.93 を、1/120 秒の刻みに直したもの)
    static let featherDecelSeconds = 32.0 / 60
    static let featherDecay = (0.93 as Double).squareRoot()

    /// 御札の印(直角結界)。u0 秒で u1 ラジアン(符号つき)だけ向きを折り、速さを u3 倍にする。u2 > 0 なら u2 秒でもう一度、逆に折る。homeLeft が折った回数
    public static let foldScript = 14
    /// 揺れる弾の印(天気雨・千本鳥居の覚醒)。横の速さが sin(u0 + 経過フレーム × u1) × u2 (px/秒)。縦は変えない
    public static let swayScript = 15

    public var isRing: Bool { script == Bullet.ringScript }
    /// 回復の弾にできる、ふつうの弾か(光線・爆風・地雷・閉じる輪・竜王の弾などは除く)
    var canHeal: Bool { !isBeam && !isBlast && !isMine && !isRing && script < Bullet.dragonPlainScript && script != Bullet.featherScript && script != Bullet.shardScript }

    /// ほかの発射台を載せられる弾か(1.7.0): ふつうに飛ぶ弾だけ(光線・爆風・予告の印などは除く)
    public var canCarryRider: Bool { !isBeam && !isBlast && !isMine && !isRing && !isMark && !(30..<40).contains(script) }

    /// 左右の壁(と、floorBounce なら下の端)ではね返る。はね返る回数は共通
    mutating func wallBounce(width W: Double) {
        guard bounces > 0 else { return }
        if x < 0 { x = -x; vx = -vx; bounces -= 1 }
        else if x > W { x = 2 * W - x; vx = -vx; bounces -= 1 }
        if floorBounce && bounces > 0 && y > DanmakuConfig.height && vy > 0 {
            y = 2 * DanmakuConfig.height - y; vy = -vy; bounces -= 1
        }
        if ceilBounce && bounces > 0 && y < 0 && vy < 0 { y = -y; vy = -vy; bounces -= 1 }
    }

    /// 逆再生できる弾の印(ふつうの弾・止まる・分裂・時差・ブーメラン・巨大・蛇行・ジグザグ)。光線・爆風・地雷・ボスの技の弾は、そのまま撃つ
    static let reversibleScripts: Set<Int> = [0, 1, 2, 3, 5, 6, 9, 10]

    /// 逆再生にする(撃った直後に1回だけ。サーバーの fullsim.ts の reverseFlight と同じ計算)。
    /// 進む向きの先で画面の端に当たる所から、同じ速さで発射位置へ戻ってくる弾にする(途中の曲がり・加速などはしない)。
    /// 描いた軌道の弾は、最後の点から軌道を逆にたどる。reversed は、軌道を逆にした入れ物(同じ軌道の弾で使い回す)
    mutating func reverseFlight(width W: Double, height H: Double, reversed: (PathRef) -> PathRef) {
        if let f = follow {
            let n = f.ref.points.count / 2
            guard n >= 2, f.scale > 0 else { return }
            follow = PathFollow(ref: reversed(f.ref), ox: f.ox, oy: f.oy, cosR: f.cosR, sinR: f.sinR, scale: f.scale)
            revLeft = Double(n - 1) * PathData.step / f.scale
            age = 0
            let p = PathData.position(follow!.ref.points, at: 0)
            x = f.ox + f.cosR * p.x - f.sinR * p.y
            y = f.oy + f.sinR * p.x + f.cosR * p.y
            return
        }
        guard Bullet.reversibleScripts.contains(script) else { return }
        let sp = (vx * vx + vy * vy).squareRoot()
        guard sp >= 1 else { return }
        let ux = vx / sp, uy = vy / sp
        var d = Double.infinity
        if ux > 0 { d = min(d, (W - x) / ux) } else if ux < 0 { d = min(d, -x / ux) }
        if uy > 0 { d = min(d, (H - y) / uy) } else if uy < 0 { d = min(d, -y / uy) }
        guard d.isFinite, d > 0 else { return }
        x += ux * d; y += uy * d
        vx = -vx; vy = -vy
        revLeft = d / sp
    }

    /// 画面の左右を反転する(発射の線対称)。向きの符号を持つ動き(カーブ・蛇行・光線のなぎ払い・回る破片/輪)は、回る向きも反対にする
    mutating func mirrorX() {
        let w = DanmakuConfig.width
        x = w - x; vx = -vx
        switch script {
        case Bullet.beamScript: turn = -turn; gravity = -gravity   // スライドレーザーの横の速さも反対に
        case Bullet.boomerangScript, Bullet.weaveScript, Bullet.zigzagScript: turn = -turn
        case Bullet.shardScript, Bullet.ringScript: u0 = w - u0; u2 = Double.pi - u2; turn = -turn
        case Bullet.foldScript: u1 = -u1
        case Bullet.swayScript: if u3 != 1 { u2 = -u2 }
        case Bullet.holdScript: if u2 == 1 { u1 = -u1 } else { u1 = Double.pi - u1 }
        case Bullet.windScript, Bullet.curveScript, Bullet.dragonCurveScript: u0 = -u0
        case Bullet.orbitScript: u0 = w - u0; u2 = Double.pi - u2; u3 = -u3
        case Bullet.lateralScript: u0 = Double.pi - u0; u2 = -u2
        case Bullet.warpScript: u0 = Double.pi - u0
        case Bullet.wobbleScript, Bullet.hookScript: u0 = -u0
        case Bullet.kaiyuScript: u0 = w - u0; u2 = Double.pi - u2; turn = -turn
        case Bullet.whirlScript: u0 = w - u0; u2 = Double.pi - u2; turn = -turn
        case Bullet.pendulumScript: u0 = w - u0; u2 = Double.pi - u2; u3 = -u3
        default: break
        }
        if follow != nil { follow!.ox = w - follow!.ox }
    }
    /// 「くの字」で描くか。標準はどのパターンも丸。発射台で、くの字を選べる
    public var drawsAsBoomerang: Bool { look == 1 }
    /// 「棒」(細長いカプセル)で描くか(発射台の sh == 3。1.4.2 から。見た目だけ)
    public var drawsAsBar: Bool { look == 3 }
    /// 「丸」で描くか(発射台の sh == 2。見た目だけ)。テーマの弾の形(花びら・星など)や、じぶんの画像に関係なく、つやのある丸い玉で描く(1.6.3)
    public var drawsAsRound: Bool { look == 2 }

    /// チャージビームの印(script)。ビームは動かず、x, y が出る場所、vx, vy が向き(長さ1)、
    /// bounces が「まだ当たれるか」(1本のビームで当たるのは1回だけ)、age が出てからの経過秒。
    /// なぎ払いレーザーは、turn が撃っている間に首を振る速さ(ラジアン/秒)、homeLeft が撃つ時間(秒。0 なら標準)
    public static let beamScript = 4
    /// ブーメランの印。homeLeft 秒の間、turn(ラジアン/秒)で向きを回す(追尾ではなく、決まった弧を描く)
    public static let boomerangScript = 5
    /// 巨大弾の印。動きはふつうの弾と同じで、当たる範囲だけが広い
    public static let giantScript = 6
    /// 地雷の印。homeLeft 秒進んで止まり、出てから fuse 秒で爆発する(爆風と弾の輪になって消える)
    public static let mineScript = 7
    /// 爆風の印(隕石・地雷の爆発)。動かない。fuse 秒は予告だけで、そのあと blastActive 秒だけ、半径 radius の円が当たる。
    /// bounces が「まだ当たれるか」(1つの爆風で当たるのは1回だけ)
    public static let blastScript = 8
    /// 蛇行の印。turn(ラジアン/秒)で向きを回し続け、fuse 秒ごとに回す向きを左右に切り替える(homeLeft は次の切り替えまでの秒)
    public static let weaveScript = 9
    /// ジグザグの印。fuse 秒ごとに、向きを turn(ラジアン)だけカクッと折り、次は逆に折る(homeLeft は次に折るまでの秒)
    public static let zigzagScript = 10

    public static func blast(x: Double, y: Double, radius: Double, warn: Double, color: Int) -> Bullet {
        var b = Bullet(x: x, y: y, vx: 0, vy: 0, color: color, bounces: 1, script: blastScript)
        b.radius = radius
        b.fuse = warn
        return b
    }

    public var isBlast: Bool { script == Bullet.blastScript }
    public var isMine: Bool { script == Bullet.mineScript }
    /// 爆風が当たる(予告が終わった)ところか
    public var blastActive: Bool { isBlast && age >= fuse }
    /// 地雷が止まっているか(点滅の表示に使う)
    public var mineStopped: Bool { isMine && age >= homeLeft }

    /// 爆風が (px, py) に当たるか(1つで1回だけ)
    public func blastHits(_ px: Double, _ py: Double) -> Bool {
        guard blastActive, bounces > 0 else { return false }
        let dx = px - x, dy = py - y
        let r = radius + DanmakuConfig.hitRadius
        return dx * dx + dy * dy < r * r
    }

    /// 自機に当たる距離の2乗(弾の種類と広さで変わる)
    public var hitDistanceSquared: Double {
        let base = baseHitDistanceSquared
        if scale == 1 { return base }
        // 弾の大きさ(1.6.2 から): 当たる距離 = 弾の半径 + 自機の半径。倍率を掛けるのは弾の半径だけ(自機の大きさは変わらない)。
        // 1.6.1 までは自機の分まで掛けていて、小さい弾は触れて見えても当たらず、大きい弾は離れて見えても当たった。サーバーの hitDistanceSquared と同じ順で計算する
        let r = (base.squareRoot() - BulletLook.playerRadius) * scale + BulletLook.playerRadius
        return r * r
    }
    private var baseHitDistanceSquared: Double {
        if isGiant { return DanmakuConfig.giantHitRadiusSquared }
        if radius > 0 { let r = radius + DanmakuConfig.hitRadius; return r * r }
        if let r = BulletLook.hitDistance(look) { return r * r }
        return DanmakuConfig.hitRadiusSquared
    }

    /// かする距離の 2 乗。ふつうの弾は 18px。巨大弾や膨らむ泡は当たり判定が大きいので、その分だけ広げる(でないと、かする前に当たってしまう)
    public var grazeDistanceSquared: Double {
        if scale == 1 && !isGiant && radius == 0 && look < BulletLook.firstSpecial { return DanmakuConfig.grazeRadiusSquared }
        let r = hitDistanceSquared.squareRoot() + DanmakuConfig.grazeMargin
        return r * r
    }

    /// length は光線の長さ(0 なら画面の外まで)。長さのあるビームは、maxSpeed に長さを入れる
    public static func beam(x: Double, y: Double, angle a: Double, color: Int, sweep: Double = 0, fireTime: Double = 0, length: Double = 0) -> Bullet {
        Bullet(x: x, y: y, vx: cos(a), vy: sin(a), color: color, turn: sweep, homeLeft: fireTime, maxSpeed: length, bounces: 1, script: beamScript)
    }
    /// 画面に描く光線の長さ
    public var beamLength: Double { maxSpeed > 0 ? maxSpeed : 900 }

    public var isGiant: Bool { script == Bullet.giantScript }
    /// ビームを撃っている時間(秒)
    public var beamFireTime: Double { homeLeft > 0 ? homeLeft : DanmakuConfig.beamFire }

    public var isBeam: Bool { script == Bullet.beamScript }
    /// ビームが撃たれている(当たる)ところか。ためている間は当たらない
    public var beamFiring: Bool { isBeam && age >= charge }
    /// ためている間の進み具合(0〜1)
    public var beamChargeProgress: Double { isBeam ? min(1, age / charge) : 0 }

    /// ビームが (px, py) に当たるか。光線は出る場所から向きのほうへ、画面の外まで伸びる
    public func beamHits(_ px: Double, _ py: Double) -> Bool {
        guard beamFiring, bounces > 0 else { return false }
        let rx = px - x, ry = py - y
        let along = rx * vx + ry * vy
        let d2: Double
        if along < 0 { d2 = rx * rx + ry * ry }
        else if maxSpeed > 0 && along > maxSpeed {
            // 長さのある光線は、先の端より向こうには届かない
            let ex = px - (x + vx * maxSpeed), ey = py - (y + vy * maxSpeed)
            d2 = ex * ex + ey * ey
        } else { d2 = rx * rx + ry * ry - along * along }
        let base = radius > 0 ? radius * radius : DanmakuConfig.beamHitRadiusSquared
        return d2 < (scale == 1 ? base : base * (scale * scale))   // 弾の大きさで、光線の太さも変わる
    }

    /// 分裂弾がはじけたときに散る小さな弾(進んでいた向きから、均等な角度で)。
    /// 地雷のときは、爆風と、まわりに散る弾の輪
    public func fragments() -> [Bullet] {
        if script == Bullet.branchScript { return branchChildren() }
        if script == Bullet.proximityScript { return proximityChildren() }
        if isMine {
            let speed = (vx * vx + vy * vy).squareRoot()
            let base = atan2(vy, vx)
            let n = burstN > 0 ? burstN : DanmakuConfig.mineRing
            var out = [Bullet.blast(x: x, y: y, radius: DanmakuConfig.mineBlastRadius, warn: 0, color: color)]
            for j in 0..<n {
                let a = base + Double(j) * 2 * Double.pi / Double(n)
                var c = Bullet(x: x, y: y, vx: cos(a) * speed, vy: sin(a) * speed, color: color)
                inherit(into: &c)
                out.append(c)
            }
            return out
        }
        let speed = (vx * vx + vy * vy).squareRoot() * DanmakuConfig.splitSpeed
        let base = atan2(vy, vx)
        let n = burstN > 0 ? burstN : DanmakuConfig.splitCount
        return (0..<n).map { j in
            let a = base + Double(j) * 2 * Double.pi / Double(n)
            var c = Bullet(x: x, y: y, vx: cos(a) * speed, vy: sin(a) * speed, color: color)
            inherit(into: &c)
            return c
        }
    }
}

/// 弾の1ステップの結果。burst は、分裂弾がはじけて消えたこと(散った小さな弾は fragments() で作る)、
/// gone は、撃ち終わったチャージビームが消えたこと
public enum BulletMotion: Sendable { case alive, burst, gone }

extension Bullet {
    /// 1ステップ分の弾の動き(時間で変わる動き・追尾・加速・移動・壁での反射)。ゲーム本体、ショップの見本、
    /// エディタのプレビューが、同じ計算を使う。画面の外に出たか、自機に当たったかは、呼ぶ側で調べる
    public mutating func advance(dt: Double, width W: Double, playerX: Double, playerY: Double) -> BulletMotion {
        if revLeft > 0 {
            // 逆再生: 画面の端から、発射台へまっすぐ戻る(描いた軌道の弾は、軌道を逆にたどる)。戻り着いたら消える
            revLeft -= dt
            if revLeft <= 0 { return .gone }
            age += dt
            if let f = follow {
                let p = PathData.position(f.ref.points, at: age * f.scale)
                x = f.ox + f.cosR * p.x - f.sinR * p.y
                y = f.oy + f.sinR * p.x + f.cosR * p.y
            } else {
                x += vx * dt; y += vy * dt
            }
            return .alive
        }
        if let f = follow {
            // 描いた軌道の上を、時間に沿って進む(速さや向きの変化は、軌道そのもので決まる)
            age += dt
            let p = PathData.position(f.ref.points, at: age * f.scale)
            x = f.ox + f.cosR * p.x - f.sinR * p.y
            y = f.oy + f.sinR * p.x + f.cosR * p.y
            return .alive
        }
        if isBeam {
            // チャージビームは動かない。ためて、撃って、消える。なぎ払いは、撃っている間だけ首を振る
            age += dt
            if age >= charge + beamFireTime { return .gone }
            if u0 > 0 && age < u0 {
                // 照準: ためている間、自機のほうへなめらかに向きを合わせる(u0 秒で固定)
                let want = atan2(playerY - y, playerX - x)
                let cur = atan2(vy, vx)
                var diff = want - cur
                while diff > Double.pi { diff -= 2 * Double.pi }
                while diff < -Double.pi { diff += 2 * Double.pi }
                let na = cur + diff * Bullet.lockLerp
                vx = cos(na); vy = sin(na)
            }
            if turn != 0 && age >= charge {
                let na = atan2(vy, vx) + turn * dt
                vx = cos(na); vy = sin(na)
            }
            // スライドレーザー(パック4): 撃っている間、横に動く(gravity が横の速さ)
            if gravity != 0 && age >= charge { x += gravity * dt }
            return .alive
        }
        if isBlast {
            // 爆風: 動かない。予告(fuse 秒)のあと、少しの間だけ当たって消える
            age += dt
            return age >= fuse + DanmakuConfig.blastActive ? .gone : .alive
        }
        if isMine {
            // 地雷: 決まった時間だけ進んで止まり、時間が来たら爆発する
            age += dt
            if age >= fuse { return .burst }
            if age < homeLeft { x += vx * dt; y += vy * dt }
            return .alive
        }
        if script == Bullet.featherScript {
            // 羽: 減速して止まり、そのあと左右に揺れながら、だんだん速く落ちる
            age += dt
            if age < Bullet.featherDecelSeconds {
                vx *= Bullet.featherDecay; vy *= Bullet.featherDecay
            } else {
                if u0 == 0 { u0 = 1; vx = 0; vy = 12 }
                vy = min(vy + 180 * dt, maxSpeed)
                vx = sin((age * 60 + fuse) * 0.07) * 54
            }
            x += vx * dt; y += vy * dt
            return .alive
        }
        if script == Bullet.shardScript {
            // 破片: 光輪から輪の形に広がり、回って、時間が来た順に自機へ突進する
            age += dt
            if age >= homeLeft {
                let a = atan2(playerY - y, playerX - x)
                vx = cos(a) * u3; vy = sin(a) * u3
                script = 0; turn = 0; homeLeft = 0; maxSpeed = 0
                return .alive
            }
            let q = 1 - min(1, age / 0.4)
            let e = 1 - q * q * q
            let ang = u2 + turn * max(0, age - 0.4)
            x = u0 + cos(ang) * maxSpeed * e
            y = u1 + sin(ang) * maxSpeed * e * 0.8
            return .alive
        }
        if script >= Bullet.sheepLambScript, let m = advanceSheepScript(dt: dt, playerX: playerX, playerY: playerY) { return m }
        if script >= Bullet.markScript, let m = advancePack4Script(dt: dt, playerX: playerX, playerY: playerY) { return m }
        if script >= Bullet.dashScript, let m = advancePack3Script(dt: dt) { return m }
        if script >= Bullet.dragonPlainScript, let m = advanceDragonScript(dt: dt) { return m }
        if let m = advanceBossScript(dt: dt, playerX: playerX, playerY: playerY) { return m }
        if script == Bullet.foldScript {
            // 御札: 決まった時間で直角に折れる(覚醒すると、もう一度逆に折れてジグザグになる)
            age += dt
            if homeLeft == 0 && age >= u0 {
                let sp = (vx * vx + vy * vy).squareRoot() * u3
                let na = atan2(vy, vx) + u1
                vx = cos(na) * sp; vy = sin(na) * sp
                homeLeft = 1
            } else if homeLeft == 1 && u2 > 0 && age >= u2 {
                let sp = (vx * vx + vy * vy).squareRoot()
                let na = atan2(vy, vx) - u1
                vx = cos(na) * sp; vy = sin(na) * sp
                homeLeft = 2
            }
            x += vx * dt; y += vy * dt
            return .alive
        }
        if script == Bullet.swayScript {
            // 揺れる弾: 横に揺れながら、まっすぐ落ちる
            age += dt
            // u3: 0 = 横が sin で揺れる / 1 = 縦が cos で揺れる(横は一定) / 2 = 横が cos で揺れる(波打つ列)
            switch u3 {
            case 1: vy = cos(u0 + age * 60 * u1) * u2
            case 2: vx = cos(u0 + age * 60 * u1) * u2
            default: vx = sin(u0 + age * 60 * u1) * u2
            }
            x += vx * dt; y += vy * dt
            return .alive
        }
        if script == Bullet.ringScript {
            // 閉じてくる輪: 中心へ向かって縮む(回る輪もある)。中心に着いたら消える
            age += dt
            if age >= fuse { return .gone }
            let rad = Bullet.ringStartRadius - u3 * age
            let ang = u2 + turn * age
            x = u0 + cos(ang) * rad
            y = u1 + sin(ang) * rad
            return .alive
        }
        if script == Bullet.weaveScript || script == Bullet.zigzagScript {
            let speed = (vx * vx + vy * vy).squareRoot()
            if script == Bullet.weaveScript {
                // 蛇行: なめらかに曲がり続け、決まった時間ごとに曲がる向きを逆にする
                if homeLeft <= 0 { turn = -turn; homeLeft += fuse }
                let na = atan2(vy, vx) + turn * dt
                vx = cos(na) * speed; vy = sin(na) * speed
                homeLeft -= dt
            } else {
                // ジグザグ: 決まった時間ごとに、カクッと向きを折る(次は逆に)
                homeLeft -= dt
                if homeLeft <= 0 {
                    let na = atan2(vy, vx) + turn
                    vx = cos(na) * speed; vy = sin(na) * speed
                    turn = -turn
                    homeLeft += fuse
                }
            }
            x += vx * dt; y += vy * dt
            wallBounce(width: W)
            return .alive
        }
        if script == Bullet.boomerangScript {
            // ブーメラン: 決まった時間だけ、同じ速さのまま向きを回して、弧を描いて戻ってくる
            if homeLeft > 0 {
                let na = atan2(vy, vx) + turn * dt
                let speed = (vx * vx + vy * vy).squareRoot()
                vx = cos(na) * speed
                vy = sin(na) * speed
                homeLeft -= dt
            }
            x += vx * dt; y += vy * dt
            wallBounce(width: W)
            return .alive
        }
        var frozen = false
        if script != 0 {
            age += dt
            switch script {
            case 1:
                if age >= DanmakuConfig.stopGoMove + DanmakuConfig.stopGoHold {
                    // 止まっていた弾が、自機に向かって、少し速く飛び出す
                    let speed = (vx * vx + vy * vy).squareRoot() * DanmakuConfig.stopGoBoost
                    let a = atan2(playerY - y, playerX - x)
                    vx = cos(a) * speed; vy = sin(a) * speed
                    script = 0
                } else if age >= DanmakuConfig.stopGoMove { frozen = true }
            case 2:
                if age >= DanmakuConfig.splitAfter { return .burst }
            case 3:
                if age >= DanmakuConfig.timedHold { script = 0 } else { frozen = true }
            default:
                break   // 巨大弾など、時間で動きが変わらない印
            }
        }
        if homeLeft > 0 {
            // 追尾: 速さはそのまま、向きだけを、1ステップあたり turn*dt まで自機のほうへ回す
            let want = atan2(playerY - y, playerX - x)
            let cur = atan2(vy, vx)
            var diff = want - cur
            while diff > Double.pi { diff -= 2 * Double.pi }
            while diff < -Double.pi { diff += 2 * Double.pi }
            let maxTurn = turn * dt
            let na = cur + min(maxTurn, max(-maxTurn, diff))
            let speed = (vx * vx + vy * vy).squareRoot()
            vx = cos(na) * speed
            vy = sin(na) * speed
            homeLeft -= dt
        }
        if accel != 0 {
            let speed = (vx * vx + vy * vy).squareRoot()
            if speed < maxSpeed {
                // 上限を超えないように、増やす割合を頭打ちにする
                let g = min(1 + accel * dt, maxSpeed / speed)
                vx *= g; vy *= g
            }
        }
        if gravity != 0 { vy += gravity * dt }
        if grow != 0 { radius = min(growMax, radius + grow * dt) }
        if !frozen { x += vx * dt; y += vy * dt }
        wallBounce(width: W)
        return .alive
    }
}

/// 1ステップ分の自機移動量。単位は 0.25 論理px（リプレイに入れるため整数にしてある）
public struct Move: Equatable, Sendable {
    public static let unit = 0.25
    public var dx: Int8
    public var dy: Int8
    public init(dx: Int8 = 0, dy: Int8 = 0) { self.dx = dx; self.dy = dy }
    public static let zero = Move()
}

public enum Outcome: Equatable, Sendable {
    case playing, cleared, hit, timeUp
}

public enum Emit {
    /// キャラクターのボスの大きさの倍率。技の弾が出る場所(手・砲台など、ボスの中心からのずれ)を、この倍率で広げる・縮める。
    /// ゲームの計算がボスの技を撃つ間だけ変える(ほかは 1)。計算はスレッドごとに独立して動くので、スレッドごとに持つ
    public static var anchorScale: Double {
        get { (Thread.current.threadDictionary[anchorKey] as? Double) ?? 1 }
        set { if newValue == 1 { Thread.current.threadDictionary.removeObject(forKey: anchorKey) } else { Thread.current.threadDictionary[anchorKey] = newValue } }
    }
    private static let anchorKey = "danmaku.emit.anchorScale"
    /// 試作の `emit` と同じ。弾数は 1600 で頭打ち（乱数は上限でも消費する）
    /// awakened は、ボスが覚醒した状態か(堕天使の技が強くなる)。salt は、ステージごとに決まる数(失楽園の抜け道を決める)
    /// 弾を出す。mir == 1 のときは、画面の左右を反転した世界で撃って、出た弾を左右反転して戻す
    /// (自機を狙う弾は、本物の自機に向かう。回る向き・カーブの向きは反対になる)
    public static func emit(_ m: Emitter, shot k: Int, cx: Double, cy: Double, px: Double, py: Double,
                     rng: inout Mulberry32, into out: inout [Bullet], awakened: Bool = false, salt: UInt32 = 0) {
        guard m.mir == 1 else {
            emitCore(m, shot: k, cx: cx, cy: cy, px: px, py: py, rng: &rng, into: &out, awakened: awakened, salt: salt)
            return
        }
        let w = DanmakuConfig.width
        let before = out.count
        emitCore(m, shot: k, cx: w - cx, cy: cy, px: w - px, py: py, rng: &rng, into: &out, awakened: awakened, salt: salt)
        for j in before..<out.count { out[j].mirrorX() }
    }

    static func emitCore(_ m: Emitter, shot k: Int, cx: Double, cy: Double, px: Double, py: Double,
                     rng: inout Mulberry32, into out: inout [Bullet], awakened: Bool = false, salt: UInt32 = 0) {
        let sp = m.v * 60
        let n = max(1, m.c)
        let deg = Double.pi / 180
        let off = Double(m.a) * deg   // パターン全体を回す角度
        func add(_ x: Double, _ y: Double, _ a: Double) {
            if out.count < DanmakuConfig.maxBullets {
                out.append(Bullet(x: x, y: y, vx: cos(a) * sp, vy: sin(a) * sp, color: m.k))
            }
        }
        switch m.t {
        case .ring, .spiral:
            for j in 0..<n { add(cx, cy, Double(j) * 2 * Double.pi / Double(n) + Double(k) * m.r * deg + off) }
        case .aim:
            let b = atan2(py - cy, px - cx) + off
            for j in 0..<n {
                add(cx, cy, b + (n > 1 ? (Double(j) / Double(n - 1) - 0.5) * m.r * deg : 0))
            }
        case .rain:
            for _ in 0..<n {
                let x = rng.next() * DanmakuConfig.width
                let a = Double.pi / 2 + (rng.next() - 0.5) * 0.3
                add(x, -8, a)
            }
        case .homing:
            // 最初は自機の方向へ。複数のときは少しずつ角度をずらして出す。曲がる速さは r で決める(大きいほど急に曲がる)
            let b = atan2(py - cy, px - cx) + off
            let turn = max(25.0, abs(m.r) * 2.0) * deg
            for j in 0..<n {
                let a = b + (Double(j) - Double(n - 1) / 2) * 0.35
                if out.count < DanmakuConfig.maxBullets {
                    out.append(Bullet(x: cx, y: cy, vx: cos(a) * sp, vy: sin(a) * sp, color: m.k, turn: turn, homeLeft: DanmakuConfig.homingSeconds))
                }
            }
        case .flower, .star, .heart:
            // 輪の形の弾幕: 角度ごとに速さを変えて、花・星・ハートの輪郭をつくる(r は、1回ごとの回転)
            let rot = Double(k) * m.r * deg
            for j in 0..<n {
                let th = Double(j) * 2 * Double.pi / Double(n) + rot + off
                let rel = th - rot - off     // 形は、回転とは別に決める(回転させると、形ごと回る)
                let f: Double
                switch m.t {
                case .flower: f = 0.4 + 0.6 * abs(cos(2.5 * rel))
                case .star:
                    let u = (rel * 5 / (2 * Double.pi)).truncatingRemainder(dividingBy: 1)
                    let ph = u < 0 ? u + 1 : u
                    f = 0.45 + 0.55 * abs(ph - 0.5) * 2
                default:
                    let q = -rel
                    let sq = abs(cos(q)).squareRoot()
                    let rr = (2 - 2 * sin(q) + sin(q) * sq / (sin(q) + 1.4)) / 4
                    f = 0.15 + 0.85 * max(0, min(1, rr))
                }
                let a = th
                if out.count < DanmakuConfig.maxBullets {
                    out.append(Bullet(x: cx, y: cy, vx: cos(a) * sp * f, vy: sin(a) * sp * f, color: m.k))
                }
            }
        case .beam:
            // 自機に向けて、速さをずらした弾を一直線に出す(c 個)。r は、狙いのずれ(度)
            let b = atan2(py - cy, px - cx) + off + m.r * deg * 0.2
            for j in 0..<n {
                let f = 1 + Double(j) * 0.18
                if out.count < DanmakuConfig.maxBullets {
                    out.append(Bullet(x: cx, y: cy, vx: cos(b) * sp * f, vy: sin(b) * sp * f, color: m.k))
                }
            }
        case .cross:
            // 上下左右の4方向。1方向あたり c/4 個(最低1個)が、速さをずらして列になる。r は、1回ごとの回転
            let per = max(1, n / 4)
            let rot = Double(k) * m.r * deg
            for arm in 0..<4 {
                let a = Double(arm) * Double.pi / 2 + rot + off
                for j in 0..<per {
                    let f = 1 + Double(j) * 0.25
                    if out.count < DanmakuConfig.maxBullets {
                        out.append(Bullet(x: cx, y: cy, vx: cos(a) * sp * f, vy: sin(a) * sp * f, color: m.k))
                    }
                }
            }
        case .accel:
            let b = atan2(py - cy, px - cx) + off
            for j in 0..<n {
                let a = b + (n > 1 ? (Double(j) / Double(n - 1) - 0.5) * m.r * deg : 0)
                if out.count < DanmakuConfig.maxBullets {
                    out.append(Bullet(x: cx, y: cy, vx: cos(a) * sp * 0.3, vy: sin(a) * sp * 0.3, color: m.k, accel: 0.9, maxSpeed: sp * 2))
                }
            }
        case .bounce:
            let b = atan2(py - cy, px - cx) + off
            for j in 0..<n {
                let a = b + (n > 1 ? (Double(j) / Double(n - 1) - 0.5) * m.r * deg : 0)
                if out.count < DanmakuConfig.maxBullets {
                    out.append(Bullet(x: cx, y: cy, vx: cos(a) * sp, vy: sin(a) * sp, color: m.k, bounces: 2))
                }
            }
        case .stopgo, .split:
            let b = atan2(py - cy, px - cx) + off
            for j in 0..<n {
                let a = b + (n > 1 ? (Double(j) / Double(n - 1) - 0.5) * m.r * deg : 0)
                if out.count < DanmakuConfig.maxBullets {
                    out.append(Bullet(x: cx, y: cy, vx: cos(a) * sp, vy: sin(a) * sp, color: m.k, script: m.t == .stopgo ? 1 : 2))
                }
            }
        case .timed:
            for j in 0..<n {
                let a = Double(j) * 2 * Double.pi / Double(n) + Double(k) * m.r * deg + off
                if out.count < DanmakuConfig.maxBullets {
                    out.append(Bullet(x: cx, y: cy, vx: cos(a) * sp, vy: sin(a) * sp, color: m.k, script: 3))
                }
            }
        case .sideL, .sideR:
            // 左右の端から横切る。高さはばらばら(自機の初期位置より少し上まで)。r はばらつきの角度(±)
            let toRight = m.t == .sideL
            let x0 = toRight ? -8.0 : DanmakuConfig.width + 8
            let spread = abs(m.r) * deg
            let band = m.heightBand
            for _ in 0..<n {
                // 高さの範囲(標準は上から 78% まで。1.4.2 から、画面全体・下半分も選べる)
                let y = m.yr == nil ? rng.next() * DanmakuConfig.height * 0.78 : DanmakuConfig.height * (band.lo + rng.next() * band.span)
                let a = (toRight ? 0.0 : Double.pi) + (rng.next() - 0.5) * 2 * spread
                add(x0, y, a)
            }
        case .corner:
            // 四隅(下の2つは、自機に近すぎないよう画面の6割の高さ)から自機に向けて、r 度の扇状に撃つ
            let w = DanmakuConfig.width, h = DanmakuConfig.height
            let corners: [(Double, Double)] = [(-8, -8), (w + 8, -8), (-8, h * 0.6), (w + 8, h * 0.6)]
            for (ox, oy) in corners {
                let b = atan2(py - oy, px - ox)
                for j in 0..<n {
                    add(ox, oy, b + (n > 1 ? (Double(j) / Double(n - 1) - 0.5) * m.r * deg : 0))
                }
            }
        case .sweep:
            let b = Double.pi / 2 + sin(Double(k) * 0.25) * m.r * deg + off   // 向き(off)は 1.7.0 から
            for j in 0..<n {
                add(cx, cy, b + (n > 1 ? (Double(j) / Double(n - 1) - 0.5) * 0.5 : 0))
            }
        case .custom:
            // 弾幕作成モードで描いた軌道を、n 個、均等に回して出す。r は 1回ごとの回転、v は進む速さの倍率(2 で描いたとおり)
            guard let pts = PathData.sanitized(m.path) else { break }
            let ref = PathRef(pts)
            for j in 0..<n {
                let a = Double(j) * 2 * Double.pi / Double(n) + Double(k) * m.r * deg + off
                if out.count < DanmakuConfig.maxBullets {
                    // 軌道の始まりが発射台から離れていれば(1.7.0)、最初からそこに出す(発射台の上に一瞬出ないように)
                    out.append(Bullet(x: cx + pts[0] * cos(a) - pts[1] * sin(a), y: cy + pts[0] * sin(a) + pts[1] * cos(a), vx: 0, vy: 0, color: m.k,
                                      follow: PathFollow(ref: ref, ox: cx, oy: cy, cosR: cos(a), sinR: sin(a), scale: m.v / 2)))
                }
            }
        case .dragonBreath, .dragonRaid, .dragonGale, .dragonInhale, .dragonGlide, .dragonRoar, .dragonQuake, .dragonTail, .dragonRampage, .dragonEnd,
             .sheepCount, .sheepDoze, .sheepFlip, .sheepClouds, .sheepOmen, .sheepKuji, .sheepMochi, .sheepKoma, .sheepRoll, .sheepDawn:
            // 竜王の技は、弾を出すだけではない(本体の動き・範囲攻撃)。Simulation が DragonState で動かす(Dragon.swift)
            break
        case .dragonWings, .dragonGeyser, .dragonClaw, .dragonTwister, .dragonJaws:
            emitDragonFree(m, shot: k, cx: cx, cy: cy, px: px, py: py, rng: &rng, into: &out)
        case .santaGift, .santaBell, .santaCane, .santaTree, .santaDelivery:
            emitSanta(m, shot: k, cx: cx, cy: cy, px: px, py: py, rng: &rng, into: &out, awakened: awakened, salt: salt)
        case .hireSukui, .hireYoyo, .hireHanabi, .hireRipple, .hireKaiyu:
            emitHire(m, shot: k, cx: cx, cy: cy, px: px, py: py, rng: &rng, into: &out, awakened: awakened, salt: salt)
        case .puniPoyon, .puniShower, .puniKorokoro, .puniPurupuru, .puniOsusowake:
            emitPuni(m, shot: k, cx: cx, cy: cy, px: px, py: py, rng: &rng, into: &out, awakened: awakened, salt: salt)
        case .mechLockOn, .mechMissiles, .mechGatling, .mechGrid, .mechOverload:
            emitMech(m, shot: k, cx: cx, cy: cy, px: px, py: py, rng: &rng, into: &out, awakened: awakened, salt: salt)
        case .witchAbyss, .witchBubbles, .witchTentacles, .witchMaelstrom, .witchInk:
            emitWitch(m, shot: k, cx: cx, cy: cy, px: px, py: py, rng: &rng, into: &out, awakened: awakened, salt: salt)
        case .reaperScythe, .reaperSouls, .reaperChains, .reaperDeadline, .reaperRiver:
            emitReaper(m, shot: k, cx: cx, cy: cy, px: px, py: py, rng: &rng, into: &out, awakened: awakened, salt: salt)
        case .iceCage, .iceIcicles, .iceBlizzard, .iceFreeze, .iceMirror:
            emitIceQueen(m, shot: k, cx: cx, cy: cy, px: px, py: py, rng: &rng, into: &out, awakened: awakened, salt: salt)
        case .kitsuneLanterns, .kitsuneBarrier, .kitsuneSunshower, .kitsuneTorii, .kitsuneDance:
            emitKitsune(m, shot: k, cx: cx, cy: cy, px: px, py: py, rng: &rng, into: &out, awakened: awakened, salt: salt)
        case .radialLaser, .lightning, .carpetBomb, .dashShot, .implode, .pincer, .whirlwind, .bounceBall, .needle, .trackLaser, .blinkShot:
            emitPack3(m, shot: k, cx: cx, cy: cy, px: px, py: py, rng: &rng, into: &out)
        case .zoneRain, .encircle, .slideLaser, .uprising, .pinball, .wrapShot, .trailDrop, .stepShot, .pendulum, .constellation, .proximity:
            emitPack4(m, shot: k, cx: cx, cy: cy, px: px, py: py, rng: &rng, into: &out)
        case .needleRing, .needleRain, .needleChase, .needleSpiral, .wideBeam, .twinBeam, .spinBeam, .fanBeam:
            emitPack5(m, shot: k, cx: cx, cy: cy, px: px, py: py, rng: &rng, into: &out)
        case .angelTwin, .angelFeather, .angelHalo, .angelCross, .angelParadise:
            emitFallenAngel(m, shot: k, cx: cx, cy: cy, px: px, py: py, rng: &rng, into: &out, awakened: awakened, salt: salt)
        default:
            // 広告で解放するパターン: 弾の出し方の表に従う
            if let r = m.t.recipe { emitRecipe(r, m, shot: k, cx: cx, cy: cy, px: px, py: py, off: off, sp: sp, n: n, rng: &rng, into: &out) }
        }
    }
}

/// ステージのシミュレーション。計算だけを行い、描画には一切依存しない
public struct Simulation {
    public let stage: Stage
    public private(set) var tick = 0
    /// ゲーム内時間。READY 中は負。試作と同じく 1/120 を足していく
    public private(set) var t = -DanmakuConfig.readySeconds
    public internal(set) var player = Point(x: DanmakuConfig.width / 2, y: DanmakuConfig.height * 0.85)
    public internal(set) var bullets: [Bullet] = []
    public private(set) var shots: [PlayerShot] = []
    public let shotType: ShotType
    public private(set) var hp: Int
    /// ボスに与えたダメージの合計(ボス戦でも数える)
    public private(set) var damageDealt = 0
    public private(set) var phase = 1
    /// 「第N段階」表示の残り秒数
    public private(set) var banner = 0.0
    public private(set) var flash = 0.0
    public internal(set) var outcome = Outcome.playing
    /// 被弾を無視する。UI テスト専用（アプリ側は DEBUG ビルドでしか立てない）
    public var invincible = false
    /// 復活直後の無敵が切れるステップ
    public internal(set) var shieldUntilTick = 0
    /// 自機の耐久(ライフ制のときはライフの数、HP 制のときは HP)
    public let lifeMode: LifeMode
    public let lifeMax: Int
    public internal(set) var lifeLeft: Int
    /// 被弾の直後に残りを数える表示用(秒)。画面のひらめきに使う
    public internal(set) var hitFlash = 0.0
    /// ボスを倒した回数と、直近の撃破の場所・演出(画面の演出に使う。計算には関わらない)
    public private(set) var defeats = 0
    public private(set) var lastDefeatPosition = Point(x: 0, y: 0)
    /// 落ちてくる1UP(連戦で、1UP を付けたボスを倒したとき)。拾うか画面の下へ消えるまで残る(場面をまたいでも残る)
    public private(set) var oneUpItem: Point?
    /// 取った1UP の数(画面で、取った音を鳴らすため)
    public private(set) var oneUpsTaken = 0
    /// 回復の弾を取った回数(画面の演出用)
    public private(set) var healsTaken = 0
    /// 自機を追うボスの、中心からの横のずれ(px。1.6.0)。場面の始めに 0
    public private(set) var bossChaseDX = 0.0
    public private(set) var lastDefeatEffect = DefeatEffect.standard
    /// スワイプ弾幕: かすった弾の数(合計)と、直前の 1 ステップでかすった弾。ビーム・爆風はかすりの対象にしない
    public private(set) var grazeCount = 0
    public private(set) var grazedThisStep: [Bullet] = []
    /// かすりを数えるか。早送りの間は止める(止まっている自機のそばを通った分は、数えない)
    public var countsGrazes = true

    /// 自機がショットを撃つか(スワイプ弾幕では撃たない)
    private let firesShots: Bool
    /// ランダムの狙い方(Emitter.aim == 2)の並びを決める月(Simulation.month(of:))。同じ月のあいだは毎回同じ
    public let month: Int
    /// ランダムの狙い方の発射台ごとの乱数(場面の始めに作り直す。ほかの発射台の弾の並びは変えない)
    private var aimRng: [Mulberry32] = []
    private var cooldown = 0.0
    /// 失楽園の抜け道など、ステージごとに決まる数(ステージのシード)
    private let salt: UInt32
    var rng: Mulberry32
    /// 竜王の状態(竜王のステージだけで使う。Dragon.swift)
    public internal(set) var dragon = DragonState()
    private var next: [Double]
    private var shotCount: [Int]
    /// 倒せる雑魚の残りの体力(発射台ごと。雑魚がいない・倒せない発射台は 0)。0 になった雑魚の発射台は、その場面では撃たない
    public private(set) var mookHP: [Int] = []
    /// 雑魚に弾が当たった光(発射台ごと。見た目だけ)
    public private(set) var mookFlash: [Double] = []
    /// 場面の一覧と、いまの場面。連戦以外は、ステージ全体が「場面1つ」
    private let specs: [WaveSpec]
    public private(set) var waveIndex = 0
    /// いまの場面が始まった時刻(t)。最初の場面は 0(ステージの開始)。連戦の途中では、切り替えの時間のあとになる
    private var waveStart = 0.0

    /// ライフ制で1つ失ったあとの無敵の長さ(秒)
    static let lifeShieldSeconds = 2.0

    static let bossMoves: [(a: Double, w: Double)] = [(0, 0), (0.25, 0.6), (0.32, 1.3)]

    /// ボスの動きの種類の数。0=止まる(キャラクターのボスは、その場でゆらゆら) 1=横にゆっくり 2=横にはやい 3=上下 4=円 5=8の字 6=ワープ(決まった場所へすっと移る)
    /// 7〜10 は逆向き。11=動かない(1.5.6〜。キャラクターのボスも、ゆれずに止まる。needs: 13)
    public static let bossMoveCount = 13
    /// 完全に止まる動き(1.5.6〜)
    public static let stillMove = 11
    /// 自機を追う(1.6.0〜。有料): 画面の上で、自機の真上へ向かって横に動く。needs: 14
    public static let chaseMove = 12
    /// 自機を追うボスの、横の速さ(px/秒)と、中心から動ける幅(px)
    public static let bossChaseSpeed = 70.0
    public static let bossChaseRange = 140.0

    /// ワープの移動先(画面の幅・高さに対する割合)。4 秒ごとに次の場所へ、最後の 0.6 秒でなめらかに移る
    static let warpPoints: [(x: Double, y: Double)] = [(0.5, 0.18), (0.22, 0.26), (0.78, 0.16), (0.35, 0.12), (0.68, 0.30), (0.5, 0.22)]
    static let warpPeriod = 4.0
    static let warpHold = 3.4

    /// 動きの種類 move のボスの、場面が始まって t 秒後の位置。ゲームの計算も、エディタの見本も、サーバーの検証も、この式を使う
    public static func bossPoint(move: Int, t rawT: Double) -> Point {
        let W = DanmakuConfig.width, H = DanmakuConfig.height
        let t = max(0, rawT)
        switch min(max(move, 0), bossMoveCount - 1) {
        case 3: return Point(x: W * 0.5, y: H * (0.2 + 0.09 * sin(t * 0.9)))
        case 4: return Point(x: W * 0.5 + 85 * cos(t * 0.7), y: H * 0.2 + 45 * sin(t * 0.7))
        case 5: return Point(x: W * 0.5 + 115 * sin(t * 0.6), y: H * 0.2 + 40 * sin(t * 1.2))
        case 6:
            let k = (t / warpPeriod).rounded(.down)
            let idx = Int(k) % warpPoints.count
            let f = t - k * warpPeriod
            let a = warpPoints[idx], b = warpPoints[(idx + 1) % warpPoints.count]
            if f <= warpHold { return Point(x: W * a.x, y: H * a.y) }
            let u = (f - warpHold) / (warpPeriod - warpHold)
            let s = u * u * (3 - 2 * u)
            return Point(x: W * (a.x + (b.x - a.x) * s), y: H * (a.y + (b.y - a.y) * s))
        // 動かない(1.5.6〜): 0 と同じ場所で止まる(キャラクターのボスでも、ゆれない)
        case 11: return Point(x: W * 0.5, y: H * 0.18)
        // 自機を追う(1.6.0〜): 中心の位置。横のずれはゲームの計算が持つ(bossPosition の chaseDX)
        case 12: return Point(x: W * 0.5, y: H * 0.18)
        // 逆向き: 円・8の字・横ゆっくり・横はやい を、反対まわり・反対側から始める
        case 7: return Point(x: W * 0.5 + 85 * cos(t * 0.7), y: H * 0.2 - 45 * sin(t * 0.7))
        case 8: return Point(x: W * 0.5 - 115 * sin(t * 0.6), y: H * 0.2 + 40 * sin(t * 1.2))
        case let m where m == 9 || m == 10:
            let mv = bossMoves[m - 8]
            return Point(x: W * (0.5 - mv.a * sin(t * mv.w)), y: H * 0.18)
        case let m:
            let mv = bossMoves[m]
            return Point(x: W * (0.5 + mv.a * sin(t * mv.w)), y: H * 0.18)
        }
    }

    /// shotType を省くと、ステージで決まっている撃ち方を使う(ふつうは、これ)
    /// month は、ランダムの狙い方の並びを決める月(Simulation.month(of:))。ランダムの発射台がないステージでは使わない
    public init(stage: Stage, shotType: ShotType? = nil, month: Int = 0) {
        self.init(stage: stage, seed: stage.seed, shotType: shotType ?? stage.shotType, month: month)
    }

    /// スワイプ弾幕用の作り方(仕様書 3.4 章)。ライフ 1、自機はショットを撃たない、ボスの場面は「ダメージ勝負」と同じ扱い
    /// (HP は無限でボスは倒れない。「第N段階」は時間の 3 分の 1 ずつで進む)。乱数の種は元のステージと同じ
    public init(swipeStage stage: Stage) {
        self.init(stage: stage, seed: stage.seed, shotType: .standard, swipe: true)
    }

    init(stage: Stage, seed: UInt32, shotType: ShotType = .standard, swipe: Bool = false, month: Int = 0) {
        self.stage = stage
        self.shotType = shotType
        self.month = month
        firesShots = !swipe
        lifeMode = swipe ? .lives : stage.effectiveLifeMode
        lifeMax = swipe ? 1 : stage.effectiveLifeCount
        lifeLeft = swipe ? 1 : stage.effectiveLifeCount
        var specs = stage.waveSpecs
        if swipe { for i in specs.indices where specs[i].boss { specs[i].damage = true } }
        self.specs = specs
        hp = specs[0].hp
        rng = Mulberry32(seed: seed)
        salt = seed
        holdUntil = Double(specs[0].hold(inPhase: 1))
        next = specs[0].emitters.map(\.s)
        shotCount = Array(repeating: 0, count: specs[0].emitters.count)
        resetMooks()
        resetAimRng()
    }

    /// 月の番号(UTC の 西暦×12 + 月-1)。ランダムの狙い方の並びは、この値ごとに変わる
    public static func month(of date: Date) -> Int {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let c = cal.dateComponents([.year, .month], from: date)
        return (c.year ?? 2026) * 12 + (c.month ?? 1) - 1
    }

    /// ステージに、ランダムの狙い方の発射台があるか(あれば、記録の確かめに月が要る)
    public static func usesMonth(_ stage: Stage) -> Bool {
        stage.waveSpecs.contains { $0.emitters.contains { $0.aim == 2 } }
    }

    /// 場面の始めに、ランダムの狙い方の乱数を作る(ステージのシード・月・場面・発射台の番号から)
    private mutating func resetAimRng() {
        aimRng = spec.emitters.indices.map { idx in
            var h = FNV1a()
            h.add(Int32(bitPattern: salt)); h.add(Int32(month)); h.add(Int32(waveIndex)); h.add(Int32(idx))
            return Mulberry32(seed: h.value)
        }
    }

    /// 発射台 idx を、狙い方に合わせて撃つ。自機狙いは自機を、固定は真下を、ランダムはばらばらの場所を狙う
    private mutating func fire(_ m: Emitter, idx: Int, cx: Double, cy: Double, awakened: Bool, salt: UInt32) {
        var r = aimRng[idx]
        let before = bullets.count
        Self.emitAimed(m, shot: shotCount[idx], cx: cx, cy: cy, px: player.x, py: player.y, aimRng: &r, rng: &rng,
                       into: &bullets, awakened: awakened, salt: salt)
        aimRng[idx] = r
        // 衛星がついていく(1.6.3): まわっている弾に、発射台の番号を付ける
        // ほかの発射台を載せる(1.7.0): 飛んでいく弾にだけ、発射台の番号を付ける
        if m.cr == nil, spec.emitters.contains(where: { $0.cr == idx + 1 }) { for j in before..<bullets.count where bullets[j].canCarryRider { bullets[j].carrier = idx } }
        if m.fo == 1 { for j in before..<bullets.count where bullets[j].script == Bullet.boomerangScript { bullets[j].anchor = idx } }
    }

    /// 同時に発射台を載せて撃てる弾の数の上限(1.7.0。古い機種でも重くならないように)
    public static let maxCarriers = 60
    /// 弾に載った発射台(1.7.0)を撃つ: 載せている弾の一つひとつから、間隔ごとに。サーバーの fireRiders と同じ順
    private mutating func fireRiders(_ dt: Double) {
        let ems = spec.emitters
        guard ems.contains(where: { $0.cr != nil }) else { return }
        let n = bullets.count
        var used = 0
        for i in 0..<n where bullets[i].carrier >= 0 {
            let before = bullets[i].rideAge
            let now = before + dt
            bullets[i].rideAge = now
            let x = bullets[i].x, y = bullets[i].y, parent = bullets[i].carrier
            if bullets[i].isDormant || x < 0 || x > DanmakuConfig.width || y < 0 || y > DanmakuConfig.height { continue }
            used += 1
            if used > Simulation.maxCarriers { continue }
            for (idx, m) in ems.enumerated() where m.cr == parent + 1 {
                if isBoss { if !m.fires(inPhase: phase) || banner > 0 || waitsForStart(m) { continue } }
                else if waveT < m.s || waveT >= min(m.e, spec.limit) { continue }
                let iv = max(0.05, m.i)
                if (now / iv).rounded(.down) <= (before / iv).rounded(.down) { continue }
                if Emitter.burstResume(m, at: waveT) != nil { continue }
                let b0 = bullets.count
                fire(m, idx: idx, cx: x, cy: y, awakened: isBoss && isAwakened, salt: isBoss ? salt : 0)
                if let sh = m.sh { for j in b0..<bullets.count { bullets[j].look = UInt8(sh) } }
                shotCount[idx] += 1
            }
        }
    }

    /// 狙い方に合わせて 1 回撃つ(ゲームと、エディタの発射台の見本が同じ計算を使う)。
    /// 自機狙い = (px, py) を狙う。固定 = 真下を狙う。ランダム = aimRng から狙う場所を引き、その乱数で撃つ
    public static func emitAimed(_ m: Emitter, shot: Int, cx: Double, cy: Double, px: Double, py: Double,
                                 aimRng: inout Mulberry32, rng: inout Mulberry32, into out: inout [Bullet],
                                 awakened: Bool = false, salt: UInt32 = 0) {
        let W = DanmakuConfig.width, H = DanmakuConfig.height
        let before = out.count
        // 発射位置のランダムなずれ(1.5.1): 撃つたびに、決めた半径の四角の中でずらす(位置を使わないパターンは、ずらさない)
        var cx = cx, cy = cy
        if let jr = m.jr, !m.isPositionless {
            let o = Emitter.jitterOffset(m, shot: shot, radius: Double(jr))
            cx += o.dx; cy += o.dy
        }
        defer {
            // 1.6.3: 曲がり具合・円の広さ・はじける数(サーバーの fire と同じ順)
            if let cv = m.cv {
                let k = Double(cv) / 100
                for j in before..<out.count where out[j].script == Bullet.boomerangScript { out[j].turn *= k }
            }
            if let ow = m.ow {
                let k = Double(ow) / 100
                for j in before..<out.count {
                    if out[j].script == Bullet.boomerangScript {
                        // 衛星: 発射口(cx, cy)のまわりの円を広げる・縮める。同じ速さでまわるので、回る速さは半径に反比例
                        out[j].x = cx + (out[j].x - cx) * k; out[j].y = cy + (out[j].y - cy) * k
                        out[j].turn /= k
                    } else if out[j].script == Bullet.whirlScript {
                        // つむじ風: 輪の半径(u3)を変えて、最初の位置を置き直す
                        out[j].u3 *= k
                        out[j].x = out[j].u0 + cos(out[j].u2) * out[j].u3; out[j].y = out[j].u1 + sin(out[j].u2) * out[j].u3
                    }
                }
            }
            if let bk = m.bk {
                for j in before..<out.count where out[j].script == 2 || out[j].isMine || out[j].script == Bullet.proximityScript { out[j].burstN = bk }
            }
            // 光線の予告・照射の秒数(1.5.2)。狙いを合わせる時間(u0)も、予告と同じ割合でのばす・縮める
            if m.bc != nil || m.bf != nil {
                for j in before..<out.count where out[j].isBeam {
                    if let c = m.bc { out[j].charge = c; out[j].u0 *= c / DanmakuConfig.beamCharge }
                    if let f = m.bf { out[j].homeLeft = f }
                }
            }
            // 光線の太さ(1.7.0)。当たる広さ(中心からの距離)に掛ける
            if let bw = m.bw {
                let k = Double(bw) / 100
                for j in before..<out.count where out[j].isBeam { out[j].radius = (out[j].radius > 0 ? out[j].radius : DanmakuConfig.beamHitRadiusSquared.squareRoot()) * k }
            }
            // 弾の大きさ・画面の外でも消さない(1.5.1)。撃った弾にだけ付ける(サーバーの fire と同じ)
            if m.sz != nil || m.om == 1 {
                let sc = m.bulletScale, wide = m.om == 1
                for j in before..<out.count { out[j].scale = sc; out[j].wideCull = wide }
            }
            // 下の端でもはね返る・回復の弾・だんだん大きく/小さく(1.6.0。サーバーの fire と同じ)
            if m.bb == 1 { for j in before..<out.count where out[j].bounces > 0 { out[j].floorBounce = true } }
            if m.ub == 1 { for j in before..<out.count where out[j].bounces > 0 { out[j].ceilBounce = true } }
            if let fx = m.fx { for j in before..<out.count { out[j].fx = UInt8(fx) } }
            if m.hl == 1 { for j in before..<out.count where out[j].canHeal { out[j].heal = true } }
            if let gz = m.gz {
                let to = Double(gz) / 100, secs = m.growSeconds
                for j in before..<out.count {
                    let rate = (to - out[j].scale) / secs
                    if rate != 0 { out[j].scaleRate = rate; out[j].scaleTo = to }
                }
            }
            // 逆再生(1.5.4): 画面の端から発射台へ戻ってくる弾にする
            if m.rv == 1 {
                var cache: [ObjectIdentifier: PathRef] = [:]
                let rev: (PathRef) -> PathRef = { r in
                    if let c = cache[ObjectIdentifier(r)] { return c }
                    let c = PathRef(PathData.reversed(r.points)); cache[ObjectIdentifier(r)] = c; return c
                }
                for j in before..<out.count { out[j].reverseFlight(width: W, height: H, reversed: rev) }
            }
        }
        switch m.aim {
        case 1:
            Emit.emit(m, shot: shot, cx: cx, cy: cy, px: cx, py: max(H * 0.85, cy + 40),
                      rng: &rng, into: &out, awakened: awakened, salt: salt)
        case 2:
            let tx = W * (0.1 + 0.8 * aimRng.next()), ty = H * (0.5 + 0.45 * aimRng.next())
            Emit.emit(m, shot: shot, cx: cx, cy: cy, px: tx, py: ty,
                      rng: &aimRng, into: &out, awakened: awakened, salt: salt)
        default:
            Emit.emit(m, shot: shot, cx: cx, cy: cy, px: px, py: py,
                      rng: &rng, into: &out, awakened: awakened, salt: salt)
        }
    }

    /// 雑魚が出る発射台か(画面の端から撃つ種類と、ボス戦でボスから撃つ発射台には、雑魚は出ない)。ゲームの絵も、この判定を使う
    public static func hasMook(_ m: Emitter, boss: Bool) -> Bool {
        !m.isPositionless && m.cr == nil && (!boss || m.firesFromPoint)
    }
    /// 雑魚が当たる半径(論理px)。大きさ(小・中・大)ごと。絵の大きさの半分
    public static func mookRadius(size: Int) -> Double { [9.0, 13, 18][min(max(size, 0), 2)] }

    /// 場面の始めに、倒せる雑魚の体力を入れ直す
    private mutating func resetMooks() {
        let sp = spec
        mookHP = sp.emitters.map { sp.mooksBreakable && Simulation.hasMook($0, boss: sp.boss) ? sp.mookHits : 0 }
        mookFlash = Array(repeating: 0, count: sp.emitters.count)
        chaseDX = Array(repeating: 0, count: sp.emitters.count)
        anchorPrev = Array(repeating: nil, count: sp.emitters.count)
    }
    /// ついていく衛星(1.6.3)のための、発射台(ボス)の1ステップ前の位置。場面の始めに空に戻す
    private var anchorPrev: [Point?] = []
    /// 衛星がついていく(1.6.3): 発射台(ボスの位置から撃つものはボス)が前のステップから動いたぶんだけ、まわっている衛星を動かす。
    /// 発射より前に呼ぶ(サーバーの fullsim.ts と同じ順)
    private mutating func followAnchors() {
        let sp = spec
        guard sp.emitters.contains(where: { $0.fo == 1 }) else { return }
        if anchorPrev.count != sp.emitters.count { anchorPrev = Array(repeating: nil, count: sp.emitters.count) }
        var delta: [Int: (dx: Double, dy: Double)] = [:]
        for (idx, m) in sp.emitters.enumerated() where m.fo == 1 {
            let q = isBoss && !m.firesFromPoint ? bossPosition : emitterPoint(idx)
            if let p = anchorPrev[idx] { delta[idx] = (q.x - p.x, q.y - p.y) }
            anchorPrev[idx] = q
        }
        if delta.isEmpty { return }
        for i in bullets.indices where bullets[i].anchor >= 0 && bullets[i].script == Bullet.boomerangScript && bullets[i].homeLeft > 0 {
            if let d = delta[bullets[i].anchor] { bullets[i].x += d.dx; bullets[i].y += d.dy }
        }
    }
    /// 自機を追う発射台の、決めた場所からの横のずれ(px。1.5.4)。場面の始めに 0 に戻す
    private var chaseDX: [Double] = []
    /// 自機を追う発射台を、1ステップ分だけ自機の真上へ近づける(幅の範囲まで。サーバーの fullsim.ts と同じ)
    private mutating func updateChase(_ dt: Double) {
        let W = DanmakuConfig.width
        for (idx, m) in spec.emitters.enumerated() where m.move == .chase && idx < chaseDX.count {
            let w = m.moveWidth
            let want = min(w, max(-w, player.x - m.x * W))
            let lim = m.chaseSpeed * dt
            chaseDX[idx] += min(lim, max(-lim, want - chaseDX[idx]))
        }
    }
    /// 発射台 idx の、いまの位置(決めた場所に、動きのずれを足したもの。雑魚もここに描く)。ゲーム・サーバーで同じ
    public func emitterPoint(_ idx: Int) -> Point {
        let m = spec.emitters[idx]
        return m.movedPoint(t: waveT, chaseDX: idx < chaseDX.count ? chaseDX[idx] : 0)
    }
    /// いまの場面の、倒せる雑魚がいるか(いれば、耐久のステージでも自機が撃つ)
    private var breakableMooks: Bool { spec.mooksBreakable && spec.mooks != nil }
    /// いまの場面で、自機が弾を撃つか(ボスの場面と、雑魚を倒せる場面)。画面はこのときだけ自機の弾を描く
    public var playerShoots: Bool { firesShots && (isBoss || breakableMooks) }
    /// 「雑魚を全部倒したら次へ」で、場面を抜けた回数(画面の演出用)
    public private(set) var mookClears = 0
    /// いまの場面が「雑魚を全部倒したら次へ」か
    public var clearsByMooks: Bool { spec.mooksClear }
    /// その発射台の雑魚が倒されたか
    public func mookDestroyed(_ idx: Int) -> Bool { breakableMooks && idx < mookHP.count && mookHP[idx] <= 0 && Simulation.hasMook(spec.emitters[idx], boss: spec.boss) }

    /// 自機の弾が雑魚に当たったか。当たったら残りの回数を1減らして true(弾は消える)
    private mutating func hitMook(_ s: PlayerShot) -> Bool {
        guard breakableMooks, let size = spec.mooks else { return false }
        let r = Simulation.mookRadius(size: size)
        for idx in spec.emitters.indices where idx < mookHP.count && mookHP[idx] > 0 {
            let q = emitterPoint(idx)
            let dx = s.x - q.x, dy = s.y - q.y
            if dx * dx + dy * dy < r * r {
                mookHP[idx] -= 1   // 撃ち方に関係なく、1発で1回
                mookFlash[idx] = 0.06
                return true
            }
        }
        return false
    }

    var spec: WaveSpec { specs[waveIndex] }
    /// 画面に出す、ボスの大きさ(0=小 1=中 2=大)と見た目、雑魚の大きさ(nil は出さない)と見た目。いまの場面のもの
    public var bossSizeIndex: Int { spec.size }
    /// 自機の弾が当たる、ボスの半径(論理px)。キャラクターのボスは決まった値、図形のボスは大きさの指定(小・中・大 または 半径)
    public var bossHitRadius: Double { spec.character.map { $0.hitRadius * spec.characterScale } ?? DanmakuConfig.bossRadius(size: spec.size) }
    /// キャラクターのボスの大きさの倍率(絵・当たり判定・技の出る場所。図形のボスは 1)
    public var bossScale: Double { spec.characterScale }
    public var bossLookIndex: Int { spec.look }
    /// 専用の絵を持つボスか(図形のボスなら nil)
    public var bossCharacter: BossCharacter? { spec.character }
    /// 覚醒する段階(nil は覚醒しない)
    public var awakenPhase: Int? { spec.awaken }
    /// いま、覚醒した状態か(ボスの場面で、覚醒する段階に入ったあと)
    public var isAwakened: Bool { isBoss && (spec.awaken.map { phase >= $0 } ?? false) }
    public var mookSizeIndex: Int? { spec.mooks }
    public var mookLookIndex: Int { spec.mookLook }
    /// 場面の数
    public var waveCount: Int { specs.count }
    /// いまの場面の中の経過時間(秒)。切り替えの間と、READY の間は負
    public var waveT: Double { t - waveStart }
    /// 見た目だけ(ボスの構え・技中・硬直の絵を切り替える手がかり。計算や記録には関わらない)。いちばん最近、ボスが弾を撃った場面の経過秒(撃っていなければ -1)
    public private(set) var lastShotWaveT = -1.0
    /// 見た目だけ。ボスが次に弾を撃つまでの秒(今の段階で撃つ発射台がなければ nil)
    public var untilNextShot: Double? {
        guard isBoss, waveT >= 0 else { return nil }
        var best: Double?
        for (idx, m) in spec.emitters.enumerated() where m.fires(inPhase: phase) {
            let d = max(0, next[idx] - waveT)
            if best == nil || d < best! { best = d }
        }
        return best
    }
    /// 場面の切り替えの間か(2場面目以降の、開始前)
    public var isIntermission: Bool { waveIndex > 0 && waveT < 0 }
    /// いまの場面の開始前に、警告の演出を出すか
    public var warningNow: Bool { spec.warning }
    /// いまの場面の制限時間(秒)
    public var waveLimit: Double { spec.limit }
    /// いまの場面の、ボスの最大 HP
    public var waveBossHp: Int { spec.hp }
    public var currentEmitters: [Emitter] { spec.emitters }

    /// 次の場面へ。画面の弾と自機の弾を消し、切り替えの間(自機は動ける)のあと、新しい場面が始まる
    private mutating func advanceWave() {
        waveIndex += 1
        dragon.abort()
        waveStart = t + Wave.intermissionSeconds
        lastShotWaveT = -1
        bullets.removeAll(keepingCapacity: true)
        shots.removeAll(keepingCapacity: true)
        next = spec.emitters.map(\.s)
        shotCount = Array(repeating: 0, count: spec.emitters.count)
        resetMooks()
        resetAimRng()
        hp = spec.hp
        phase = 1
        holdUntil = Double(spec.hold(inPhase: 1))
        phaseTimeOffset = 0
        moveFrom = nil
        moveFromPhase = 1
        phaseReadyT = 0
        bossChaseDX = 0
        banner = 0
        flash = 0
        cooldown = 0
        shieldUntilTick = max(shieldUntilTick, tick + Int((Wave.intermissionSeconds / DanmakuConfig.step).rounded()))
    }

    /// いまの場面に、ボスが出る(ボス戦・ダメージ勝負・連戦のボスの場面)
    public var isBoss: Bool { spec.boss }
    /// ダメージ勝負(ボスの HP は無限。与えたダメージの合計を数える)
    public var isDamageRace: Bool { spec.damage }

    /// 復活直後で、被弾しない状態か
    public var isShielded: Bool { tick < shieldUntilTick }

    /// 被弾した場所からそのまま復活する。画面の弾を全消去し、短い間だけ無敵にする
    public mutating func revive(shieldSeconds: Double = 2) {
        guard outcome == .hit else { return }
        outcome = .playing
        // 復活のとき、ライフは1、HP は半分(最低1)まで戻す
        lifeLeft = lifeMode == .lives ? 1 : max(1, lifeMax / 2)
        bullets.removeAll(keepingCapacity: true)
        shieldUntilTick = tick + Int((shieldSeconds / DanmakuConfig.step).rounded())
    }

    // MARK: スワイプ弾幕用(仕様書 3.2 章)。本編では使わない

    /// 自機を置く(画面の端から 6px の内側に収める)
    public mutating func place(at p: Point) {
        player = Point(x: Simulation.clamp(p.x, 6, DanmakuConfig.width - 6), y: Simulation.clamp(p.y, 6, DanmakuConfig.height - 6))
    }

    /// 弾も時間も止めたまま、自機だけ動かす(クリップの「GO」の間)
    public mutating func nudgePlayer(_ move: Move) {
        place(at: Point(x: player.x + Double(move.dx) * Move.unit, y: player.y + Double(move.dy) * Move.unit))
    }

    /// 次の `steps` ステップの間、被弾しない(バリア)。当たりそうな弾は、その場で消える
    public mutating func giveShield(steps: Int) {
        shieldUntilTick = max(shieldUntilTick, tick + steps + 1)
    }

    /// 画面の弾をすべて消す(ボム)
    public mutating func clearBullets() { bullets.removeAll(keepingCapacity: true) }

    /// 自機を動かさず、無敵で、かすりも数えずに `target` ステップ目まで進める。途中でステージが終わったら、そこで止まる
    public mutating func fastForward(toTick target: Int) {
        let (wasInvincible, wasCounting) = (invincible, countsGrazes)
        invincible = true; countsGrazes = false
        while outcome == .playing && tick < target { step(.zero) }
        invincible = wasInvincible; countsGrazes = wasCounting
    }

    /// 段階が変わったときに、名前の帯を出している(ボスが撃たない)秒数
    public static let phaseBannerSeconds = 1.2
    /// 段階ごとの動き(1.5.1): 段階が変わったとき、前の動きの位置から新しい動きの位置へ、この秒数でなめらかに移る
    public static let moveBlendSeconds = 1.2
    /// 動きが変わったときの、前の動きと、変わった時刻(場面の経過秒)。nil は移っている途中でない
    private var moveFrom: Int?
    /// 移る前の段階(段階ごとの位置。1.7.0)
    private var moveFromPhase = 1
    /// いまの段階で撃ってよくなった時刻(場面の経過秒。名前の帯が消えた時)。ボス戦の撃ち始め(bs。1.7.0)を、ここから数える
    private var phaseReadyT = 0.0
    /// ボス戦の撃ち始めを待っているか
    private func waitsForStart(_ m: Emitter) -> Bool { m.bs.map { waveT < phaseReadyT + $0 } ?? false }
    private var moveChangeT = 0.0

    public var bossPosition: Point {
        let p = bossBase
        // 竜王は、技で本体が動く(飛んでくる・飛び回る)
        return dragon.boff.x == 0 && dragon.boff.y == 0 ? p : Point(x: p.x + dragon.boff.x, y: p.y + dragon.boff.y)
    }

    /// 本体のずれ(竜王)を足す前の、ボスの位置。段階ごとの動きの切り替えは、なめらかに移る
    var bossBase: Point {
        var p = Simulation.bossPosition(character: spec.character, move: spec.move(inPhase: phase), homeDX: spec.home(inPhase: phase).x, homeDY: spec.home(inPhase: phase).y, t: waveT, chaseDX: bossChaseDX)
        if let from = moveFrom {
            // サーバーの fullsim.ts と同じ式(なめらかな補間)
            let u = (waveT - moveChangeT) / Simulation.moveBlendSeconds
            if u < 1 {
                let q = Simulation.bossPosition(character: spec.character, move: from, homeDX: spec.home(inPhase: moveFromPhase).x, homeDY: spec.home(inPhase: moveFromPhase).y, t: waveT, chaseDX: bossChaseDX)
                let k = u <= 0 ? 0 : u * u * (3 - 2 * u)
                p = Point(x: q.x + (p.x - q.x) * k, y: q.y + (p.y - q.y) * k)
            }
        }
        return p
    }

    /// ボスの、場面が始まって t 秒後の位置(動き・位置の指定・キャラクターを含む)。ゲームとエディタの発射台の見本で同じ式を使う
    public static func bossPosition(character: BossCharacter?, move: Int, homeDX: Double, homeDY: Double, t: Double, chaseDX: Double = 0) -> Point {
        let cdx = move == chaseMove ? chaseDX : 0
        if let c = character {
            // キャラクターのボス: 動きの指定がなければ、これまで通りの定位置のゆれ。指定があれば、図形のボスと同じ動きを、キャラクターの高さで
            let base = move == 0 ? c.position(waveT: t)
                : { let q = Simulation.bossPoint(move: move, t: t); return Point(x: q.x + cdx, y: q.y + BossCharacter.moveYOffset) }()
            if move == 0 && homeDX == 0 && homeDY == 0 { return base }
            return Point(x: min(max(base.x + homeDX, 40), DanmakuConfig.width - 40), y: min(max(base.y + homeDY, 60), DanmakuConfig.height * 0.5))
        }
        var p = Simulation.bossPoint(move: move, t: t)
        p.x += cdx
        if homeDX == 0 && homeDY == 0 { return p }
        // ボスの位置の指定: 動きの中心をずらす。画面の外に出ないよう、端で止める
        return Point(x: min(max(p.x + homeDX, 24), DanmakuConfig.width - 24), y: min(max(p.y + homeDY, 24), DanmakuConfig.height * 0.5))
    }

    /// 耐久の段階が終わる時刻(場面の経過秒)。段階が変わったとき・場面が始まったときに決める。耐久でない段階では使わない
    private var holdUntil = 0.0
    /// 耐久の段階の残り秒数(nil は、いまは耐久の段階ではない)。画面の表示用
    public var holdLeft: Double? {
        guard isBoss, spec.hold(inPhase: phase) > 0 else { return nil }
        return min(Double(spec.hold(inPhase: phase)), max(0, holdUntil - waveT))
    }

    /// ボスの HP バーの割合(0〜1)。耐久の段階では、残り時間に合わせて次の段階の始まりまで減らす(見た目だけ)。ダメージ勝負はいつも 1
    public var bossBarRatio: Double {
        if isDamageRace { return 1 }
        let total = Double(max(1, spec.hp)), now = Double(max(0, hp))
        guard let left = holdLeft else { return now / total }
        let end = Double(spec.hpAtStart(ofPhase: phase + 1))
        return (end + max(0, now - end) * (left / Double(max(1, spec.hold(inPhase: phase))))) / total
    }

    private func phaseOf() -> Int {
        let n = spec.phases
        if isDamageRace {
            // ダメージ勝負は、HP ではなく時間を段階の数で等分して進む(3段階なら3分の1ずつ)
            let f = (max(0, waveT) + phaseTimeOffset) / spec.limit
            for j in 1..<n where f < Double(j) / Double(n) { return j }
            return n
        }
        // HP を段階の数で等分する(3段階なら、残り 2/3 より多い間が第1段階、1/3 より多い間が第2段階)
        let r = Double(hp) / Double(max(1, spec.hp))
        for j in 1..<n where r > Double(n - j) / Double(n) { return j }
        return n
    }

    /// ダメージ勝負を途中の段階から試すときに、段階の計算だけ進めておく時間(秒)。ふだんは 0
    private var phaseTimeOffset = 0.0

    /// エディタの「段階からテスト」: いまの場面のボスを、第 n 段階から始める(ボス戦は HP をその段階の始まりまで減らす。
    /// ダメージ勝負は、段階の計算だけその段階の始まりまで進める)。始まる前(最初のステップより前)に呼ぶ。段階が変わったときと同じく、名前の帯が出る
    public mutating func skipToPhase(_ n: Int) {
        guard isBoss, n >= 2, n <= spec.phases else { return }
        if isDamageRace {
            phaseTimeOffset = spec.limit * Double(n - 1) / Double(spec.phases)
        } else {
            hp = max(1, Int((Double(spec.hp) * Double(spec.phases - n + 1) / Double(spec.phases)).rounded(.down)))
        }
    }

    /// いまの場面のボスの段階の数(3〜5)。画面の HP バーの区切りに使う
    public var phaseCount: Int { spec.phases }

    /// 1UP を取った: ライフ制はライフ+1(最大 Stage.livesRange の上限まで)、HP 制は HP を3回復(最大まで)
    private mutating func gainLife() {
        if lifeMode == .lives {
            lifeLeft = min(lifeLeft + 1, Stage.livesRange.upperBound)
        } else {
            lifeLeft = min(lifeLeft + Simulation.oneUpHeal, lifeMax)
        }
        oneUpsTaken += 1
    }
    /// 回復の弾を取った: ライフ・HP が1回復する(最初の数まで。サーバーの fullsim.ts と同じ)
    private mutating func takeHeal() {
        lifeLeft = min(lifeLeft + 1, max(lifeMax, lifeLeft))
        healsTaken += 1
    }
    /// HP 制で、1UP が回復する量
    public static let oneUpHeal = 3
    /// 1UP が落ちる速さ(px/秒)と、拾える距離(px)
    public static let oneUpFallSpeed = 90.0
    public static let oneUpPickRadius = 18.0

    private static func clamp(_ v: Double, _ lo: Double, _ hi: Double) -> Double { min(hi, max(lo, v)) }

    /// 1ステップ（1/120 秒）進める。終了後は何もしない
    public mutating func step(_ move: Move) {
        guard outcome == .playing else { return }
        grazedThisStep.removeAll(keepingCapacity: true)
        let dt = DanmakuConfig.step
        let W = DanmakuConfig.width, H = DanmakuConfig.height
        tick += 1
        t += dt
        if hitFlash > 0 { hitFlash = max(0, hitFlash - dt) }
        // 竜王のバインド中は、動けない(入力を使わない)
        let playerBefore = player
        if dragon.bind == 0 {
            player.x = Simulation.clamp(player.x + Double(move.dx) * Move.unit, 6, W - 6)
            player.y = Simulation.clamp(player.y + Double(move.dy) * Move.unit, 6, H - 6)
        }
        if spec.character == .dragon && (dragon.wind.x != 0 || dragon.wind.y != 0 || dragon.pull != 0) { dragonPushPlayer() }
        // 落ちてくる1UP: 自機が触れたら取る。画面の下へ出たら消える
        if var item = oneUpItem {
            item.y += Simulation.oneUpFallSpeed * dt
            let dx = item.x - player.x, dy = item.y - player.y
            if dx * dx + dy * dy < Simulation.oneUpPickRadius * Simulation.oneUpPickRadius {
                oneUpItem = nil
                gainLife()
            } else {
                oneUpItem = item.y > H + 20 ? nil : item
            }
        }

        // 自機を追う発射台(1.5.4): 自機が動いたあとに近づける(雑魚の当たり判定・発射より前)
        if waveT >= 0 { updateChase(dt) }
        // 自機を追うボス(1.6.0): いまの動き(移っている途中なら前の動きも)が「自機を追う」なら、自機の真上へ近づける(サーバーと同じ)
        if isBoss && waveT >= 0 && (spec.move(inPhase: phase) == Simulation.chaseMove || moveFrom == Simulation.chaseMove) {
            let home = DanmakuConfig.width * 0.5 + spec.home(inPhase: phase).x
            let want = min(Simulation.bossChaseRange, max(-Simulation.bossChaseRange, player.x - home))
            let lim = Simulation.bossChaseSpeed * dt
            bossChaseDX += min(lim, max(-lim, want - bossChaseDX))
        }
        if waveT >= 0 { followAnchors() }
        let bp = isBoss ? bossPosition : Point(x: 0, y: 0)
        if isBoss {
            let ph = phaseOf()
            if ph != phase {
                // 段階ごとの動き: 動きが変わるなら、前の動きから移り始める
                let oldMove = spec.move(inPhase: phase), newMove = spec.move(inPhase: ph)
                if oldMove != newMove || spec.home(inPhase: phase) != spec.home(inPhase: ph) { moveFrom = oldMove; moveFromPhase = phase; moveChangeT = waveT }
                phase = ph
                // 耐久の段階: 名前の帯(1.2 秒。撃たない)のあとから数える
                holdUntil = max(0, waveT) + (ph > 1 ? Simulation.phaseBannerSeconds : 0) + Double(spec.hold(inPhase: ph))
                if ph > 1 {
                    // 段階が変わっても弾を消さない(1.6.0)。竜王の弾は、技が終わるので消す
                    if !spec.keepBullets || (spec.character?.isGiant ?? false) { bullets.removeAll(keepingCapacity: true) }
                    banner = Simulation.phaseBannerSeconds; dragon.abort()
                }
            }
            // 耐久の段階: ボスに攻撃は効かない。時間がたったら、次の段階の始まりの HP まで減らす(最後の段階なら 0 = 倒した)
            let holding = spec.hold(inPhase: phase) > 0
            let floor = holding ? 0 : spec.hpFloor(inPhase: phase)
            if holding && waveT >= holdUntil { hp = spec.hpAtStart(ofPhase: phase + 1) }
            if banner > 0 { banner -= dt }
            cooldown -= dt
            if firesShots && waveT >= 0 && cooldown <= 0 {
                cooldown = shotType.interval
                for spec in shotType.volley {
                    shots.append(PlayerShot(x: player.x + spec.dx, y: player.y - 10, vx: spec.vx, damage: spec.damage))
                }
            }
            var w = 0
            for var s in shots {
                // 竜王の星喰い: 自機の弾は口へ吸い込まれて、食べられる(ボスに届かない)
                if dragon.absorbing && dragonAbsorb(&s) { continue }
                s.x += s.vx * dt
                s.y += s.vy * dt
                if s.y < -10 || s.x < -10 || s.x > W + 10 { continue }
                if hitMook(s) { continue }
                let dx = s.x - bp.x, dy = s.y - bp.y
                let br = bossHitRadius
                // 吸い込みの間は、ボスに当たらない(口に届いて食べられる)
                if !dragon.absorbing && dx * dx + dy * dy < br * br {
                    // 耐久の段階・段階が変わった直後の名前の帯の間(1.6.3。ボスがまだ撃たない間): 弾は消えるだけ。
                    // 1.6.2 までは帯の間も減って、次の段階の体力を撃たれる前に削れていた
                    if holding || (banner > 0 && !isDamageRace) { continue }
                    damageDealt += s.damage
                    if !isDamageRace { hp = max(floor, hp - s.damage) }
                    flash = 0.06; continue
                }
                shots[w] = s; w += 1
            }
            shots.removeSubrange(w...)
            if flash > 0 { flash -= dt }
            if !isDamageRace && hp <= 0 {
                defeats += 1
                lastDefeatPosition = bp
                // 次の場面がある場合だけ、1UP(自動はその場で、拾う形はボスの位置から落とす)
                if waveIndex + 1 < specs.count {
                    if spec.oneUp == 2 { gainLife() } else if spec.oneUp == 1 { oneUpItem = bp }
                }
                lastDefeatEffect = spec.defeat
                if waveIndex + 1 < specs.count { advanceWave() } else { outcome = .cleared }
                return
            }
            // ボスの体に触れたら、弾に当たったのと同じくダメージ(作者がオンにしたときだけ)。
            // 体は残るので、ライフ制でも HP 制でも、少しの間無敵にする(触れ続けて一気に減らないように)
            if spec.bodyHit && waveT >= 0 && !(invincible || tick < shieldUntilTick) {
                let dx = player.x - bp.x, dy = player.y - bp.y
                let r = bossHitRadius + DanmakuConfig.hitRadius
                if dx * dx + dy * dy < r * r {
                    lifeLeft -= 1
                    if lifeLeft <= 0 { outcome = .hit; return }
                    shieldUntilTick = tick + Int((Simulation.lifeShieldSeconds / dt).rounded())
                    hitFlash = 0.5
                }
            }
        }

        if !isBoss && breakableMooks {
            cooldown -= dt
            if firesShots && waveT >= 0 && cooldown <= 0 {
                cooldown = shotType.interval
                for sp in shotType.volley {
                    shots.append(PlayerShot(x: player.x + sp.dx, y: player.y - 10, vx: sp.vx, damage: sp.damage))
                }
            }
            var w = 0
            for var s in shots {
                s.x += s.vx * dt
                s.y += s.vy * dt
                if s.y < -10 || s.x < -10 || s.x > W + 10 { continue }
                if hitMook(s) { continue }
                shots[w] = s; w += 1
            }
            shots.removeSubrange(w...)
            // 雑魚を全部倒したら次の場面へ(最後の場面ならクリア)
            if spec.mooksClear && spec.emitters.indices.allSatisfy({ !Simulation.hasMook(spec.emitters[$0], boss: false) || mookDestroyed($0) }) {
                mookClears += 1
                if waveIndex + 1 < specs.count { advanceWave() } else { outcome = .cleared }
                return
            }
        }
        for j in mookFlash.indices where mookFlash[j] > 0 { mookFlash[j] -= dt }

        if waveT >= 0 {
            // キャラクターのボスの大きさに合わせて、技の出る場所を広げる・縮める(撃ち終わったら戻す)
            if isBoss { Emit.anchorScale = spec.characterScale }
            // 竜王の自由な技は、いまの段階の姿で強さが変わる(サーバーの fullsim.ts と同じ)
            let dragonBoss = isBoss && bossCharacter == .dragon
            if dragonBoss { Emit.dragonLv = dragonForm }
            defer { if isBoss { Emit.anchorScale = 1 }; if dragonBoss { Emit.dragonLv = 0 } }
            // 竜王の技は 1 つずつ。時間が来ている技のうち、いちばん長く待っているもの(next が小さい。同じなら前のもの)を出す
            // (並びの先頭が毎回勝つと、後ろの技が一度も出ないため。サーバーの fullsim.ts と同じ)
            if isBoss && banner > 0 { phaseReadyT = waveT }
            var dragonPick = -1
            if isBoss && banner <= 0 && dragonReady {
                let sheepBoss = spec.character == .sheep
                for (idx, m) in spec.emitters.enumerated() where (sheepBoss ? m.t.sheepMove != nil : m.t.dragonMove != nil) && !mookDestroyed(idx) && m.fires(inPhase: phase) && !waitsForStart(m) && waveT >= next[idx] {
                    if dragonPick < 0 || next[idx] < next[dragonPick] { dragonPick = idx }
                }
            }
            for (idx, m) in spec.emitters.enumerated() {
                if mookDestroyed(idx) { continue }
                if m.cr != nil { continue }   // 弾に載った発射台(1.7.0)は、下の fireRiders で撃つ
                if isBoss {
                    if !m.fires(inPhase: phase) || banner > 0 || waitsForStart(m) { next[idx] = waveT; continue }
                    if m.t.isGiantMove {
                        // 竜王・羊王の技: 本体が動くので 1 つずつ。ほかの技の途中なら、終わるまで待つ(間隔は「最短の間隔」)
                        if idx == dragonPick {
                            if let dm = m.t.dragonMove { dragonStart(dm) } else if let sm = m.t.sheepMove { sheepStart(sm) }
                            shotCount[idx] += 1
                            next[idx] = waveT + max(0.05, m.i)
                            lastShotWaveT = waveT
                        }
                        continue
                    }
                    while waveT >= next[idx] {
                        // 撃つ・止めるをくり返す(1.6.0): 止める時間なら、次に撃ち始める時刻へ
                        if let resume = Emitter.burstResume(m, at: next[idx]) { next[idx] = resume; continue }
                        // ボス戦でも、好きな場所から出せる(p == 1)。雨は、これまでどおり位置を使わない
                        let q = m.firesFromPoint ? emitterPoint(idx) : bp
                        let fx = q.x, fy = q.y
                        let before = bullets.count
                        fire(m, idx: idx, cx: m.t == .rain ? 0 : fx, cy: fy, awakened: isAwakened, salt: salt)
                        if let sh = m.sh { for j in before..<bullets.count { bullets[j].look = UInt8(sh) } }
                        shotCount[idx] += 1
                        next[idx] += max(0.05, m.i)
                        lastShotWaveT = waveT
                    }
                } else {
                    let end = min(m.e, spec.limit)
                    while waveT >= next[idx] && next[idx] < end {
                        if let resume = Emitter.burstResume(m, at: next[idx]) { next[idx] = resume; continue }
                        let before = bullets.count
                        let q = emitterPoint(idx)
                        fire(m, idx: idx, cx: q.x, cy: q.y, awakened: false, salt: 0)   // 耐えきる場面は、これまでどおり salt を使わない
                        if let sh = m.sh { for j in before..<bullets.count { bullets[j].look = UInt8(sh) } }
                        shotCount[idx] += 1
                        next[idx] += max(0.05, m.i)
                    }
                }
            }
            fireRiders(dt)
        }

        if spec.character == .dragon && isBoss && waveT >= 0 {
            // 竜王は 60Hz(偶数ステップ)で進める。本体の当たり判定は、毎ステップ体に重ねる
            if tick % 2 == 0 { dragonFrame() }
            let bp = bossPosition
            for i in bullets.indices where bullets[i].script == Bullet.dragonBodyScript {
                bullets[i].x = bp.x; bullets[i].y = bp.y + 10 * bossScale
            }
        } else if spec.character == .sheep && isBoss && waveT >= 0 {
            // 羊王も 60Hz(偶数ステップ)で進める。夢の時間・餅・独楽・本体の当たり判定は、毎ステップ合わせる(Sheep.swift)
            sheepStep(movedX: player.x - playerBefore.x, movedY: player.y - playerBefore.y)
        }

        var w = 0
        var born: [Bullet] = []
        for i in 0..<bullets.count {
            var b = bullets[i]
            let from = Point(x: b.x, y: b.y)
            let motion = b.advance(dt: dt, width: W, playerX: player.x, playerY: player.y)
            b.stepFx(dt: dt, from: from)
            if motion == .burst {
                let room = max(0, DanmakuConfig.maxBullets - (w + born.count + (bullets.count - i - 1)))
                born.append(contentsOf: b.fragments().prefix(room))
                continue
            }
            if motion == .gone { continue }
            // だんだん大きく・小さく(1.6.0): 行き着く大きさまで変える。0 まで小さくなったら消える(サーバーと同じ)
            if !b.stepScale(dt: dt) { continue }
            if b.isDormant {
                // 待機中の弾・暗転の印: 見えず、当たらない
                bullets[w] = b; w += 1
                continue
            }
            if b.dragonPersistent || b.sheepPersistent {
                // 竜王の本体・竜巻・大火球、羊王の子羊・悪夢・餅・独楽: 当たっても消えない(当たったあと少しの間は、竜王・羊王の攻撃が当たらない)
                if !b.isHiddenBody && (b.x < -60 || b.x > W + 60 || b.y < -80 || b.y > H + 60) { continue }
                let dx = b.x - player.x, dy = b.y - player.y
                // 柵を跳び越えている子羊は、当たらない
                if dx * dx + dy * dy < b.hitDistanceSquared && !b.lambInAir {
                    if dragonHit(bind: b.script == Bullet.dragonTornadoScript ? Int(b.homeLeft) : 0, kill: false) { return }
                }
                bullets[w] = b; w += 1
                continue
            }
            if b.isBeam || b.isBlast {
                // チャージビーム・爆風: 当たる間だけ、触れると当たる。当たっても消えない(同じものでは1回だけ)
                let touched = b.isBeam ? b.beamHits(player.x, player.y) : b.blastHits(player.x, player.y)
                if touched && !(invincible || tick < shieldUntilTick) {
                    b.bounces = 0
                    lifeLeft -= 1
                    if lifeLeft <= 0 { outcome = .hit; return }
                    if lifeMode == .lives {
                        shieldUntilTick = tick + Int((Simulation.lifeShieldSeconds / dt).rounded())
                        hitFlash = 0.5
                    } else {
                        hitFlash = 0.15
                    }
                }
                bullets[w] = b; w += 1
                continue
            }
            let cull = b.offscreenMargin
            if !b.isRing && (b.x < -cull || b.x > W + cull || b.y < -cull || b.y > H + cull) { continue }
            // 昼の弾・夜の弾(羊王の「正夢・逆夢」): いまの時間と違う色は、当たらない(かすりにも数えない)
            if b.script == Bullet.sheepPolScript && Int(b.u0) != dragon.sheep.phase { bullets[w] = b; w += 1; continue }
            let dx = b.x - player.x, dy = b.y - player.y
            let d2 = dx * dx + dy * dy
            if b.heal {
                // 回復の弾(1.6.0): 触れたら消えて回復する。かすりには数えない
                if d2 < b.hitDistanceSquared { takeHeal(); continue }
                bullets[w] = b; w += 1
                continue
            }
            if d2 < b.hitDistanceSquared {
                if invincible || tick < shieldUntilTick { continue }
                lifeLeft -= 1
                if lifeLeft <= 0 { outcome = .hit; return }   // ライフ1・HP が尽きたとき: 以前と同じく、その場で終了
                if lifeMode == .lives {
                    shieldUntilTick = tick + Int((Simulation.lifeShieldSeconds / dt).rounded())
                    hitFlash = 0.5
                } else {
                    hitFlash = 0.15
                }
                continue   // 当たった弾は消える
            }
            if countsGrazes && !b.grazed && d2 < b.grazeDistanceSquared {
                b.grazed = true
                grazeCount += 1
                grazedThisStep.append(b)
            }
            bullets[w] = b; w += 1
        }
        bullets.removeSubrange(w...)
        bullets.append(contentsOf: born)
        // 竜王の範囲攻撃
        if !dragon.zones.isEmpty {
            for z in dragon.zones where dragonZoneHits(z) {
                if dragonHit(bind: z.bind, kill: z.kill) { return }
            }
        }
        // 羊王の、のびた餅
        if !dragon.sheep.pairs.isEmpty && sheepStrandHits() {
            if dragonHit(bind: 0, kill: false) { return }
        }
        if waveT >= spec.limit {
            if waveIndex + 1 < specs.count {
                // 連戦の途中: ボスの場面は、時間切れで失敗。生き残る場面は、クリアして次へ
                // 「雑魚を全部倒したら次へ」の場面も、倒しきれなければ失敗
                if (spec.boss && !spec.damage) || spec.mooksClear { outcome = .timeUp } else { advanceWave() }
            } else {
                outcome = ((isBoss && !isDamageRace) || spec.mooksClear) ? .timeUp : .cleared
            }
        }
    }
}

extension Simulation {
    public struct Result: Equatable, Sendable {
        public var outcome: Outcome
        /// 終了時のステップ数
        public var steps: Int
        public var bulletCount: Int
        public var hp: Int
        /// 終了時の弾の位置から作ったハッシュ（完全一致の確認用）
        public var bulletHash: UInt32
        /// 弾の位置を、小数第3位に丸めて作ったハッシュ(sin/cos の最後の桁の違いに左右されない。サーバーとの一致の確認用)
        public var bulletHashCoarse: UInt32
    }

    /// 入力列を再生して結果を返す。入力が尽きたら動かさずに続ける
    public static func run(stage: Stage, moves: [Move], month: Int = 0) -> Result {
        var sim = Simulation(stage: stage, month: month)
        let limit = (stage.timeLimitSec + 3) * 120 + 144
        while sim.outcome == .playing && sim.tick < limit {
            sim.step(sim.tick < moves.count ? moves[sim.tick] : .zero)
        }
        return sim.result
    }

    public var result: Result {
        var h = FNV1a()
        for b in bullets {
            for q in [b.x, b.y] {
                let bits = q.bitPattern
                for shift in stride(from: 0, to: 64, by: 8) { h.add(UInt8((bits >> UInt64(shift)) & 0xFF)) }
            }
        }
        var c = FNV1a()
        for b in bullets { for q in [b.x, b.y] { c.add(Int32((q * 1000).rounded())) } }
        return Result(outcome: outcome, steps: tick, bulletCount: bullets.count, hp: hp, bulletHash: h.value, bulletHashCoarse: c.value)
    }
}
