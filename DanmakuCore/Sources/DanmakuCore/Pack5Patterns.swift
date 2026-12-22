import Foundation

// 弾幕パック5(1.7.0)の8パターン。針(ニードル)と光線(ビーム)。
// サーバーの firebase/functions/src/pack5.ts に、同じ計算がある(式を変えたら、両方を直して照合データを作り直す)。

extension Emit {
    /// パック5の弾の出し方(Emit.emitCore から呼ぶ)
    static func emitPack5(_ m: Emitter, shot k: Int, cx: Double, cy: Double, px: Double, py: Double,
                          rng: inout Mulberry32, into out: inout [Bullet]) {
        let sp = m.v * 60
        let n = max(1, m.c)
        let deg = Double.pi / 180
        let off = Double(m.a) * deg
        let W = DanmakuConfig.width
        let needleLook = BulletLook.code(.needle)
        func push(_ b: Bullet) { if out.count < DanmakuConfig.maxBullets { out.append(b) } }
        /// 針: 3つの粒を、進む向きに 6px ずつ並べる(パック3のニードルと同じ)
        func needle(_ x: Double, _ y: Double, _ a: Double, _ speed: Double, script: Int = 0) {
            for s in 0..<3 {
                var q = Bullet(x: x - cos(a) * 6 * Double(s), y: y - sin(a) * 6 * Double(s), vx: cos(a) * speed, vy: sin(a) * speed, color: m.k, script: script)
                q.look = needleLook
                push(q)
            }
        }
        func fan(_ base: Double, _ j: Int) -> Double { base + (n > 1 ? (Double(j) / Double(n - 1) - 0.5) * m.r * deg : 0) }
        switch m.t {
        case .needleRing:
            // 針の輪。r は 1 回ごとの回転
            for j in 0..<n { needle(cx, cy, Double(j) * 2 * Double.pi / Double(n) + Double(k) * m.r * deg + off, sp) }
        case .needleRain:
            // 針の雨: 画面の上に、ばらばらの横の位置で針が顔を出し、0.6 秒止まってから、まっすぐ速く落ちる
            for _ in 0..<n {
                let x = 12 + rng.next() * (W - 24)
                for s in 0..<3 {
                    push(holdBullet(x: x, y: 14 - 6 * Double(s), delay: 0.6, speed: sp * 1.4, angle: Double.pi / 2, look: needleLook, color: m.k))
                }
            }
        case .needleChase:
            // 追い針: 自機狙いの扇。少し進んで止まり、自機のほうへ向き直って飛ぶ(停止弾と同じ動き)
            let b = atan2(py - cy, px - cx) + off
            for j in 0..<n { needle(cx, cy, fan(b, j), sp, script: 1) }
        case .needleSpiral:
            // 針の渦: 逆まわりの2本の渦。r は 1 回ごとに回る角度
            for j in 0..<n {
                let a = Double(j) * 2 * Double.pi / Double(n) + off
                needle(cx, cy, a + Double(k) * m.r * deg, sp)
                needle(cx, cy, a - Double(k) * m.r * deg, sp)
            }
        case .wideBeam:
            // 極太ビーム: 自機狙い。n 本を r の扇に
            let b = atan2(py - cy, px - cx) + off
            for j in 0..<n {
                var q = Bullet.beam(x: cx, y: cy, angle: fan(b, j), color: m.k, fireTime: 0.9)
                q.radius = 30
                push(q)
            }
        case .twinBeam:
            // 並行ビーム: 自機のほうへ、横に 44px ずつ離して並べた n 本
            let a = atan2(py - cy, px - cx) + off
            for j in 0..<n {
                let d = (Double(j) - Double(n - 1) / 2) * 44
                push(Bullet.beam(x: cx - sin(a) * d, y: cy + cos(a) * d, angle: a, color: m.k, fireTime: 0.7))
            }
        case .spinBeam:
            // 回転ビーム: 等しい角度の n 本が、2.4 秒かけて r 度まわる(向きは撃つたびに入れ替わる)
            let fire = 2.4
            let sweep = max(20, abs(m.r)) * 1.5 * deg * (k % 2 == 0 ? 1 : -1)
            for j in 0..<n {
                push(Bullet.beam(x: cx, y: cy, angle: Double(j) * 2 * Double.pi / Double(n) + Double.pi / 2 + Double.pi / Double(n) + off, color: m.k, sweep: sweep / fire, fireTime: fire))
            }
        case .fanBeam:
            // 扇ビーム: 自機のほうを中心にした扇の端から順に、0.15 秒ずつ遅らせて撃つ(端は撃つたびに入れ替わる)
            let b = atan2(py - cy, px - cx) + off
            for j in 0..<n {
                var q = Bullet.beam(x: cx, y: cy, angle: fan(b, k % 2 == 0 ? j : n - 1 - j), color: m.k, fireTime: 0.35)
                q.charge = DanmakuConfig.beamCharge + 0.15 * Double(j)
                push(q)
            }
        default:
            break
        }
    }
}

public extension Pattern {
    /// パック5のパターンを、エディタで選んだときの初期値(間隔・数・速さ・角度)
    var pack5Defaults: (i: Double, c: Int, v: Double, r: Double)? {
        switch self {
        case .needleRing: return (1.0, 12, 2.6, 8)
        case .needleRain: return (0.5, 3, 3.0, 0)
        case .needleChase: return (1.4, 5, 2.4, 70)
        case .needleSpiral: return (0.2, 2, 2.4, 13)
        case .wideBeam: return (3.0, 1, 2.0, 60)
        case .twinBeam: return (2.6, 3, 2.0, 0)
        case .spinBeam: return (4.2, 3, 2.0, 40)
        case .fanBeam: return (3.0, 5, 2.0, 80)
        default: return nil
        }
    }
}
