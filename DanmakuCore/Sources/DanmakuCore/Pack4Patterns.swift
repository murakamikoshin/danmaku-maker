import Foundation

// 弾幕パック4(1.6.0)の11パターン。弾の出し方と、専用の弾の動き(印 = script 50〜56)。
// サーバーの firebase/functions/src/pack4.ts に、同じ計算がある(式を変えたら、両方を直して照合データを作り直す)。

extension Bullet {
    /// 予告の印(警報の豪雨の帯・包囲網の円)。当たらない。fuse 秒で消える。u1 は帯の半分の幅・円の半径、u3 は形(0 帯、1 円)
    public static let markScript = 50
    /// ピンボール: 上下左右の壁で、あと u0 回はね返る
    public static let pinballScript = 51
    /// ループ弾: 左右の端を越えると、反対の端から出てくる(あと u0 回)
    public static let wrapScript = 52
    /// ステップ弾: u0 秒進んで u0 秒止まる、をくり返す
    public static let stepScript = 53
    /// 振り子: (u0, u1) を中心に、半径が速さ maxSpeed で広がり、角度が u2 を中心に ±u3 ラジアンで揺れる(turn がラジアン/秒、fuse が位相)
    public static let pendulumScript = 54
    /// 近接信管: 自機から u0 px まで近づくと、小さな弾の輪にはじける
    public static let proximityScript = 55
    /// スライドする光線の印は使わず、光線(チャージビーム)の gravity を横の速さ(px/秒)として使う(撃っている間だけ動く)

    /// 予告の印の形
    public var markIsCircle: Bool { script == Bullet.markScript && u3 == 1 }
    /// 予告の印か(当たらない。見た目だけ)
    public var isMark: Bool { script == Bullet.markScript }

    /// 近接信管がはじけたときの弾の数と、速さの割合
    public static let proximityCount = 6
    static let proximitySpeed = 0.55

    /// パック4の弾の1ステップ。パック4の弾でなければ nil
    mutating func advancePack4Script(dt: Double, playerX: Double, playerY: Double) -> BulletMotion? {
        switch script {
        case Bullet.markScript:
            age += dt
            return age >= fuse ? .gone : .alive
        case Bullet.pinballScript:
            x += vx * dt; y += vy * dt
            if u0 > 0 {
                let W = DanmakuConfig.width, H = DanmakuConfig.height
                if x < 0 { x = -x; vx = -vx; u0 -= 1 }
                else if x > W { x = 2 * W - x; vx = -vx; u0 -= 1 }
                if u0 > 0 {
                    if y < 0 && vy < 0 { y = -y; vy = -vy; u0 -= 1 }
                    else if y > H && vy > 0 { y = 2 * H - y; vy = -vy; u0 -= 1 }
                }
            }
            return .alive
        case Bullet.wrapScript:
            x += vx * dt; y += vy * dt
            if u0 > 0 {
                let W = DanmakuConfig.width
                if x < -6 { x += W + 12; u0 -= 1 }
                else if x > W + 6 { x -= W + 12; u0 -= 1 }
            }
            return .alive
        case Bullet.stepScript:
            age += dt
            let k = (age / u0).rounded(.down)
            if k.truncatingRemainder(dividingBy: 2) == 0 { x += vx * dt; y += vy * dt }
            return .alive
        case Bullet.pendulumScript:
            age += dt
            let r = maxSpeed * age
            let ang = u2 + u3 * sin(turn * age + fuse)
            x = u0 + cos(ang) * r
            y = u1 + sin(ang) * r
            return .alive
        case Bullet.proximityScript:
            x += vx * dt; y += vy * dt
            let dx = x - playerX, dy = y - playerY
            return dx * dx + dy * dy < u0 * u0 ? .burst : .alive
        default:
            return nil
        }
    }

    /// 近接信管がはじけて出る、小さな弾の輪(進む向きから、等しい角度で)
    func proximityChildren() -> [Bullet] {
        let speed = (vx * vx + vy * vy).squareRoot() * Bullet.proximitySpeed
        let base = atan2(vy, vx)
        let n = burstN > 0 ? burstN : Bullet.proximityCount
        return (0..<n).map { j in
            let a = base + Double(j) * 2 * Double.pi / Double(n)
            var c = Bullet(x: x, y: y, vx: cos(a) * speed, vy: sin(a) * speed, color: color)
            inherit(into: &c)
            return c
        }
    }
}

extension Emit {
    /// パック4の弾の出し方(Emit.emitCore から呼ぶ)
    static func emitPack4(_ m: Emitter, shot k: Int, cx: Double, cy: Double, px: Double, py: Double,
                          rng: inout Mulberry32, into out: inout [Bullet]) {
        let sp = m.v * 60
        let n = max(1, m.c)
        let deg = Double.pi / 180
        let off = Double(m.a) * deg
        let W = DanmakuConfig.width, H = DanmakuConfig.height
        func push(_ b: Bullet) { if out.count < DanmakuConfig.maxBullets { out.append(b) } }
        /// 自機狙いの扇で、j 番目の向き
        func fan(_ base: Double, _ j: Int) -> Double { base + (n > 1 ? (Double(j) / Double(n - 1) - 0.5) * m.r * deg : 0) }
        func mark(x: Double, y: Double, size: Double, circle: Bool, time: Double) -> Bullet {
            var b = Bullet(x: x, y: y, vx: 0, vy: 0, color: m.k, script: Bullet.markScript)
            b.fuse = time; b.u1 = size; b.u3 = circle ? 1 : 0
            return b
        }
        switch m.t {
        case .zoneRain:
            // 警報の豪雨: 自機のいる横の位置に、縦の帯の予告を 0.9 秒出し、その帯の中に、上から弾を一気に降らせる。
            // r は帯の幅(px。20〜90 に収める)
            let half = min(90, max(20, abs(m.r))) / 2 + 10
            let x0 = min(W - half, max(half, px))
            push(mark(x: x0, y: H / 2, size: half, circle: false, time: 1.3))
            for _ in 0..<n {
                let x = x0 + (rng.next() * 2 - 1) * half
                let delay = 0.9 + rng.next() * 0.35
                let speed = sp * (0.9 + rng.next() * 0.3)
                push(holdBullet(x: x, y: -6, delay: delay, speed: speed, angle: Double.pi / 2, look: 0, color: m.k))
            }
        case .encircle:
            // 包囲網: 自機のまわりに円の予告を 0.8 秒出し、その円の上に並んだ弾が、いっせいに中心へ向かって閉じてくる
            let R = 110.0
            push(mark(x: px, y: py, size: R, circle: true, time: 0.8))
            for j in 0..<n {
                let a = Double(j) * 2 * Double.pi / Double(n) + Double(k) * 0.4 + off
                // 画面の外になる場所には置かない(そこが逃げ道になる)
                let x = px + cos(a) * R, y = py + sin(a) * R
                if x < -10 || x > W + 10 || y < -10 || y > H + 10 { continue }
                push(holdBullet(x: x, y: y, delay: 0.8, speed: sp * 0.8, angle: a + Double.pi, look: 0, color: m.k))
            }
        case .slideLaser:
            // スライドレーザー: 画面の端に縦の光線をためて、撃ちながら反対側へ横に動かす(左右は撃つたびに入れ替わる)。
            // n 本を 36px おきに並べる
            let fromLeft = k % 2 == 0
            let speed = sp * 0.9 * (fromLeft ? 1 : -1)
            for j in 0..<n {
                let x = fromLeft ? 8 + Double(j) * 36 : W - 8 - Double(j) * 36
                var q = Bullet.beam(x: x, y: -10, angle: Double.pi / 2, color: m.k, fireTime: 2.2)
                q.gravity = speed
                push(q)
            }
        case .uprising:
            // 突き上げ: 画面の下の端から、ばらばらの横の位置で、上へゆっくり突き上げる(少しだけ斜め)
            for _ in 0..<n {
                let x = 12 + rng.next() * (W - 24)
                let a = -Double.pi / 2 + (rng.next() - 0.5) * 0.4
                push(Bullet(x: x, y: H + 6, vx: cos(a) * sp * 0.6, vy: sin(a) * sp * 0.6, color: m.k))
            }
        case .pinball:
            // ピンボール: 自機狙いの扇。上下左右の壁で、3回はね返る
            let b = atan2(py - cy, px - cx) + off
            for j in 0..<n {
                let a = fan(b, j)
                var q = Bullet(x: cx, y: cy, vx: cos(a) * sp, vy: sin(a) * sp, color: m.k, script: Bullet.pinballScript)
                q.u0 = 3
                push(q)
            }
        case .wrapShot:
            // ループ弾: 輪に撃つ。左右の端を越えると、反対の端から出てくる(1回)。r は 1 回ごとの回転
            for j in 0..<n {
                let a = Double(j) * 2 * Double.pi / Double(n) + Double(k) * m.r * deg + off
                var q = Bullet(x: cx, y: cy, vx: cos(a) * sp, vy: sin(a) * sp, color: m.k, script: Bullet.wrapScript)
                q.u0 = 1
                push(q)
            }
        case .trailDrop:
            // 置き土産: 自機狙いの扇。進んだ跡に 0.25 秒ごとに弾を置いていき、置いた弾は 1.2 秒で消える
            let b = atan2(py - cy, px - cx) + off
            for j in 0..<n {
                let a = fan(b, j)
                let vx = cos(a) * sp, vy = sin(a) * sp
                push(Bullet(x: cx, y: cy, vx: vx, vy: vy, color: m.k))
                var s = 1
                while s <= 12 {
                    let t = Double(s) * 0.25
                    let x = cx + vx * t, y = cy + vy * t
                    if x < -8 || x > W + 8 || y < -8 || y > H + 8 { break }
                    push(holdBullet(x: x, y: y, delay: t, speed: 0, angle: a, look: 0, color: m.k, lifetime: 1.2))
                    s += 1
                }
            }
        case .stepShot:
            // ステップ弾: 輪に撃つ。0.3 秒進んで 0.3 秒止まる、をくり返す(進むときは速め)。r は 1 回ごとの回転
            for j in 0..<n {
                let a = Double(j) * 2 * Double.pi / Double(n) + Double(k) * m.r * deg + off
                var q = Bullet(x: cx, y: cy, vx: cos(a) * sp * 1.6, vy: sin(a) * sp * 1.6, color: m.k, script: Bullet.stepScript)
                q.u0 = 0.3
                push(q)
            }
        case .pendulum:
            // 振り子: 下へ向かって広がりながら、扇の形に大きく左右へ揺れる。r は揺れの幅(度。10〜80 に収める)
            let amp = min(80, max(10, abs(m.r))) * deg
            for j in 0..<n {
                var q = Bullet(x: cx, y: cy, vx: 0, vy: 0, color: m.k, turn: 2.2, script: Bullet.pendulumScript)
                q.u0 = cx; q.u1 = cy; q.u2 = Double.pi / 2 + off; q.u3 = amp
                q.maxSpeed = sp * 0.7
                q.fuse = Double(j) * 2 * Double.pi / Double(n) + Double(k) * 0.7
                push(q)
            }
        case .constellation:
            // 星座: 画面の上半分のばらばらの場所に、星が光って止まり、合図でいっせいに自機のいた場所へ飛ぶ(自機の近くには出さない)
            for _ in 0..<n {
                var x = 20 + rng.next() * (W - 40)
                let y = 30 + rng.next() * (H * 0.55 - 30)
                if abs(x - px) < 60 && abs(y - py) < 90 { x = x < px ? max(20, px - 60) : min(W - 20, px + 60) }
                let a = atan2(py - y, px - x)
                push(Bullet(x: x, y: y, vx: cos(a) * sp, vy: sin(a) * sp, color: m.k, script: 3))
            }
        case .proximity:
            // 近接信管: 自機狙いの扇。自機から 64px まで近づくと、小さな弾の輪にはじける
            let b = atan2(py - cy, px - cx) + off
            for j in 0..<n {
                let a = fan(b, j)
                var q = Bullet(x: cx, y: cy, vx: cos(a) * sp, vy: sin(a) * sp, color: m.k, script: Bullet.proximityScript)
                q.u0 = 64
                push(q)
            }
        default:
            break
        }
    }
}

public extension Pattern {
    /// パック4のパターンを、エディタで選んだときの初期値(間隔・数・速さ・角度)
    var pack4Defaults: (i: Double, c: Int, v: Double, r: Double)? {
        switch self {
        case .zoneRain: return (2.6, 18, 2.6, 60)
        case .encircle: return (2.8, 12, 1.6, 0)
        case .slideLaser: return (4.0, 1, 1.6, 0)
        case .uprising: return (1.2, 4, 1.6, 0)
        case .pinball: return (1.6, 4, 2.2, 40)
        case .wrapShot: return (1.4, 10, 1.8, 10)
        case .trailDrop: return (2.0, 3, 2.0, 50)
        case .stepShot: return (1.2, 12, 1.6, 15)
        case .pendulum: return (1.0, 6, 1.6, 45)
        case .constellation: return (2.4, 8, 2.0, 0)
        case .proximity: return (1.4, 3, 1.8, 30)
        default: return nil
        }
    }
}
