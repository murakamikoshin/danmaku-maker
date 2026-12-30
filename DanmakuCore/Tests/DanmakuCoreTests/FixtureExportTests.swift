import XCTest
@testable import DanmakuCore

/// サーバー(TypeScript)側のゲーム再現が、この Swift 版と一致するかを確かめるための「正解データ」を書き出す。
/// 環境変数 EXPORT_SIM_FIXTURES にファイルの場所を渡したときだけ動く(普段のテストでは何もしない)。
final class FixtureExportTests: XCTestCase {
    struct Case: Codable {
        var name: String
        var stage: Stage
        var shot: String
        var replay: String
        var steps: Int
        var expect: Expect
    }
    struct Expect: Codable {
        var outcome: String
        var tick: Int
        var hp: Int
        var damage: Int
        var lifeLeft: Int
        var wave: Int
        var defeats: Int
        var bulletCount: Int
        var bulletHash: UInt32
        var bulletHashCoarse: UInt32
    }

    /// 決まった乱数で、操作記録を作る
    private struct XorShift {
        var s: UInt64
        mutating func next() -> UInt64 { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return s }
        mutating func unit() -> Double { Double(next() % 1_000_000) / 1_000_000 }
    }

    private func moves(style: Int, count: Int, seed: UInt64) -> [Move] {
        var r = XorShift(s: seed &* 2654435761 &+ 88172645463325252)
        var out: [Move] = []
        var dx = 0, dy = 0
        for i in 0..<count {
            switch style {
            case 0: out.append(.zero)                                       // 動かない
            case 1:                                                          // ランダムに動く(しばらく同じ向き)
                if i % 24 == 0 { dx = Int(r.unit() * 8) - 4; dy = Int(r.unit() * 6) - 3 }
                out.append(Move(dx: Int8(dx), dy: Int8(dy)))
            case 2: out.append(Move(dx: Int8((i / 90) % 2 == 0 ? 3 : -3), dy: 0))   // 左右に往復
            case 4:                                                          // ボスへまっすぐ上がり、ボスのまわりで揺れる(体当たりの確認用)
                if i < 200 { out.append(Move(dx: 0, dy: -4)) }
                else { out.append(Move(dx: Int8((i / 30) % 2 == 0 ? 4 : -4), dy: Int8((i / 45) % 2 == 0 ? 2 : -2))) }
            default:                                                         // 大きく速く動く
                if i % 12 == 0 { dx = Int(r.unit() * 40) - 20; dy = Int(r.unit() * 30) - 15 }
                out.append(Move(dx: Int8(dx), dy: Int8(dy)))
            }
        }
        return out
    }

    /// 弾幕作成モードで描いた軌道の見本(左右に揺れながら下へ進み、最後は速く横へ抜ける)
    static let samplePath: [Double] = PathData.sanitized((0..<36).flatMap { i -> [Double] in
        let t = Double(i)
        return [70 * sin(t * 0.3), t * 5.5 + (i > 30 ? Double(i - 30) * Double(i - 30) * 3 : 0)]
    }) ?? []

    private func emitters(_ patterns: [DanmakuCore.Pattern], boss: Bool) -> [Emitter] {
        let intervals: [Double] = [0.35, 0.5, 0.2, 0.8]
        let counts: [Int] = [6, 10, 3, 16]
        let speeds: [Double] = [2, 2.5, 3, 1.5]
        let angles: [Double] = [12, 40, -25, 90]
        var out: [Emitter] = []
        for (idx, p) in patterns.enumerated() {
            let x: Double = 0.3 + 0.1 * Double(idx % 5)
            let y: Double = 0.15 + 0.05 * Double(idx % 4)
            let s: Double = boss ? 0 : Double(idx) * 0.7
            let ph: Int = boss ? idx % 4 : 0
            out.append(Emitter(t: p, x: x, y: y, s: s, e: 30, i: intervals[idx % 4], c: counts[idx % 4],
                               v: speeds[idx % 4], r: angles[idx % 4], k: idx % 5, ph: ph, a: [0, 45, -90, 135][idx % 4],
                               path: p == .custom ? FixtureExportTests.samplePath : nil))
        }
        return out
    }

    func testExportFixtures() throws {
        guard let path = ProcessInfo.processInfo.environment["EXPORT_SIM_FIXTURES"] else { throw XCTSkip("書き出し先が未指定") }
        // パック3(1.4.2)より前のパターンだけ(あとから足したパターンで、これまでのケースの中身が変わらないように)
        let all: [DanmakuCore.Pattern] = DanmakuCore.Pattern.allCases.filter { !$0.isPack3 && !$0.isPack4 }
        var stages: [(String, Stage)] = []
        for (i, p) in all.enumerated() {
            stages.append(("survive-\(p.rawValue)", Stage(name: "s", mode: .survive, durationSec: 20, emitters: emitters([p, all[(i + 3) % all.count]], boss: false)).sanitized()))
        }
        stages.append(("survive-all", Stage(name: "s", mode: .survive, durationSec: 30, emitters: Array(emitters(all, boss: false).prefix(8))).sanitized()))
        stages.append(("survive-all2", Stage(name: "s", mode: .survive, durationSec: 30, emitters: Array(emitters(Array(all.suffix(8)), boss: false))).sanitized()))
        stages.append(("survive-homing", Stage(name: "s", mode: .survive, durationSec: 20, emitters: [Emitter(t: .homing, x: 0.5, y: 0.1, s: 0, e: 20, i: 0.9, c: 3, v: 2, r: 60, k: 2)]).sanitized()))
        stages.append(("survive-lives3", Stage(name: "s", mode: .survive, durationSec: 20, emitters: emitters([.aim, .spiral], boss: false), lifeMode: .lives, lifeCount: 3).sanitized()))
        stages.append(("survive-hp8", Stage(name: "s", mode: .survive, durationSec: 20, emitters: emitters([.rain, .ring], boss: false), lifeMode: .hp, lifeCount: 8).sanitized()))
        // チャージビーム: ためてから撃つ光線(当たり方が弾と違う)。ライフ制・HP制・ボス戦で
        let beams = [Emitter(t: .chargeBeam, x: 0.5, y: 0.1, s: 0, e: 20, i: 1.6, c: 3, v: 2, r: 50, k: 1),
                     Emitter(t: .chargeBeam, x: 0.2, y: 0.3, s: 0.8, e: 20, i: 2.2, c: 1, v: 2, r: 0, k: 3)]
        stages.append(("survive-beam-lives3", Stage(name: "s", mode: .survive, durationSec: 20, emitters: beams, lifeMode: .lives, lifeCount: 3).sanitized()))
        stages.append(("survive-beam-hp6", Stage(name: "s", mode: .survive, durationSec: 20, emitters: beams + emitters([.ring], boss: false), lifeMode: .hp, lifeCount: 6).sanitized()))
        stages.append(("survive-giant-hp5", Stage(name: "s", mode: .survive, durationSec: 20, emitters: emitters([.giantOrb, .boomerang, .sweepLaser], boss: false), lifeMode: .hp, lifeCount: 5).sanitized()))
        stages.append(("boss-sweep-boomerang", Stage(name: "b", mode: .boss, durationSec: 60, bossHp: 250, bossMove: 2, emitters: emitters([.sweepLaser, .boomerang, .giantOrb], boss: true), lifeMode: .lives, lifeCount: 4).sanitized()))
        stages.append(("survive-pack2-hp8", Stage(name: "s", mode: .survive, durationSec: 20, emitters: emitters([.mine, .meteor, .gridLaser, .gravity], boss: false), lifeMode: .hp, lifeCount: 8).sanitized()))
        stages.append(("survive-pack2b-lives3", Stage(name: "s", mode: .survive, durationSec: 20, emitters: emitters([.orbit, .snake, .bubble, .mine], boss: false), lifeMode: .lives, lifeCount: 3).sanitized()))
        stages.append(("boss-pack2", Stage(name: "b", mode: .boss, durationSec: 60, bossHp: 250, bossMove: 1, emitters: emitters([.meteor, .orbit, .bubble, .gravity], boss: true), lifeMode: .hp, lifeCount: 10).sanitized()))
        stages.append(("boss-beam", Stage(name: "b", mode: .boss, durationSec: 60, bossHp: 200, bossMove: 1, emitters: emitters([.chargeBeam, .aim], boss: true), lifeMode: .lives, lifeCount: 3).sanitized()))
        for hp in [100, 300] {
            stages.append(("boss-hp\(hp)", Stage(name: "b", mode: .boss, durationSec: 60, bossHp: hp, bossMove: 1, emitters: emitters([.ring, .aim, .sweep, .corner], boss: true)).sanitized()))
        }
        stages.append(("boss-lives5", Stage(name: "b", mode: .boss, durationSec: 60, bossHp: 200, bossMove: 2, emitters: emitters([.spiral, .sideL, .sideR], boss: true), lifeMode: .lives, lifeCount: 5).sanitized()))
        for size in [0, 2] {
            stages.append(("boss-size\(size)", Stage(name: "b", mode: .boss, durationSec: 60, bossHp: 300, bossMove: 1, emitters: emitters([.ring, .aim, .sweep], boss: true), bossSize: size, mooks: 1, bossLook: 2, mookLook: 3).sanitized()))
        }
        stages.append(("boss-unlimited", Stage(name: "b", mode: .boss, durationSec: 0, bossHp: 700, bossMove: 1, emitters: emitters([.ring, .homing, .sideL], boss: true)).sanitized()))
        stages.append(("boss-firepoint", Stage(name: "b", mode: .boss, durationSec: 60, bossHp: 300, bossMove: 1, emitters: [
            Emitter(t: .spiral, x: 0.15, y: 0.45, s: 0, e: 30, i: 0.2, c: 3, v: 2, r: 11, k: 1, ph: 0, p: 1),
            Emitter(t: .aim, x: 0.85, y: 0.3, s: 0, e: 30, i: 0.7, c: 5, v: 2.5, r: 40, k: 3, ph: 0, p: 1),
            Emitter(t: .ring, x: 0.5, y: 0.2, s: 0, e: 30, i: 1.0, c: 12, v: 1.5, r: 6, k: 0, ph: 0, p: 0)]).sanitized()))
        let seqEm: [Emitter] = [
            Emitter(t: .spiral, x: 0.5, y: 0.15, s: 0, e: 20, i: 0.25, c: 3, v: 1.8, r: 11, k: 1),
            Emitter(t: .aim, x: 0.3, y: 0.3, s: 2, e: 20, i: 0.9, c: 3, v: 2, r: 30, k: 3)]
        let bossEm: [Emitter] = [
            Emitter(t: .ring, x: 0.5, y: 0.2, s: 0, e: 60, i: 1.0, c: 12, v: 1.5, r: 6, k: 0, ph: 0, p: 0),
            Emitter(t: .homing, x: 0.5, y: 0.2, s: 0, e: 60, i: 1.6, c: 2, v: 1.6, r: 45, k: 2, ph: 2, p: 0),
            Emitter(t: .flower, x: 0.2, y: 0.4, s: 0, e: 60, i: 0.9, c: 24, v: 1.8, r: 6, k: 4, ph: 3, p: 1)]
        stages.append(("seq-2waves", Stage(name: "q", mode: .sequence, durationSec: 0, emitters: [], lifeMode: .lives, lifeCount: 5, waves: [
            Wave(kind: .survive, durationSec: 10, emitters: seqEm),
            Wave(kind: .boss, durationSec: 60, bossHp: 150, bossMove: 1, emitters: bossEm)]).sanitized()))
        stages.append(("seq-4waves", Stage(name: "q", mode: .sequence, durationSec: 0, emitters: [], lifeMode: .hp, lifeCount: 15, waves: [
            Wave(kind: .boss, durationSec: 30, bossHp: 100, bossMove: 0, emitters: bossEm),
            Wave(kind: .boss, durationSec: 30, bossHp: 100, bossMove: 2, emitters: bossEm, warning: true, defeat: 3),
            Wave(kind: .survive, durationSec: 10, emitters: seqEm),
            Wave(kind: .boss, durationSec: 60, bossHp: 250, bossMove: 1, emitters: bossEm)]).sanitized()))
        stages.append(("seq-survive-only", Stage(name: "q", mode: .sequence, durationSec: 0, emitters: [], waves: [
            Wave(kind: .survive, durationSec: 10, emitters: [Emitter(t: .sideL, x: 0.5, y: 0.1, s: 0, e: 10, i: 2, c: 1, v: 1, r: 0)]),
            Wave(kind: .survive, durationSec: 10, emitters: [Emitter(t: .sideR, x: 0.5, y: 0.1, s: 0, e: 10, i: 2, c: 1, v: 1, r: 0)])]).sanitized()))
        stages.append(("boss-unlimited-lives", Stage(name: "b", mode: .boss, durationSec: 0, bossHp: 400, bossMove: 0, emitters: emitters([.aim, .corner], boss: true), lifeMode: .lives, lifeCount: 5).sanitized()))
        stages.append(("damage-easy", Stage(name: "d", mode: .damage, durationSec: 30, bossMove: 1, emitters: emitters([.ring], boss: true)).sanitized()))
        stages.append(("damage-moving", Stage(name: "d", mode: .damage, durationSec: 30, bossMove: 2, emitters: emitters([.aim, .rain, .corner], boss: true), lifeMode: .hp, lifeCount: 12).sanitized()))
        stages.append(("damage-empty", Stage(name: "d", mode: .damage, durationSec: 60, bossMove: 0, emitters: [Emitter(t: .ring, x: 0.5, y: 0.2, s: 0, e: 30, i: 2, c: 1, v: 1, r: 0, k: 0, ph: 3)]).sanitized()))

        // 堕天使(専用の位置・当たり判定)と覚醒。ここより前の並びは変えない(操作記録の乱数が変わるため)
        stages.append(("boss-angel", Stage(name: "b", mode: .boss, durationSec: 60, bossHp: 300, emitters: emitters([.ring, .aim, .sweep], boss: true), bossLook: 5, awaken: 3).sanitized()))
        stages.append(("boss-angel-lives3", Stage(name: "b", mode: .boss, durationSec: 60, bossHp: 200, emitters: emitters([.spiral, .homing], boss: true), lifeMode: .lives, lifeCount: 3, bossLook: 5, awaken: 2).sanitized()))
        stages.append(("damage-angel", Stage(name: "d", mode: .damage, durationSec: 30, emitters: emitters([.ring, .aim], boss: true), bossLook: 5).sanitized()))
        stages.append(("seq-angel", Stage(name: "q", mode: .sequence, durationSec: 0, emitters: [], lifeMode: .hp, lifeCount: 12, waves: [
            Wave(kind: .boss, durationSec: 30, bossHp: 100, bossMove: 2, emitters: bossEm),
            Wave(kind: .boss, durationSec: 60, bossHp: 250, bossMove: 0, emitters: bossEm, bossLook: 5, awaken: 3)]).sanitized()))

        // 堕天使の専用の技(覚醒の前と後)。ここより前の並びは変えない
        func angel(_ list: [(DanmakuCore.Pattern, Double, Int, Double, Int)], awaken: Int?, mode: DanmakuCore.Mode = .boss) -> Stage {
            let ems = list.enumerated().map { idx, q in
                Emitter(t: q.0, x: 0.5, y: 0.2, s: 0, e: 60, i: q.1, c: q.2, v: q.3, r: Double(q.4), k: idx % 5, ph: 0, p: 0)
            }
            return Stage(name: "a", mode: mode, durationSec: 60, bossHp: mode == .boss ? 300 : nil, emitters: ems, lifeMode: .hp, lifeCount: 20, bossLook: 5, awaken: awaken).sanitized()
        }
        stages.append(("angel-feather-halo", angel([(.angelFeather, 0.5, 7, 3.8, 0), (.angelHalo, 2.0, 22, 4.0, 0)], awaken: 2)))
        stages.append(("angel-twin-cross", angel([(.angelTwin, 0.3, 4, 2.3, 10), (.angelCross, 2.0, 1, 2.0, 0)], awaken: 2)))
        stages.append(("angel-paradise", angel([(.angelParadise, 1.2, 23, 1.1, 29), (.angelFeather, 0.8, 5, 3.5, 0)], awaken: 3)))
        stages.append(("angel-damage-all", angel([(.angelTwin, 0.4, 3, 2.0, 8), (.angelHalo, 2.0, 18, 3.0, 0), (.angelParadise, 1.5, 20, 1.0, 0)], awaken: nil, mode: .damage)))

        // ボスの新しい動き(上下・円・8の字・ワープ)と、15秒までの発射間隔・弾の形の指定(見た目だけ)。ここより前の並びは変えない
        for mv in 3...6 {
            stages.append(("boss-move\(mv)", Stage(name: "b", mode: .boss, durationSec: 60, bossHp: 400, bossMove: mv, emitters: emitters([.ring, .aim, .spiral, .homing], boss: true), lifeMode: .hp, lifeCount: 10).sanitized()))
        }
        stages.append(("damage-move6", Stage(name: "d", mode: .damage, durationSec: 60, bossMove: 6, emitters: emitters([.aim, .flower], boss: true), lifeMode: .hp, lifeCount: 12).sanitized()))
        stages.append(("seq-newmoves", Stage(name: "q", mode: .sequence, durationSec: 0, emitters: [], lifeMode: .hp, lifeCount: 15, waves: [
            Wave(kind: .boss, durationSec: 30, bossHp: 100, bossMove: 4, emitters: bossEm),
            Wave(kind: .boss, durationSec: 30, bossHp: 100, bossMove: 6, emitters: bossEm)]).sanitized()))
        stages.append(("survive-slow-interval", Stage(name: "s", mode: .survive, durationSec: 45, emitters: [
            Emitter(t: .ring, x: 0.5, y: 0.2, s: 0, e: 45, i: 15, c: 24, v: 1.5, r: 6, k: 1),
            Emitter(t: .aim, x: 0.3, y: 0.2, s: 0, e: 45, i: 7.5, c: 7, v: 2, r: 30, k: 2, sh: 1),
            Emitter(t: .swirl, x: 0.7, y: 0.15, s: 0, e: 45, i: 3.5, c: 6, v: 1.8, r: 13, k: 3, sh: 2)]).sanitized()))
        stages.append(("boss-slow-interval", Stage(name: "b", mode: .boss, durationSec: 60, bossHp: 300, bossMove: 5, emitters: [
            Emitter(t: .ring, x: 0.5, y: 0.2, s: 0, e: 60, i: 12, c: 20, v: 1.5, r: 6, k: 0, ph: 1),
            Emitter(t: .homing, x: 0.5, y: 0.2, s: 0, e: 60, i: 5, c: 3, v: 1.6, r: 45, k: 2, ph: 0)], lifeMode: .lives, lifeCount: 4).sanitized()))
        // 逆向きの動き(円・8の字・横ゆっくり・横はやい)
        for mv in 7...10 {
            stages.append(("boss-move\(mv)", Stage(name: "b", mode: .boss, durationSec: 60, bossHp: 400, bossMove: mv, emitters: emitters([.ring, .aim, .spiral, .homing], boss: true), lifeMode: .hp, lifeCount: 10).sanitized()))
        }

        // 左右反転(線対称)とボスの位置の指定
        stages.append(("mirror-mix", Stage(name: "m", mode: .boss, durationSec: 60, bossHp: 400, bossMove: 4, emitters: [
            Emitter(t: .spiral, x: 0.5, y: 0.2, s: 0, e: 60, i: 1.2, c: 10, v: 1.8, r: 14, k: 1, ph: 0, mir: 1),
            Emitter(t: .aim, x: 0.5, y: 0.2, s: 0, e: 60, i: 2, c: 5, v: 2, r: 40, k: 2, ph: 0, mir: 1),
            Emitter(t: .swirl, x: 0.3, y: 0.2, s: 0, e: 60, i: 1.5, c: 8, v: 1.6, r: 10, k: 3, ph: 0, p: 1, mir: 1),
            Emitter(t: .boomerang, x: 0.7, y: 0.25, s: 0, e: 60, i: 2.5, c: 6, v: 1.7, r: 12, k: 4, ph: 0, p: 1, mir: 1)], lifeMode: .hp, lifeCount: 10).sanitized()))
        stages.append(("boss-home", Stage(name: "h", mode: .boss, durationSec: 60, bossHp: 400, bossMove: 5, emitters: emitters([.ring, .aim, .spiral], boss: true), lifeMode: .hp, lifeCount: 10, bossX: 0.75, bossY: 0.3).sanitized()))
        stages.append(("damage-home", Stage(name: "h", mode: .damage, durationSec: 60, bossMove: 2, emitters: emitters([.aim, .flower], boss: true), lifeMode: .hp, lifeCount: 12, bossX: 0.25, bossY: 0.1).sanitized()))

        // 九尾の巫女の専用の技(通常と覚醒、鏡写し、連戦)。ここより前の並びは変えない
        func kitsune(_ list: [(DanmakuCore.Pattern, Double, Int, Double, Int)], awaken: Int?, mode: DanmakuCore.Mode = .boss, mir: Int? = nil) -> Stage {
            let ems = list.enumerated().map { idx, q in
                Emitter(t: q.0, x: 0.5, y: 0.2, s: 0, e: 60, i: q.1, c: q.2, v: q.3, r: Double(q.4), k: idx % 5, ph: 0, p: 0, mir: mir)
            }
            return Stage(name: "k", mode: mode, durationSec: 60, bossHp: mode == .boss ? 300 : nil, emitters: ems, lifeMode: .hp, lifeCount: 20, bossLook: 6, awaken: awaken).sanitized()
        }
        stages.append(("kitsune-lanterns-barrier", kitsune([(.kitsuneLanterns, 0.1, 9, 3.2, 0), (.kitsuneBarrier, 0.65, 12, 2.0, 0)], awaken: nil)))
        stages.append(("kitsune-lanterns-barrier-aw", kitsune([(.kitsuneLanterns, 0.1, 9, 3.2, 0), (.kitsuneBarrier, 0.65, 12, 2.0, 0)], awaken: 2)))
        stages.append(("kitsune-sunshower-torii", kitsune([(.kitsuneSunshower, 0.05, 8, 2.2, 0), (.kitsuneTorii, 0.45, 22, 1.4, 60)], awaken: nil)))
        stages.append(("kitsune-sunshower-torii-aw", kitsune([(.kitsuneSunshower, 0.05, 8, 2.2, 0), (.kitsuneTorii, 0.45, 22, 1.4, 60)], awaken: 2)))
        stages.append(("kitsune-dance-aw-mirror", kitsune([(.kitsuneDance, 0.05, 9, 2.2, 0), (.kitsuneBarrier, 0.65, 12, 2.0, 0)], awaken: 3, mir: 1)))
        stages.append(("kitsune-damage-all", kitsune([(.kitsuneLanterns, 0.1, 9, 3.2, 0), (.kitsuneSunshower, 0.05, 8, 2.2, 0), (.kitsuneTorii, 0.45, 22, 1.4, 60), (.kitsuneDance, 0.05, 9, 2.2, 0)], awaken: nil, mode: .damage)))
        // 雪の女王の専用の技(通常と覚醒、鏡写し、ダメージ勝負)。ここより前の並びは変えない
        func iceQueen(_ list: [(DanmakuCore.Pattern, Double, Int, Double, Int)], awaken: Int?, mode: DanmakuCore.Mode = .boss, mir: Int? = nil) -> Stage {
            let ems = list.enumerated().map { idx, q in
                Emitter(t: q.0, x: 0.5, y: 0.2, s: 0, e: 60, i: q.1, c: q.2, v: q.3, r: Double(q.4), k: idx % 5, ph: 0, p: 0, mir: mir)
            }
            return Stage(name: "i", mode: mode, durationSec: 60, bossHp: mode == .boss ? 300 : nil, emitters: ems, lifeMode: .hp, lifeCount: 20, bossLook: 7, awaken: awaken).sanitized()
        }
        stages.append(("ice-cage-icicles", iceQueen([(.iceCage, 0.85, 6, 2.0, 0), (.iceIcicles, 0.85, 6, 1.0, 0)], awaken: nil)))
        stages.append(("ice-cage-icicles-aw", iceQueen([(.iceCage, 0.85, 6, 2.0, 0), (.iceIcicles, 0.85, 6, 1.0, 0)], awaken: 2)))
        stages.append(("ice-blizzard-freeze", iceQueen([(.iceBlizzard, 0.05, 8, 1.6, 0), (.iceFreeze, 0.5, 20, 2.5, 0)], awaken: nil)))
        stages.append(("ice-blizzard-freeze-aw", iceQueen([(.iceBlizzard, 0.05, 8, 1.6, 0), (.iceFreeze, 0.5, 20, 2.5, 0)], awaken: 2)))
        stages.append(("ice-mirror-aw-mirror", iceQueen([(.iceMirror, 0.35, 5, 3.0, 0), (.iceBlizzard, 0.05, 8, 1.6, 0), (.iceFreeze, 0.5, 20, 2.5, 0)], awaken: 3, mir: 1)))
        stages.append(("ice-damage-all", iceQueen([(.iceCage, 0.85, 6, 2.0, 0), (.iceIcicles, 0.85, 6, 1.0, 0), (.iceBlizzard, 0.05, 8, 1.6, 0), (.iceFreeze, 0.5, 20, 2.5, 0), (.iceMirror, 0.35, 5, 3.0, 0)], awaken: nil, mode: .damage)))
        // 死神の専用の技(通常と覚醒、鏡写し、ダメージ勝負)。ここより前の並びは変えない
        func reaper(_ list: [(DanmakuCore.Pattern, Double, Int, Double, Int)], awaken: Int?, mode: DanmakuCore.Mode = .boss, mir: Int? = nil) -> Stage {
            let ems = list.enumerated().map { idx, q in
                Emitter(t: q.0, x: 0.5, y: 0.2, s: 0, e: 60, i: q.1, c: q.2, v: q.3, r: Double(q.4), k: idx % 5, ph: 0, p: 0, mir: mir)
            }
            return Stage(name: "r", mode: mode, durationSec: 60, bossHp: mode == .boss ? 300 : nil, emitters: ems, lifeMode: .hp, lifeCount: 20, bossLook: 8, awaken: awaken).sanitized()
        }
        stages.append(("reaper-scythe-souls", reaper([(.reaperScythe, 2.5, 28, 1.0, 0), (.reaperSouls, 3.5, 10, 1.4, 0)], awaken: nil)))
        stages.append(("reaper-scythe-souls-aw", reaper([(.reaperScythe, 2.5, 28, 1.0, 0), (.reaperSouls, 3.5, 10, 1.4, 0)], awaken: 2)))
        stages.append(("reaper-chains-deadline", reaper([(.reaperChains, 1.15, 3, 4.0, 0), (.reaperDeadline, 1.15, 14, 1.0, 56)], awaken: nil)))
        stages.append(("reaper-chains-deadline-aw", reaper([(.reaperChains, 1.15, 3, 4.0, 0), (.reaperDeadline, 1.15, 14, 1.0, 56)], awaken: 2)))
        stages.append(("reaper-river-aw-mirror", reaper([(.reaperRiver, 0.15, 5, 2.4, 0), (.reaperScythe, 2.5, 28, 1.0, 0)], awaken: 3, mir: 1)))
        stages.append(("reaper-damage-all", reaper([(.reaperScythe, 2.5, 28, 1.0, 0), (.reaperSouls, 3.5, 10, 1.4, 0), (.reaperChains, 1.15, 3, 4.0, 0), (.reaperDeadline, 1.15, 14, 1.0, 56), (.reaperRiver, 0.15, 5, 2.4, 0)], awaken: nil, mode: .damage)))
        // 深海の魔女の専用の技(通常と覚醒、鏡写し、ダメージ勝負)。ここより前の並びは変えない
        func witch(_ list: [(DanmakuCore.Pattern, Double, Int, Double, Int)], awaken: Int?, mode: DanmakuCore.Mode = .boss, mir: Int? = nil) -> Stage {
            let ems = list.enumerated().map { idx, q in
                Emitter(t: q.0, x: 0.5, y: 0.2, s: 0, e: 60, i: q.1, c: q.2, v: q.3, r: Double(q.4), k: idx % 5, ph: 0, p: 0, mir: mir)
            }
            return Stage(name: "w", mode: mode, durationSec: 60, bossHp: mode == .boss ? 300 : nil, emitters: ems, lifeMode: .hp, lifeCount: 20, bossLook: 9, awaken: awaken).sanitized()
        }
        stages.append(("witch-abyss-bubbles", witch([(.witchAbyss, 0.15, 7, 1.8, 0), (.witchBubbles, 0.75, 4, 1.2, 0)], awaken: nil)))
        stages.append(("witch-abyss-bubbles-aw", witch([(.witchAbyss, 0.15, 7, 1.8, 0), (.witchBubbles, 0.75, 4, 1.2, 0)], awaken: 2)))
        stages.append(("witch-tentacles-ink", witch([(.witchTentacles, 0.05, 8, 2.0, 0), (.witchInk, 0.85, 3, 1.0, 0)], awaken: nil)))
        stages.append(("witch-tentacles-ink-aw", witch([(.witchTentacles, 0.05, 8, 2.0, 0), (.witchInk, 0.85, 3, 1.0, 0)], awaken: 2)))
        stages.append(("witch-maelstrom-aw-mirror", witch([(.witchMaelstrom, 0.05, 5, 1.9, 0), (.witchBubbles, 0.75, 4, 1.2, 0)], awaken: 3, mir: 1)))
        stages.append(("witch-damage-all", witch([(.witchAbyss, 0.15, 7, 1.8, 0), (.witchBubbles, 0.75, 4, 1.2, 0), (.witchTentacles, 0.05, 8, 2.0, 0), (.witchMaelstrom, 0.05, 5, 1.9, 0), (.witchInk, 0.85, 3, 1.0, 0)], awaken: nil, mode: .damage)))
        // 機神の専用の技(通常と覚醒、鏡写し、ダメージ勝負)。ここより前の並びは変えない
        func mech(_ list: [(DanmakuCore.Pattern, Double, Int, Double, Int)], awaken: Int?, mode: DanmakuCore.Mode = .boss, mir: Int? = nil) -> Stage {
            let ems = list.enumerated().map { idx, q in
                Emitter(t: q.0, x: 0.5, y: 0.2, s: 0, e: 60, i: q.1, c: q.2, v: q.3, r: Double(q.4), k: idx % 5, ph: 0, p: 0, mir: mir)
            }
            return Stage(name: "m", mode: mode, durationSec: 60, bossHp: mode == .boss ? 300 : nil, emitters: ems, lifeMode: .hp, lifeCount: 20, bossLook: 10, awaken: awaken).sanitized()
        }
        stages.append(("mech-lockon-missiles", mech([(.mechLockOn, 2.0, 2, 2.6, 0), (.mechMissiles, 2.0, 12, 3.0, 0)], awaken: nil)))
        stages.append(("mech-lockon-missiles-aw", mech([(.mechLockOn, 2.0, 2, 2.6, 0), (.mechMissiles, 2.0, 12, 3.0, 0)], awaken: 2)))
        stages.append(("mech-gatling-grid", mech([(.mechGatling, 0.05, 2, 3.4, 0), (.mechGrid, 0.4, 6, 2.4, 0)], awaken: nil)))
        stages.append(("mech-gatling-grid-aw", mech([(.mechGatling, 0.05, 2, 3.4, 0), (.mechGrid, 0.4, 6, 2.4, 0)], awaken: 2)))
        stages.append(("mech-overload-aw-mirror", mech([(.mechOverload, 0.3, 24, 1.2, 0), (.mechLockOn, 2.0, 2, 2.6, 0)], awaken: 3, mir: 1)))
        stages.append(("mech-damage-all", mech([(.mechLockOn, 2.0, 2, 2.6, 0), (.mechMissiles, 2.0, 12, 3.0, 0), (.mechGatling, 0.05, 2, 3.4, 0), (.mechGrid, 0.4, 6, 2.4, 0), (.mechOverload, 0.3, 24, 1.2, 0)], awaken: nil, mode: .damage)))
        // ぷにまるの専用の技(通常と覚醒、鏡写し、ダメージ勝負)。ここより前の並びは変えない
        func puni(_ list: [(DanmakuCore.Pattern, Double, Int, Double, Int)], awaken: Int?, mode: DanmakuCore.Mode = .boss, mir: Int? = nil) -> Stage {
            let ems = list.enumerated().map { idx, q in
                Emitter(t: q.0, x: 0.5, y: 0.2, s: 0, e: 60, i: q.1, c: q.2, v: q.3, r: Double(q.4), k: idx % 5, ph: 0, p: 0, mir: mir)
            }
            return Stage(name: "p", mode: mode, durationSec: 60, bossHp: mode == .boss ? 300 : nil, emitters: ems, lifeMode: .hp, lifeCount: 20, bossLook: 11, awaken: awaken).sanitized()
        }
        let puniAll: [(DanmakuCore.Pattern, Double, Int, Double, Int)] = [(.puniPoyon, 0.05, 1, 1.0, 0), (.puniShower, 0.05, 3, 1.2, 0), (.puniKorokoro, 0.05, 2, 2.0, 0), (.puniPurupuru, 0.05, 8, 1.0, 0), (.puniOsusowake, 0.05, 1, 1.0, 0)]
        stages.append(("puni-normal", puni(puniAll, awaken: nil)))
        stages.append(("puni-awakened", puni(puniAll, awaken: 2)))
        stages.append(("puni-gaze-shower-aw", puni([puniAll[0], puniAll[1]], awaken: 2)))
        stages.append(("puni-teeth-lasers-aw", puni([puniAll[2], puniAll[3]], awaken: 2)))
        stages.append(("puni-phase-aw-mirror", puni([puniAll[4], puniAll[0]], awaken: 3, mir: 1)))
        // 金魚姫の専用の技(通常と覚醒、鏡写し、ダメージ勝負)。ここより前の並びは変えない
        func hire(_ list: [(DanmakuCore.Pattern, Double, Int, Double, Int)], awaken: Int?, mode: DanmakuCore.Mode = .boss, mir: Int? = nil) -> Stage {
            let ems = list.enumerated().map { idx, q in
                Emitter(t: q.0, x: 0.5, y: 0.2, s: 0, e: 60, i: q.1, c: q.2, v: q.3, r: Double(q.4), k: idx % 5, ph: 0, p: 0, mir: mir)
            }
            return Stage(name: "h", mode: mode, durationSec: 60, bossHp: mode == .boss ? 300 : nil, emitters: ems, lifeMode: .hp, lifeCount: 20, bossLook: 12, awaken: awaken).sanitized()
        }
        let hireAll: [(DanmakuCore.Pattern, Double, Int, Double, Int)] = [(.hireSukui, 0.65, 8, 2.0, 0), (.hireYoyo, 1.2, 6, 2.2, 0), (.hireHanabi, 0.6, 1, 4.0, 0), (.hireRipple, 0.5, 14, 1.5, 0), (.hireKaiyu, 3.2, 20, 1.0, 0)]
        stages.append(("hire-normal", hire(hireAll, awaken: nil)))
        stages.append(("hire-awakened", hire(hireAll, awaken: 2)))
        stages.append(("hire-sukui-yoyo-aw", hire([hireAll[0], hireAll[1]], awaken: 2)))
        stages.append(("hire-hanabi-ripple-aw-mirror", hire([hireAll[2], hireAll[3]], awaken: 3, mir: 1)))
        stages.append(("hire-kaiyu-sukui-mirror", hire([hireAll[4], hireAll[0]], awaken: nil, mir: 1)))
        stages.append(("hire-damage-all", hire(hireAll, awaken: nil, mode: .damage)))
        // 1.2.0: キャラクターのボスの動き・位置・大きさ(倍率で、当たり判定と技の出る場所が変わる)。ここより前の並びは変えない
        func moved(_ base: Stage, move: Int, size: Int?, x: Double? = nil, y: Double? = nil) -> Stage {
            var st = base; st.bossMove = move; st.bossSize = size; st.bossX = x; st.bossY = y
            return st.sanitized()
        }
        stages.append(("char-angel-big-circle", moved(angel([(.angelTwin, 0.3, 4, 2.3, 10), (.angelFeather, 0.5, 7, 3.8, 0), (.angelHalo, 2.0, 22, 4.2, 0), (.angelCross, 2.0, 1, 2.0, 0)], awaken: 2), move: 4, size: 60)))
        stages.append(("char-hire-small-warp-aw", moved(hire(hireAll, awaken: 2), move: 6, size: 24, x: 0.35)))
        stages.append(("char-hire-big-figure8-mirror", moved(hire([hireAll[0], hireAll[2]], awaken: 3, mir: 1), move: 8, size: 56, y: 0.25)))
        stages.append(("char-mech-big-sway", moved(mech([(.mechLockOn, 2.0, 2, 2.6, 0), (.mechMissiles, 2.0, 12, 3.0, 0), (.mechGatling, 0.05, 2, 3.4, 0)], awaken: 2), move: 2, size: 52)))
        stages.append(("char-puni-small-updown", moved(puni(puniAll, awaken: 2), move: 3, size: 28)))
        stages.append(("char-witch-home-only-damage", moved(witch([(.witchAbyss, 0.15, 7, 1.8, 0), (.witchTentacles, 0.05, 8, 2.0, 0)], awaken: nil, mode: .damage), move: 0, size: nil, x: 0.7, y: 0.15)))
        // 1.2.0: 雑魚を倒せる(耐久・ボス戦・連戦)。ここより前の並びは変えない
        func breakable(_ st: Stage) -> Stage { var s = st; s.mooksBreakable = true; return s.sanitized() }
        let mookEms = [Emitter(t: .ring, x: 0.5, y: 0.3, s: 0, e: 60, i: 0.4, c: 10, v: 2, r: 5, k: 0),
                       Emitter(t: .aim, x: 0.25, y: 0.2, s: 0, e: 60, i: 0.8, c: 3, v: 2.5, r: 20, k: 1),
                       Emitter(t: .spiral, x: 0.5, y: 0.15, s: 1, e: 60, i: 0.12, c: 3, v: 2, r: 11, k: 2)]
        stages.append(("mooks-survive-breakable", breakable(Stage(name: "ms", mode: .survive, durationSec: 30, emitters: mookEms, mooks: 1))))
        stages.append(("mooks-survive-breakable-big-heavy", breakable(Stage(name: "mh", mode: .survive, durationSec: 30, emitters: mookEms, mooks: 2, shot: .heavy))))
        stages.append(("mooks-boss-breakable", breakable(Stage(name: "mb", mode: .boss, durationSec: 60, bossHp: 300,
            emitters: mookEms.map { var m = $0; m.p = 1; return m } + [Emitter(t: .ring, x: 0.5, y: 0.2, s: 0, e: 60, i: 1, c: 16, v: 2, r: 6, k: 3)], mooks: 0))))
        stages.append(("mooks-damage-breakable-spread", breakable(Stage(name: "md", mode: .damage, durationSec: 40, emitters: mookEms.map { var m = $0; m.p = 1; return m }, mooks: 1, shot: .spread))))
        var seq = Stage(name: "mq", mode: .sequence, durationSec: 0, emitters: [], waves: [
            Wave(kind: .survive, durationSec: 15, emitters: mookEms, mooks: 1),
            Wave(kind: .boss, durationSec: 40, bossHp: 200, bossMove: 1, emitters: mookEms.map { var m = $0; m.p = 1; return m }, mooks: 2)])
        seq.waves![0].mooksBreakable = true; seq.waves![1].mooksBreakable = true
        stages.append(("mooks-sequence-breakable", seq.sanitized()))
        stages.append(("puni-damage-all", puni(puniAll, awaken: nil, mode: .damage)))
        // 1.2.0: 雑魚を倒すのに当てる回数(1〜50)。ここより前の並びは変えない
        func hits(_ st: Stage, _ n: Int) -> Stage { var s = st; s.mooksBreakable = true; s.mookHits = n; return s.sanitized() }
        stages.append(("mooks-survive-hits1-heavy", hits(Stage(name: "h1", mode: .survive, durationSec: 30, emitters: mookEms, mooks: 1, shot: .heavy), 1)))
        stages.append(("mooks-boss-hits50", hits(Stage(name: "h50", mode: .boss, durationSec: 60, bossHp: 300,
            emitters: mookEms.map { var m = $0; m.p = 1; return m }, mooks: 2), 50)))
        var seqH = Stage(name: "hq", mode: .sequence, durationSec: 0, emitters: [], waves: [
            Wave(kind: .survive, durationSec: 15, emitters: mookEms, mooks: 0),
            Wave(kind: .boss, durationSec: 40, bossHp: 200, bossMove: 1, emitters: mookEms.map { var m = $0; m.p = 1; return m }, mooks: 1)])
        seqH.waves![0].mooksBreakable = true; seqH.waves![0].mookHits = 3
        seqH.waves![1].mooksBreakable = true; seqH.waves![1].mookHits = 8
        stages.append(("mooks-sequence-hits3-8", seqH.sanitized()))
        // 1.2.0: 雑魚を全部倒したら次へ / クリア(時間切れは失敗)。ここより前の並びは変えない
        var clearSt = Stage(name: "c1", mode: .survive, durationSec: 30, emitters: mookEms + [Emitter(t: .rain, x: 0.5, y: 0, s: 0, e: 30, i: 0.5, c: 3, v: 2, r: 0, k: 0)], mooks: 1, shot: .spread)
        clearSt.mooksBreakable = true; clearSt.mookHits = 2; clearSt.mooksClear = true
        stages.append(("mooks-survive-clear", clearSt.sanitized()))
        var clearHard = clearSt; clearHard.mookHits = 50; clearHard.durationSec = 10
        stages.append(("mooks-survive-clear-timeup", clearHard.sanitized()))
        var seqC = Stage(name: "cq", mode: .sequence, durationSec: 0, emitters: [], waves: [
            Wave(kind: .survive, durationSec: 30, emitters: mookEms, mooks: 1),
            Wave(kind: .survive, durationSec: 20, emitters: mookEms, mooks: 2),
            Wave(kind: .boss, durationSec: 40, bossHp: 200, bossMove: 2, emitters: [Emitter(t: .ring, x: 0.5, y: 0.2, s: 0, e: 40, i: 0.7, c: 12, v: 2, r: 4, k: 0)])])
        seqC.waves![0].mooksBreakable = true; seqC.waves![0].mookHits = 1; seqC.waves![0].mooksClear = true
        seqC.waves![1].mooksBreakable = true; seqC.waves![1].mookHits = 4; seqC.waves![1].mooksClear = true
        stages.append(("mooks-sequence-clear-then-boss", seqC.sanitized()))
        // 弾が少なく HP が多い: ボットが生き残って「全部倒したら」の終わり方まで進むもの
        let easyEms = [Emitter(t: .ring, x: 0.5, y: 0.3, s: 0, e: 30, i: 2.5, c: 4, v: 1.2, r: 0, k: 0),
                       Emitter(t: .ring, x: 0.42, y: 0.25, s: 0, e: 30, i: 3, c: 3, v: 1.2, r: 0, k: 1),
                       Emitter(t: .ring, x: 0.58, y: 0.25, s: 0, e: 30, i: 3, c: 3, v: 1.2, r: 0, k: 2)]
        var easy = Stage(name: "ce", mode: .survive, durationSec: 30, emitters: easyEms, lifeMode: .hp, lifeCount: 20, mooks: 2)
        easy.mooksBreakable = true; easy.mookHits = 1; easy.mooksClear = true
        stages.append(("mooks-survive-clear-easy", easy.sanitized()))
        var seqE = Stage(name: "qe", mode: .sequence, durationSec: 0, emitters: [], lifeMode: .hp, lifeCount: 20, waves: [
            Wave(kind: .survive, durationSec: 30, emitters: easyEms, mooks: 2),
            Wave(kind: .boss, durationSec: 40, bossHp: 100, bossMove: 0, emitters: [Emitter(t: .ring, x: 0.5, y: 0.2, s: 0, e: 40, i: 3, c: 4, v: 1.2, r: 0, k: 0)])])
        seqE.waves![0].mooksBreakable = true; seqE.waves![0].mookHits = 2; seqE.waves![0].mooksClear = true
        stages.append(("mooks-sequence-clear-easy", seqE.sanitized()))

        // ボスの体に触れるとダメージ(1.3.0〜)。図形のボス・キャラクターのボス・ダメージ勝負・連戦の場面ごと
        var bh1 = Stage(name: "bh", mode: .boss, durationSec: 60, bossHp: 300, bossMove: 1, emitters: emitters([.ring, .aim], boss: true), lifeMode: .lives, lifeCount: 3)
        bh1.bodyHit = true
        stages.append(("bodyhit-boss-lives3", bh1.sanitized()))
        var bh2 = Stage(name: "bh", mode: .boss, durationSec: 60, bossHp: 300, bossMove: 2, emitters: [Emitter(t: .angelFeather, x: 0.5, y: 0.2, s: 0, e: 60, i: 1.2, c: 5, v: 2, r: 0, k: 1)],
                        lifeMode: .hp, lifeCount: 5, bossSize: 55, bossLook: BossCharacter.fallenAngel.rawValue)
        bh2.bodyHit = true
        stages.append(("bodyhit-angel-hp5", bh2.sanitized()))
        var bh3 = Stage(name: "bh", mode: .damage, durationSec: 30, bossMove: 0, emitters: emitters([.spiral], boss: true), lifeMode: .hp, lifeCount: 8, bossSize: 2)
        bh3.bodyHit = true
        stages.append(("bodyhit-damage-hp8", bh3.sanitized()))
        var bh4 = Stage(name: "bh", mode: .sequence, durationSec: 0, emitters: [], lifeMode: .lives, lifeCount: 4, waves: [
            Wave(kind: .boss, durationSec: 30, bossHp: 150, bossMove: 0, emitters: [Emitter(t: .ring, x: 0.5, y: 0.2, s: 0, e: 30, i: 2, c: 6, v: 1.5, r: 0, k: 0)]),
            Wave(kind: .boss, durationSec: 30, bossHp: 150, bossMove: 1, emitters: [Emitter(t: .ring, x: 0.5, y: 0.2, s: 0, e: 30, i: 2, c: 6, v: 1.5, r: 0, k: 2)])])
        bh4.waves![0].bodyHit = true
        stages.append(("bodyhit-seq", bh4.sanitized()))

        // 撃つ段階を2つ選んだ発射台(1.3.0〜。12・13・23)。HP を低くして、段階が進むところまで入れる
        let mp: [Emitter] = [Emitter(t: .ring, x: 0.5, y: 0.2, s: 0, e: 60, i: 0.8, c: 10, v: 1.6, r: 6, k: 0, ph: 12),
                             Emitter(t: .aim, x: 0.5, y: 0.2, s: 0, e: 60, i: 0.9, c: 3, v: 2.2, r: 30, k: 1, ph: 23),
                             Emitter(t: .flower, x: 0.3, y: 0.3, s: 0, e: 60, i: 1.1, c: 12, v: 1.5, r: 6, k: 2, ph: 13, p: 1)]
        stages.append(("multiphase-boss", Stage(name: "mp", mode: .boss, durationSec: 60, bossHp: 150, bossMove: 1, emitters: mp, lifeMode: .lives, lifeCount: 3).sanitized()))
        stages.append(("multiphase-awaken", Stage(name: "mp", mode: .boss, durationSec: 60, bossHp: 150, bossMove: 0,
                                                  emitters: [Emitter(t: .mechOverload, x: 0.5, y: 0.2, s: 0, e: 60, i: 0.6, c: 16, v: 2, r: 0, k: 0, ph: 23),
                                                             Emitter(t: .mechLockOn, x: 0.5, y: 0.2, s: 0, e: 60, i: 2, c: 1, v: 2, r: 0, k: 1, ph: 12)],
                                                  lifeMode: .hp, lifeCount: 6, bossLook: BossCharacter.mech.rawValue, awaken: 3).sanitized()))
        stages.append(("multiphase-seq", Stage(name: "mp", mode: .sequence, durationSec: 0, emitters: [], lifeMode: .lives, lifeCount: 3, waves: [
            Wave(kind: .boss, durationSec: 40, bossHp: 120, bossMove: 0, emitters: mp)]).sanitized()))

        // 狙い方(1.3.0〜): 固定・ランダム(月 0 の並び)。自機狙いのパターン・雨・格子レーザー
        func aimed(_ t: DanmakuCore.Pattern, _ aim: Int, k: Int, x: Double = 0.5) -> Emitter {
            Emitter(t: t, x: x, y: 0.2, s: 0, e: 60, i: 0.7, c: 4, v: 2, r: 20, k: k, aim: aim)
        }
        stages.append(("aim-survive", Stage(name: "am", mode: .survive, durationSec: 20, emitters: [aimed(.aim, 1, k: 0), aimed(.rain, 2, k: 1), aimed(.beam, 2, k: 2, x: 0.3)], lifeMode: .hp, lifeCount: 8).sanitized()))
        var aimBoss = Stage(name: "am", mode: .boss, durationSec: 60, bossHp: 250, bossMove: 1, emitters: [aimed(.gridLaser, 1, k: 0), aimed(.aim, 2, k: 1), aimed(.accel, 2, k: 2)], lifeMode: .lives, lifeCount: 3)
        aimBoss.emitters[0].mir = 1
        stages.append(("aim-boss", aimBoss.sanitized()))
        // 段階 4・5(1.3.0〜)。撃つ段階を 4・5 段階の値で選ぶ
        var ph5 = Stage(name: "p5", mode: .boss, durationSec: 60, bossHp: 200, bossMove: 2, emitters: [
            Emitter(t: .ring, x: 0.5, y: 0.2, s: 0, e: 60, i: 0.8, c: 10, v: 1.6, r: 6, k: 0, ph: 135),
            Emitter(t: .aim, x: 0.5, y: 0.2, s: 0, e: 60, i: 0.9, c: 3, v: 2.2, r: 30, k: 1, ph: 24),
            Emitter(t: .flower, x: 0.3, y: 0.3, s: 0, e: 60, i: 1.1, c: 12, v: 1.5, r: 6, k: 2, ph: 5, p: 1)], lifeMode: .lives, lifeCount: 3)
        ph5.phases = 5
        stages.append(("phases5-boss", ph5.sanitized()))
        var ph4d = Stage(name: "p4", mode: .damage, durationSec: 30, bossMove: 1, emitters: [
            Emitter(t: .ring, x: 0.5, y: 0.2, s: 0, e: 30, i: 0.8, c: 10, v: 1.6, r: 6, k: 0, ph: 4),
            Emitter(t: .aim, x: 0.5, y: 0.2, s: 0, e: 30, i: 0.9, c: 3, v: 2.2, r: 30, k: 1, ph: 12)], lifeMode: .hp, lifeCount: 12)
        ph4d.phases = 4
        stages.append(("phases4-damage", ph4d.sanitized()))
        // 1UP(1.3.0〜): 拾う形と自動。弾を少なくして、次の場面まで進むようにする
        for oneUp in [1, 2] {
            var w1 = Wave(kind: .boss, durationSec: 40, bossHp: 100, bossMove: 2, emitters: [Emitter(t: .ring, x: 0.5, y: 0.2, s: 0, e: 40, i: 2.5, c: 3, v: 1.2, r: 0, k: 0)])
            w1.oneUp = oneUp; w1.phases = 4
            let w2 = Wave(kind: .survive, durationSec: 10, emitters: easyEms)
            let w3 = Wave(kind: .boss, durationSec: 30, bossHp: 150, bossMove: 0, emitters: [Emitter(t: .ring, x: 0.5, y: 0.2, s: 0, e: 30, i: 2.5, c: 4, v: 1.2, r: 0, k: 1)])
            for mode in [LifeMode.lives, .hp] {
                stages.append(("oneup\(oneUp)-\(mode)", Stage(name: "1u", mode: .sequence, durationSec: 0, emitters: [], lifeMode: mode, lifeCount: mode == .lives ? 3 : 10, waves: [w1, w2, w3]).sanitized()))
            }
        }

        // 1.4.0: 竜王(本体の移動・範囲攻撃・風・引き寄せ・バインド・即死・吸い込み)。ここより前の並びは変えない
        func dragon(_ moves: [DanmakuCore.Pattern], i: Double, forms: [Int]?, phases: Int? = nil, mode: DanmakuCore.Mode = .boss,
                    life: LifeMode = .hp, count: Int = 20, hp: Int = 300, move: Int? = nil, size: Int? = nil) -> Stage {
            let ems = moves.enumerated().map { idx, t in Emitter(t: t, x: 0.5, y: 0.2, s: Double(idx) * 0.5, e: 60, i: i, c: 1, v: 1, r: 0, k: idx % 5) }
            var st = Stage(name: "d", mode: mode, durationSec: 60, bossHp: mode == .boss ? hp : nil, bossMove: move, emitters: ems,
                           lifeMode: life, lifeCount: count, bossSize: size, bossLook: BossCharacter.dragon.rawValue)
            st.phases = phases
            st.forms = forms
            return st.sanitized()
        }
        let dAll = DanmakuCore.Pattern.dragon
        // 「all」は 1.4.0 のころの上限(8個)で切っていたので、上限を 16 に上げても同じ中身にする
        let dAll8 = Array(dAll.prefix(DanmakuConfig.legacyMaxEmitters))
        stages.append(("dragon-all-normal", dragon(dAll8, i: 0.5, forms: nil)))
        stages.append(("dragon-all-forms-0123", dragon(dAll8, i: 0.5, forms: [0, 1, 2, 3], phases: 4, hp: 150)))
        stages.append(("dragon-damage-forms", dragon(dAll8, i: 0.5, forms: [1, 2, 3], mode: .damage)))
        stages.append(("dragon-lives-white", dragon(dAll8, i: 0.5, forms: [3, 3, 3], life: .lives, count: 3)))
        stages.append(("dragon-moved-big", dragon(Array(dAll.prefix(5)), i: 1.0, forms: [0, 2, 3], move: 4, size: 60)))
        stages.append(("dragon-raid-glide-rampage", dragon([.dragonRaid, .dragonGlide, .dragonRampage], i: 0.3, forms: [2, 2, 3])))
        stages.append(("dragon-inhale-roar-end", dragon([.dragonInhale, .dragonRoar, .dragonEnd], i: 0.3, forms: [1, 3, 3])))
        do {
            var w1 = Wave(kind: .boss, durationSec: 40, bossHp: 150, bossMove: 0, emitters: dAll.prefix(5).map { Emitter(t: $0, x: 0.5, y: 0.2, s: 0, e: 40, i: 0.5, c: 1, v: 1, r: 0, k: 0) },
                          bossLook: BossCharacter.dragon.rawValue)
            w1.forms = [0, 1, 2]
            let w2 = Wave(kind: .boss, durationSec: 40, bossHp: 150, bossMove: 1, emitters: dAll.suffix(5).map { Emitter(t: $0, x: 0.5, y: 0.2, s: 0, e: 40, i: 0.5, c: 1, v: 1, r: 0, k: 0) },
                          bossLook: BossCharacter.dragon.rawValue)
            stages.append(("dragon-sequence", Stage(name: "ds", mode: .sequence, durationSec: 0, emitters: [], lifeMode: .hp, lifeCount: 20, waves: [w1, w2]).sanitized()))
        }
        // 技を 1 つだけ置いたステージを、10 技 × 4 つの姿で(どの技も必ず照合する)
        for (mi, mv) in dAll.enumerated() {
            for f in 0..<4 { stages.append(("dragon-one-\(mi)-f\(f)", dragon([mv], i: 0.5, forms: [f, f, f]))) }
        }
        // ライフ制(即死・バインドが起きる)と、技 2 つが交互に出るか
        stages.append(("dragon-end-lives", dragon([.dragonEnd, .dragonTail], i: 0.3, forms: [3, 3, 3], life: .lives, count: 3)))
        stages.append(("dragon-gale-tail", dragon([.dragonGale, .dragonTail], i: 0.5, forms: [1, 2, 3])))
        // 1.4.0: 竜王の自由な技 5 つ(数・速さ・向き・左右反転)を、4 つの姿で。竜王の技とも混ぜる
        func free(_ t: DanmakuCore.Pattern, i: Double, c: Int, v: Double, a: Int = 0, mir: Bool = false, k: Int = 0) -> Emitter {
            var e = Emitter(t: t, x: 0.5, y: 0.2, s: 0, e: 60, i: i, c: c, v: v, r: 0, k: k)
            e.a = a
            if mir { e.mir = 1 }
            return e
        }
        let fAll = DanmakuCore.Pattern.dragonFree
        for (fi, ft) in fAll.enumerated() {
            for f in 0..<4 {
                var st = dragon([], i: 1, forms: [f, f, f])
                st.emitters = [free(ft, i: [1.6, 2.4, 2.6, 0.35, 3.0][fi], c: [6, 4, 9, 5, 9][fi], v: [2.2, 3.0, 2.4, 1.8, 1.6][fi], a: f * 7 - 10, mir: f == 2, k: f)]
                stages.append(("dragon-free-\(fi)-f\(f)", st.sanitized()))
            }
        }
        do {
            var st = dragon([.dragonBreath, .dragonTail], i: 0.5, forms: [0, 2, 3], life: .lives, count: 3)
            st.emitters += fAll.enumerated().map { idx, t in free(t, i: 0.8 + Double(idx) * 0.3, c: 3 + idx * 2, v: 1.5 + Double(idx) * 0.4, a: idx * 5, mir: idx % 2 == 1, k: idx) }
            stages.append(("dragon-free-mixed", st.sanitized()))
        }
        // 1.4.0: ボス専用の技に弾の形(くの字・丸)を選んだとき。出た弾の見た目が変わり、当たる距離も見た目で決まる(サーバーも同じ)
        for c in BossCharacter.allCases where c != .dragon {
            let ms = Array(DanmakuCore.Pattern.moves(of: c).prefix(4))
            guard !ms.isEmpty else { continue }
            let ems = ms.enumerated().map { idx, t in Emitter(t: t, x: 0.5, y: 0.2, s: Double(idx) * 0.4, e: 40, i: 1.2, c: 5, v: 1.4, r: 0, k: idx % 5, sh: idx % 2 + 1) }
            stages.append(("boss-shape-\(c.rawValue)", Stage(name: "bs", mode: .boss, durationSec: 40, bossHp: 400, bossMove: 0, emitters: ems,
                                                         lifeMode: .hp, lifeCount: 30, bossLook: c.rawValue).sanitized()))
        }

        // 1.4.1: 発射台 9〜16 個(1.4.0 までは 8 個まで)。ここより前の並びは変えない
        let many = all.filter { $0.bossCharacter == nil && $0.dragonMove == nil }
        stages.append(("survive-16", Stage(name: "s", mode: .survive, durationSec: 30, emitters: emitters(Array(many.prefix(16)), boss: false),
                                           lifeMode: .hp, lifeCount: 12).sanitized()))
        stages.append(("boss-16", Stage(name: "b", mode: .boss, durationSec: 60, bossHp: 300, bossMove: 1,
                                        emitters: emitters(Array(many.suffix(16)), boss: true), lifeMode: .hp, lifeCount: 15).sanitized()))
        stages.append(("seq-16", Stage(name: "q", mode: .sequence, durationSec: 0, emitters: [], lifeMode: .hp, lifeCount: 15, waves: [
            Wave(kind: .survive, durationSec: 10, emitters: emitters(Array(many.prefix(12)), boss: false)),
            Wave(kind: .boss, durationSec: 60, bossHp: 200, bossMove: 2, emitters: emitters(Array(many.prefix(16)), boss: true))]).sanitized()))
        stages.append(("dragon-all-10", dragon(dAll, i: 0.5, forms: [0, 1, 2, 3], phases: 4, hp: 150)))

        // 1.4.2: 弾幕パック3・左右からの弾の高さ・弾の形「＝」・段階なし/2段階のボス。ここより前の並びは変えない
        let p3 = DanmakuCore.Pattern.pack3
        for (i, p) in p3.enumerated() {
            stages.append(("survive-p3-\(p.rawValue)", Stage(name: "s", mode: .survive, durationSec: 20, emitters: emitters([p, p3[(i + 4) % p3.count]], boss: false),
                                                           lifeMode: .hp, lifeCount: 8).sanitized()))
            stages.append(("boss-p3-\(p.rawValue)", Stage(name: "b", mode: .boss, durationSec: 60, bossHp: 200, bossMove: i % 5,
                                                        emitters: emitters([p, .ring, p3[(i + 2) % p3.count]], boss: true), lifeMode: .lives, lifeCount: 3).sanitized()))
        }
        func tuned(_ list: [Emitter], mir: Bool = false, aim: Int? = nil, sh: Int? = nil) -> [Emitter] {
            list.map { var m = $0; if mir { m.mir = 1 }; m.aim = aim; m.sh = sh; return m }
        }
        stages.append(("survive-p3-mirror", Stage(name: "s", mode: .survive, durationSec: 20, emitters: tuned(emitters([.whirlwind, .implode, .blinkShot, .trackLaser], boss: false), mir: true),
                                                  lifeMode: .hp, lifeCount: 10).sanitized()))
        stages.append(("survive-p3-random", Stage(name: "s", mode: .survive, durationSec: 20, emitters: tuned(emitters([.lightning, .dashShot, .needle, .bounceBall], boss: false), aim: 2),
                                                  lifeMode: .hp, lifeCount: 10).sanitized()))
        stages.append(("survive-p3-fixed-eq", Stage(name: "s", mode: .survive, durationSec: 20, emitters: tuned(emitters([.pincer, .carpetBomb, .radialLaser, .dashShot], boss: false), aim: 1, sh: 3),
                                                    lifeMode: .hp, lifeCount: 10).sanitized()))
        stages.append(("survive-p3-all", Stage(name: "s", mode: .survive, durationSec: 30, emitters: emitters(p3, boss: false), lifeMode: .hp, lifeCount: 20).sanitized()))
        for (yr, tag) in [(1, "full"), (2, "lower")] {
            var side = emitters([.sideL, .sideR, .sideL], boss: false)
            for j in side.indices { side[j].yr = yr }
            stages.append(("survive-side-\(tag)", Stage(name: "s", mode: .survive, durationSec: 20, emitters: side, lifeMode: .hp, lifeCount: 8).sanitized()))
            var bside = emitters([.sideR, .ring], boss: true)
            bside[0].yr = yr
            stages.append(("boss-side-\(tag)", Stage(name: "b", mode: .boss, durationSec: 60, bossHp: 150, bossMove: 1, emitters: bside, lifeMode: .lives, lifeCount: 3).sanitized()))
        }
        for n in [1, 2] {
            var b = Stage(name: "b", mode: .boss, durationSec: 60, bossHp: 150, bossMove: 2, emitters: emitters([.ring, .aim, .spiral, .radialLaser], boss: true), lifeMode: .lives, lifeCount: 3)
            b.phases = n
            stages.append(("boss-phases-\(n)", b.sanitized()))
            var d = Stage(name: "d", mode: .damage, durationSec: 30, bossMove: 3, emitters: emitters([.ring, .aim, .needle], boss: true))
            d.phases = n
            stages.append(("damage-phases-\(n)", d.sanitized()))
        }
        var w1 = Wave(kind: .boss, durationSec: 60, bossHp: 100, bossMove: 1, emitters: emitters([.ring, .carpetBomb], boss: true))
        w1.phases = 1
        var w2 = Wave(kind: .boss, durationSec: 60, bossHp: 150, bossMove: 4, emitters: emitters([.aim, .whirlwind, .ring], boss: true))
        w2.phases = 2
        stages.append(("seq-phases-1-2", Stage(name: "q", mode: .sequence, durationSec: 0, emitters: [], lifeMode: .hp, lifeCount: 12, waves: [
            Wave(kind: .survive, durationSec: 10, emitters: emitters([.pincer, .lightning], boss: false)), w1, w2]).sanitized()))

        // 1.5.0: ノエル(期間限定のボス、見た目の番号 14)の技5つ。ここより前の並びは変えない
        func santa(_ list: [(DanmakuCore.Pattern, Double, Int, Double, Int)], awaken: Int?, mode: DanmakuCore.Mode = .boss, mir: Int? = nil) -> Stage {
            let ems = list.enumerated().map { idx, q in
                Emitter(t: q.0, x: 0.5, y: 0.2, s: 0, e: 60, i: q.1, c: q.2, v: q.3, r: Double(q.4), k: idx % 5, ph: 0, p: 0, mir: mir)
            }
            return Stage(name: "s", mode: mode, durationSec: 60, bossHp: mode == .boss ? 300 : nil, emitters: ems, lifeMode: .hp, lifeCount: 20, bossLook: 14, awaken: awaken).sanitized()
        }
        let santaAll: [(DanmakuCore.Pattern, Double, Int, Double, Int)] = [(.santaGift, 1.6, 3, 1.3, 0), (.santaBell, 0.73, 16, 1.6, 0), (.santaCane, 0.12, 4, 2.4, 0), (.santaTree, 3.4, 7, 1.5, 0), (.santaDelivery, 1.33, 4, 4.0, 0)]
        stages.append(("santa-normal", santa(santaAll, awaken: nil)))
        stages.append(("santa-awakened", santa(santaAll, awaken: 2)))
        stages.append(("santa-gift-bell-aw", santa([santaAll[0], santaAll[1]], awaken: 2)))
        stages.append(("santa-cane-tree-aw-mirror", santa([santaAll[2], santaAll[3]], awaken: 3, mir: 1)))
        stages.append(("santa-delivery-cane-mirror", santa([santaAll[4], santaAll[2]], awaken: nil, mir: 1)))
        stages.append(("santa-damage-all", santa(santaAll, awaken: nil, mode: .damage)))
        stages.append(("char-santa-small-warp-aw", moved(santa(santaAll, awaken: 2), move: 6, size: 24, x: 0.35)))
        stages.append(("char-santa-big-figure8-mirror", moved(santa([santaAll[2], santaAll[0]], awaken: 3, mir: 1), move: 8, size: 56, y: 0.25)))

        // 1.5.1: 弾の大きさ(sz)・画面の外でも消さない(om)・発射位置のずれ(jr)・白い弾(k 6)・段階ごとの動き(pm)。ここより前の並びは変えない
        func sized(_ list: [Emitter], sz: Int? = nil, om: Int? = nil, jr: Int? = nil, k: Int? = nil) -> [Emitter] {
            list.map { m in
                var e = Emitter(t: m.t, x: m.x, y: m.y, s: m.s, e: m.e, i: m.i, c: m.c, v: m.v, r: m.r, k: k ?? m.k, ph: m.ph, p: m.p, a: m.a, path: m.path,
                                sh: m.sh, mir: m.mir, aim: m.aim, yr: m.yr, sz: sz, om: om, jr: jr)
                e.k = k ?? m.k
                return e
            }
        }
        let wideSet: [DanmakuCore.Pattern] = [.ring, .aim, .split, .mine, .bubble, .giantOrb, .chargeBeam, .sweepLaser, .gridLaser, .radialLaser, .boomerang, .meteor]
        for (z, tag) in [(50, "small"), (150, "big"), (200, "huge")] {
            stages.append(("survive-size-\(tag)", Stage(name: "z", mode: .survive, durationSec: 20, emitters: sized(emitters(Array(wideSet.prefix(8)), boss: false), sz: z),
                                                     lifeMode: .hp, lifeCount: 15).sanitized()))
            stages.append(("boss-size-\(tag)", Stage(name: "z", mode: .boss, durationSec: 60, bossHp: 250, bossMove: 2, emitters: sized(emitters(Array(wideSet.suffix(6)), boss: true), sz: z),
                                                   lifeMode: .lives, lifeCount: 4).sanitized()))
        }
        let curving: [DanmakuCore.Pattern] = [.boomerang, .swirl, .homing, .gravity, .custom, .bounce, .orbit, .snake]
        stages.append(("survive-offscreen", Stage(name: "o", mode: .survive, durationSec: 25, emitters: sized(emitters(curving, boss: false), om: 1), lifeMode: .hp, lifeCount: 15).sanitized()))
        stages.append(("boss-offscreen-size", Stage(name: "o", mode: .boss, durationSec: 60, bossHp: 250, bossMove: 4, emitters: sized(emitters(Array(curving.prefix(5)), boss: true), sz: 200, om: 1),
                                                    lifeMode: .hp, lifeCount: 12).sanitized()))
        for jr in [30, 150] {
            stages.append(("boss-jitter-\(jr)", Stage(name: "j", mode: .boss, durationSec: 60, bossHp: 250, bossMove: 5, emitters: sized(emitters([.ring, .aim, .flower, .rain, .accel], boss: true), jr: jr),
                                                    lifeMode: .lives, lifeCount: 4).sanitized()))
            stages.append(("survive-jitter-\(jr)", Stage(name: "j", mode: .survive, durationSec: 20, emitters: sized(emitters([.ring, .aim, .split, .sideL, .bubble], boss: false), jr: jr),
                                                       lifeMode: .hp, lifeCount: 10).sanitized()))
        }
        var mixed = Stage(name: "x", mode: .boss, durationSec: 60, bossHp: 300, bossMove: 1,
                          emitters: tuned(sized(emitters([.aim, .accel, .homing, .beam], boss: true), sz: 130, om: 1, jr: 40), mir: true, aim: 2), lifeMode: .hp, lifeCount: 12)
        mixed.emitters[1].p = 1
        stages.append(("boss-151-mixed", mixed.sanitized()))
        stages.append(("survive-white", Stage(name: "w", mode: .survive, durationSec: 20, emitters: sized(emitters([.ring, .rain, .spiral], boss: false), k: Emitter.whiteColor),
                                              lifeMode: .hp, lifeCount: 8).sanitized()))
        func pmStage(_ mode: DanmakuCore.Mode, move: Int, pm: [Int], look: Int? = nil, hp: Int = 150) -> Stage {
            var st = Stage(name: "pm", mode: mode, durationSec: mode == .damage ? 30 : 60, bossHp: mode == .boss ? hp : nil, bossMove: move,
                           emitters: emitters([.ring, .aim, .spiral], boss: true), lifeMode: .hp, lifeCount: 12, bossLook: look)
            st.phases = pm.count == 3 ? nil : pm.count
            st.pm = pm
            return st.sanitized()
        }
        stages.append(("boss-pm-146", pmStage(.boss, move: 1, pm: [1, 4, 6])))
        stages.append(("boss-pm-5", pmStage(.boss, move: 0, pm: [0, 2, 7, 3, 10], hp: 200)))
        stages.append(("damage-pm", pmStage(.damage, move: 3, pm: [3, 5, 9, 6])))
        stages.append(("char-pm-angel", pmStage(.boss, move: 0, pm: [0, 4, 6], look: BossCharacter.fallenAngel.rawValue)))
        stages.append(("char-pm-santa", pmStage(.boss, move: 2, pm: [2, 0, 8], look: 14)))
        do {
            var dp = dragon([.dragonBreath, .dragonRaid, .dragonGlide], i: 0.5, forms: [0, 1, 2])
            dp.bossMove = 0; dp.pm = [0, 5, 6]
            stages.append(("dragon-pm", dp.sanitized()))
            var w1 = Wave(kind: .boss, durationSec: 40, bossHp: 120, bossMove: 1, emitters: emitters([.ring, .aim], boss: true))
            w1.pm = [1, 6, 4]
            var w2 = Wave(kind: .boss, durationSec: 60, bossHp: 150, bossMove: 0, emitters: sized(emitters([.aim, .flower], boss: true), sz: 160, jr: 20))
            w2.phases = 2; w2.pm = [0, 7]
            stages.append(("seq-pm", Stage(name: "q", mode: .sequence, durationSec: 0, emitters: [], lifeMode: .hp, lifeCount: 15, waves: [w1, w2]).sanitized()))
        }

        // 1.5.2: 耐久の段階(pd)・8色目と9色目(k 7・8)・細かい速さ。ここより前の並びは変えない
        func pdStage(_ pd: [Int], look: Int? = nil, hp: Int = 150, pm: [Int]? = nil) -> Stage {
            var st = Stage(name: "pd", mode: .boss, durationSec: 60, bossHp: hp, bossMove: 0,
                           emitters: sized(emitters([.ring, .aim, .spiral], boss: true), k: 7), lifeMode: .hp, lifeCount: 14, bossLook: look)
            st.emitters[0].v = 2.37
            st.phases = pd.count == 3 ? nil : pd.count
            st.pd = pd; st.pm = pm
            return st.sanitized()
        }
        stages.append(("boss-pd-mid", pdStage([0, 8, 0])))
        stages.append(("boss-pd-ends", pdStage([5, 0, 6], pm: [0, 4, 6])))
        stages.append(("boss-pd-5", pdStage([3, 0, 4, 0, 5], hp: 100)))
        stages.append(("char-pd-angel", pdStage([0, 6, 0], look: BossCharacter.fallenAngel.rawValue)))
        do {
            var dp = dragon([.dragonBreath, .dragonRaid, .dragonGlide], i: 0.5, forms: [0, 1, 2])
            dp.pd = [0, 7, 0]
            stages.append(("dragon-pd", dp.sanitized()))
            var w1 = Wave(kind: .boss, durationSec: 40, bossHp: 120, bossMove: 1, emitters: sized(emitters([.ring, .aim], boss: true), k: 8))
            w1.phases = 2; w1.pd = [4, 0]
            var w2 = Wave(kind: .boss, durationSec: 60, bossHp: 150, bossMove: 0, emitters: emitters([.aim, .flower], boss: true))
            w2.pd = [0, 0, 5]
            stages.append(("seq-pd", Stage(name: "q", mode: .sequence, durationSec: 0, emitters: [], lifeMode: .hp, lifeCount: 15, waves: [w1, w2]).sanitized()))
        }

        // 光線の予告・照射の秒数(bc・bf)。光線を撃つパターン全部で、サーバーと一致するか
        func beamStage(_ ts: [DanmakuCore.Pattern], look: Int?, bc: Double, bf: Double) -> Stage {
            let list = emitters(ts, boss: true).map { m -> Emitter in var e = m; e.bc = bc; e.bf = bf; return e }
            return Stage(name: "l", mode: .boss, durationSec: 60, bossHp: 400, bossMove: 1, emitters: list, lifeMode: .hp, lifeCount: 14, bossLook: look).sanitized()
        }
        let laserPatterns = DanmakuCore.Pattern.allCases.filter { Emitter.beamPatterns.contains($0) }
        let freeBeams = laserPatterns.filter { $0.bossCharacter == nil }
        for (k, i) in stride(from: 0, to: freeBeams.count, by: 4).enumerated() {
            stages.append(("beam-time-\(i)", beamStage(Array(freeBeams[i..<min(i + 4, freeBeams.count)]), look: nil, bc: k % 2 == 0 ? 0.4 : 2.2, bf: k % 2 == 0 ? 1.3 : 0.3)))
        }
        for c in BossCharacter.allCases {
            let own = laserPatterns.filter { $0.bossCharacter == c }
            if !own.isEmpty { stages.append(("beam-time-char-\(c.rawValue)", beamStage(own, look: c.rawValue, bc: 0.6, bf: 0.9))) }
        }

        // 1.5.4: 逆再生(rv)・発射台の動き(mv・mw・mt)・1 より遅い弾。ここより前の並びは変えない
        func reversed(_ list: [Emitter]) -> [Emitter] { list.map { var e = $0; e.rv = 1; return e } }
        let revFree = DanmakuCore.Pattern.allCases.filter { $0.dragonMove == nil && $0.bossCharacter == nil }
        for i in stride(from: 0, to: revFree.count, by: 6) {
            let group = Array(revFree[i..<min(i + 6, revFree.count)])
            stages.append(("survive-rev-\(i)", Stage(name: "r", mode: .survive, durationSec: 20, emitters: reversed(emitters(group, boss: false)),
                                                    lifeMode: .hp, lifeCount: 12).sanitized()))
        }
        stages.append(("boss-rev-mixed", Stage(name: "r", mode: .boss, durationSec: 60, bossHp: 300, bossMove: 4,
                                               emitters: reversed(tuned(sized(emitters([.ring, .aim, .custom, .split, .boomerang], boss: true), sz: 140, jr: 30), mir: true)),
                                               lifeMode: .hp, lifeCount: 14).sanitized()))
        for c in BossCharacter.allCases where c != .dragon {
            let own = Array(DanmakuCore.Pattern.allCases.filter { $0.bossCharacter == c }.prefix(5))
            if own.isEmpty { continue }
            stages.append(("char-rev-\(c.rawValue)", Stage(name: "r", mode: .boss, durationSec: 60, bossHp: 300, bossMove: 1,
                                                          emitters: reversed(emitters(own, boss: true)), lifeMode: .hp, lifeCount: 14, bossLook: c.rawValue).sanitized()))
        }
        func movedEms(_ list: [Emitter], mv: Int, mw: Int? = nil, mt: Double? = nil, point: Bool = false) -> [Emitter] {
            list.map { var e = $0; e.mv = mv; e.mw = mw; e.mt = mt; if point { e.p = 1 }; return e }
        }
        for mv in 1...6 {
            let w = [nil, 30, 150, 80, 120, 50][mv - 1], T = [nil, 2.5, 6.0, 1.0, 10.0, 3.5][mv - 1]
            stages.append(("mooks-move-\(mv)", breakable(Stage(name: "mm", mode: .survive, durationSec: 30, emitters: movedEms(mookEms, mv: mv, mw: w, mt: T), mooks: 1))))
            stages.append(("boss-move-\(mv)", breakable(Stage(name: "bm", mode: .boss, durationSec: 60, bossHp: 250, bossMove: 2,
                emitters: movedEms(mookEms, mv: mv, mw: w, mt: T, point: true) + [Emitter(t: .ring, x: 0.5, y: 0.2, s: 0, e: 60, i: 1, c: 16, v: 2, r: 6, k: 3)], mooks: 0))))
        }
        do {
            var w1 = Wave(kind: .survive, durationSec: 20, emitters: movedEms(emitters([.ring, .aim, .flower], boss: false), mv: 6, mw: 100, mt: 2))
            w1.mooks = 1; w1.mooksBreakable = true
            var w2 = Wave(kind: .boss, durationSec: 60, bossHp: 150, bossMove: 0, emitters: movedEms(emitters([.aim, .spiral], boss: true), mv: 4, point: true))
            w2.mooks = 2; w2.mooksBreakable = true
            w2.emitters = reversed(w2.emitters)
            stages.append(("seq-move", Stage(name: "q", mode: .sequence, durationSec: 0, emitters: [], lifeMode: .hp, lifeCount: 15, waves: [w1, w2]).sanitized()))
        }
        func slowed(_ list: [Emitter], v: Double) -> [Emitter] { list.map { var e = $0; e.v = v; return e } }
        stages.append(("survive-slow", Stage(name: "s", mode: .survive, durationSec: 20, emitters: slowed(emitters([.ring, .aim, .accel, .spiral, .custom], boss: false), v: 0.1),
                                             lifeMode: .hp, lifeCount: 8).sanitized()))
        stages.append(("boss-slow-rev", Stage(name: "s", mode: .boss, durationSec: 60, bossHp: 200, bossMove: 1,
                                              emitters: reversed(slowed(emitters([.ring, .aim, .homing, .rain], boss: true), v: 0.35)), lifeMode: .hp, lifeCount: 8).sanitized()))
        // 1.6.0: 撃つ・止める、下でもはね返る、回復の弾、だんだん大きく・小さく、ボスが自機を追う、最初から覚醒、弾を消さない、10 刻みの HP
        func v160(_ list: [Emitter], bn: Double? = nil, bo: Double? = nil, bb: Int? = nil, hl: Int? = nil, gz: Int? = nil, gt: Double? = nil) -> [Emitter] {
            list.map { var e = $0; e.bn = bn; e.bo = bo; e.bb = bb; e.hl = hl; e.gz = gz; e.gt = gt; return e }
        }
        stages.append(("survive-burst", Stage(name: "b", mode: .survive, durationSec: 30,
                                              emitters: v160(emitters([.ring, .aim, .spiral, .flower], boss: false), bn: 1.5, bo: 2), lifeMode: .hp, lifeCount: 10).sanitized()))
        stages.append(("boss-burst-floor", Stage(name: "b", mode: .boss, durationSec: 60, bossHp: 230, bossMove: 3,
                                                 emitters: v160(emitters([.bounce, .swayFan, .bounceRing, .giantOrb, .ring], boss: true), bn: 0.5, bo: 1, bb: 1), lifeMode: .hp, lifeCount: 12).sanitized()))
        stages.append(("survive-heal", Stage(name: "h", mode: .survive, durationSec: 30,
                                             emitters: v160(emitters([.rain, .aim], boss: false), hl: 1) + emitters([.ring, .spiral], boss: false), lifeMode: .lives, lifeCount: 3).sanitized()))
        stages.append(("boss-heal-hp", Stage(name: "h", mode: .boss, durationSec: 60, bossHp: 310, bossMove: 1,
                                             emitters: v160(emitters([.ring, .accel], boss: true), hl: 1) + emitters([.aim, .flower], boss: true), lifeMode: .hp, lifeCount: 6).sanitized()))
        stages.append(("survive-grow", Stage(name: "g", mode: .survive, durationSec: 20,
                                             emitters: v160(emitters([.ring, .aim, .split], boss: false), gz: 250, gt: 3.5) + v160(emitters([.spiral, .chargeBeam], boss: false), gz: 0), lifeMode: .hp, lifeCount: 9).sanitized()))
        stages.append(("boss-grow-shrink", Stage(name: "g", mode: .boss, durationSec: 60, bossHp: 270, bossMove: 5,
                                                 emitters: v160(sized(emitters([.ring, .mine, .bubble, .sweepLaser], boss: true), sz: 160), gz: 40, gt: 1), lifeMode: .hp, lifeCount: 9).sanitized()))
        for look in [0, BossCharacter.kitsune.rawValue, BossCharacter.mech.rawValue] {
            var st = Stage(name: "c", mode: .boss, durationSec: 90, bossHp: 420, bossMove: Simulation.chaseMove,
                           emitters: emitters([.ring, .aim, .spiral], boss: true), lifeMode: .hp, lifeCount: 10, bossLook: look == 0 ? nil : look, awaken: 1, bossX: 0.3)
            st.kb = true
            st.pm = [12, 4, 12]
            stages.append(("boss-chase-\(look)", st.sanitized()))
        }
        do {
            var st = Stage(name: "d", mode: .damage, durationSec: 60, bossMove: Simulation.chaseMove, emitters: emitters([.ring, .aim], boss: true), lifeMode: .hp, lifeCount: 10)
            st.kb = true
            stages.append(("damage-chase", st.sanitized()))
            var w1 = Wave(kind: .boss, durationSec: 60, bossHp: 130, bossMove: Simulation.chaseMove, emitters: v160(emitters([.aim, .bounce], boss: true), bn: 2, bo: 0.5, bb: 1), awaken: 1)
            w1.kb = true; w1.phases = 1
            var w2 = Wave(kind: .boss, durationSec: 60, bossHp: 170, bossMove: 2, emitters: v160(emitters([.ring, .spiral], boss: true), hl: 1, gz: 180))
            w2.pm = [2, 12, 12]
            stages.append(("seq-160", Stage(name: "q", mode: .sequence, durationSec: 0, emitters: [], lifeMode: .lives, lifeCount: 4, waves: [w1, w2]).sanitized()))
        }
        // 弾幕パック4(1.6.0): 1つずつ(生き残り・ボス戦)、左右反転・狙い方・大きさの変化つき
        for (i, p) in DanmakuCore.Pattern.pack4.enumerated() {
            let d = p.pack4Defaults!
            let e = Emitter(t: p, x: 0.3 + 0.04 * Double(i), y: 0.2, s: 0, e: 30, i: d.i, c: d.c, v: d.v, r: d.r, k: i % 5)
            stages.append(("survive-p4-\(p.rawValue)", Stage(name: "p", mode: .survive, durationSec: 20, emitters: [e, Emitter(t: .ring, x: 0.5, y: 0.15, s: 0, e: 20, i: 1.2, c: 12, v: 2, r: 5, k: 2)], lifeMode: .hp, lifeCount: 12).sanitized()))
            var m = e; m.mir = 1; m.p = 1; m.aim = i % 3 == 0 ? 2 : (i % 3 == 1 ? 1 : nil); m.a = p == .pendulum ? 20 : 0
            var g = e; g.gz = 160; g.sz = 80
            stages.append(("boss-p4-\(p.rawValue)", Stage(name: "p", mode: .boss, durationSec: 60, bossHp: 260, bossMove: 4, emitters: [m, g], lifeMode: .hp, lifeCount: 12).sanitized()))
        }

        // 1.6.3: 動きの向き・動き始めの位置・螺旋、はじける数と大きさの引き継ぎ、曲がり具合・円の広さ・衛星がついていく、
        // 画面の下のほうの発射台・37発以上、段階の名前の帯の間はボスに攻撃が効かない
        func v163(_ list: [Emitter], mr: Int? = nil, ma: Int? = nil, bk: Int? = nil, cv: Int? = nil, ow: Int? = nil, fo: Int? = nil) -> [Emitter] {
            list.map { var e = $0; e.mr = mr; e.ma = ma; e.bk = bk; e.cv = cv; e.ow = ow; e.fo = fo; return e }
        }
        for mv in [1, 2, 3, 4, 5, 7] {
            let moved = movedEms(mookEms, mv: mv, mw: 70, mt: 2.5)
            stages.append(("survive-move163-\(mv)", Stage(name: "m", mode: .survive, durationSec: 20,
                emitters: v163(moved, mr: mv % 2 == 1 ? 1 : nil, ma: [nil, 90, 135, 270, 45, 330][[1, 2, 3, 4, 5, 7].firstIndex(of: mv)!]), lifeMode: .hp, lifeCount: 12).sanitized()))
        }
        stages.append(("survive-burst163", Stage(name: "k", mode: .survive, durationSec: 20,
            emitters: v163(v160(sized(emitters([.split, .shatterRing, .splitCurtain, .mine, .proximity], boss: false), sz: 150), gz: 60, gt: 1.5), bk: 11),
            lifeMode: .hp, lifeCount: 12).sanitized()))
        stages.append(("boss-burst163-inherit", Stage(name: "k", mode: .boss, durationSec: 60, bossHp: 240, bossMove: 2,
            emitters: v160(sized(emitters([.split, .mine, .proximity, .ring], boss: true), sz: 180), gz: 70), lifeMode: .hp, lifeCount: 12).sanitized()))
        stages.append(("survive-curve-ring", Stage(name: "c", mode: .survive, durationSec: 20,
            emitters: v163(emitters([.swirl, .boomerang, .tripleRing], boss: false), cv: 230) + v163(emitters([.orbit, .whirlwind], boss: false), ow: 220),
            lifeMode: .hp, lifeCount: 12).sanitized()))
        do {
            var follow = v163(movedEms(emitters([.orbit, .orbit], boss: false), mv: 3, mw: 90, mt: 2), ma: 60, ow: 160, fo: 1)
            follow[1].mir = 1
            stages.append(("survive-orbit-follow", Stage(name: "f", mode: .survive, durationSec: 20, emitters: follow, lifeMode: .hp, lifeCount: 12).sanitized()))
            var bossFollow = v163(emitters([.orbit, .whirlwind], boss: true), ow: 60)
            bossFollow[0].fo = 1
            stages.append(("boss-orbit-follow", Stage(name: "f", mode: .boss, durationSec: 60, bossHp: 250, bossMove: 4, emitters: bossFollow, lifeMode: .hp, lifeCount: 12).sanitized()))
            var low = emitters([.ring, .aim, .flower], boss: false)
            for i in low.indices { low[i].y = [0.75, 0.9, 1.0][i]; low[i].c = [48, 72, 40][i] }
            stages.append(("survive-low-many", Stage(name: "l", mode: .survive, durationSec: 20, emitters: low, lifeMode: .hp, lifeCount: 14).sanitized()))
            var st = Stage(name: "p", mode: .boss, durationSec: 90, bossHp: 600, bossMove: 1, emitters: emitters([.ring, .aim, .spiral], boss: true), lifeMode: .hp, lifeCount: 16)
            st.phases = 5
            stages.append(("boss-phase-banner163", st.sanitized()))
        }

        // 1.7.0: 段階ごとのボスの位置・ボス戦の撃ち始め・首ふり扇の向き・上の端の反射・光線の太さ・弾に載る発射台・弾幕パック5
        for (i, p) in DanmakuCore.Pattern.pack5.enumerated() {
            let d = p.pack5Defaults!
            let e = Emitter(t: p, x: 0.3 + 0.05 * Double(i), y: 0.2, s: 0, e: 30, i: d.i, c: d.c, v: d.v, r: d.r, k: i % 5)
            stages.append(("survive-p5-\(p.rawValue)", Stage(name: "p", mode: .survive, durationSec: 20, emitters: [e, Emitter(t: .ring, x: 0.5, y: 0.15, s: 0, e: 20, i: 1.2, c: 12, v: 2, r: 5, k: 2)], lifeMode: .hp, lifeCount: 12).sanitized()))
            var m = e; m.mir = 1; m.p = 1; m.aim = i % 3 == 0 ? 2 : (i % 3 == 1 ? 1 : nil); m.a = p == .needleRain ? 0 : 25
            var g = e; g.sz = 150; g.bw = Emitter.beamPatterns.contains(p) ? 250 : nil
            stages.append(("boss-p5-\(p.rawValue)", Stage(name: "p", mode: .boss, durationSec: 60, bossHp: 260, bossMove: 4, emitters: [m, g], lifeMode: .hp, lifeCount: 12).sanitized()))
        }
        do {
            var home = Stage(name: "h", mode: .boss, durationSec: 90, bossHp: 400, bossMove: 1, emitters: emitters([.ring, .aim, .orbit], boss: true), lifeMode: .hp, lifeCount: 16)
            home.hx = [0.5, 0.2, 0.8]; home.hy = [0.2, 0.3, 0.1]
            home.emitters[0].bs = 1.5; home.emitters[1].bs = 3; home.emitters[2].fo = 1
            stages.append(("boss-home170", home.sanitized()))
            var chase = home; chase.pm = [Simulation.chaseMove, Simulation.chaseMove, 4]; chase.bossLook = 6
            stages.append(("boss-home170-chase", chase.sanitized()))
            var dmg = home; dmg.mode = .damage; dmg.durationSec = 30; dmg.bossHp = nil; dmg.phases = 2; dmg.hx = [0.3, 0.7]; dmg.hy = [0.2, 0.2]
            stages.append(("damage-home170", dmg.sanitized()))
            var dragon = home; dragon.bossLook = 13; dragon.emitters = [Emitter(t: .dragonBreath, i: 3, bs: 2), Emitter(t: .dragonWings, i: 1.6, c: 6, v: 2.2, bs: 1)]
            stages.append(("dragon-home170", dragon.sanitized()))
            var w1 = Wave(kind: .boss, durationSec: 60, bossHp: 150, bossMove: 2, emitters: emitters([.ring, .bounce], boss: true))
            w1.hx = [0.2, 0.5, 0.8]; w1.hy = [0.1, 0.2, 0.3]; w1.emitters[0].bs = 2.5; w1.emitters[1].ub = 1; w1.emitters[1].bb = 1
            let w2 = Wave(kind: .survive, durationSec: 10, emitters: [Emitter(t: .aim, x: 0.4, y: 0.3, e: 10, i: 1.5, c: 3, v: 1.2, r: 60), Emitter(t: .ring, e: 10, i: 0.7, c: 5, v: 1.5, r: 9, k: 1, cr: 1)])
            stages.append(("seq-170", Stage(name: "q", mode: .sequence, durationSec: 0, emitters: [], lifeMode: .hp, lifeCount: 14, waves: [w1, w2, w1]).sanitized()))
        }
        // 発射台から離れた場所で始まる軌道(1.7.0 の弾幕作成モード)
        for (n, rv) in [nil, 1].enumerated() {
            let away = PathEdit.shift(FixtureExportTests.samplePath, dx: 60, dy: -45)
            var m = Emitter(t: .custom, x: 0.4, y: 0.35, e: 20, i: 1.3, c: 5, v: 2.4, r: 12, k: 2, a: 30, path: away)
            m.rv = rv
            stages.append(("survive-pathaway170-\(n)", Stage(name: "p", mode: .survive, durationSec: 20, emitters: [m], lifeMode: .hp, lifeCount: 15).sanitized()))
        }
        stages.append(("survive-ceil-sweep170", Stage(name: "u", mode: .survive, durationSec: 20, emitters: [
            Emitter(t: .bounceRing, x: 0.3, y: 0.4, e: 20, i: 0.9, c: 12, v: 2.4, r: 7, ub: 1), Emitter(t: .giantOrb, x: 0.7, y: 0.3, e: 20, i: 1.4, c: 2, v: 2, r: 20, a: 170, bb: 1, ub: 1),
            Emitter(t: .swayFan, x: 0.5, y: 0.6, e: 20, i: 0.4, c: 4, v: 2, r: 30, a: 180, ub: 1), Emitter(t: .sweep, x: 0.5, y: 0.5, e: 20, i: 0.15, c: 5, v: 2.5, r: 60, a: -120, mir: 1),
        ], lifeMode: .hp, lifeCount: 16).sanitized()))
        stages.append(("boss-beamwidth170", Stage(name: "w", mode: .boss, durationSec: 60, bossHp: 300, bossMove: 3,
            emitters: [Emitter(t: .chargeBeam, i: 2, c: 2, r: 40, bw: 350), Emitter(t: .gridLaser, i: 3, c: 5, bw: 40), Emitter(t: .sweepLaser, i: 3, c: 1, r: 50, sz: 60, bw: 180)], lifeMode: .hp, lifeCount: 16).sanitized()))
        // 弾に載る発射台: 狙い方・分裂・逆再生・大きさの変化・撃つ止める・段階つき。1つの弾に2つ載せるもの、たくさんの弾に載せるもの(上限)も
        stages.append(("survive-carrier170", Stage(name: "r", mode: .survive, durationSec: 20, emitters: [
            Emitter(t: .aim, x: 0.5, y: 0.15, e: 20, i: 2, c: 3, v: 0.9, r: 70), Emitter(t: .ring, e: 20, i: 0.6, c: 6, v: 1.4, r: 11, k: 1, cr: 1),
            Emitter(t: .needle, s: 3, e: 15, i: 1.1, c: 1, v: 3, k: 2, aim: 2, jr: 20, bn: 1.5, bo: 1, cr: 1), Emitter(t: .chargeBeam, e: 20, i: 1.7, c: 1, v: 2, k: 3, bw: 60, cr: 1),
        ], lifeMode: .hp, lifeCount: 18).sanitized()))
        stages.append(("survive-carrier170-many", Stage(name: "r", mode: .survive, durationSec: 20, emitters: [
            Emitter(t: .split, x: 0.5, y: 0.4, e: 20, i: 0.8, c: 30, v: 0.8, r: 90, om: 1), Emitter(t: .spiral, e: 20, i: 0.3, c: 3, v: 1.8, r: 13, k: 4, cr: 1),
            Emitter(t: .stepShot, x: 0.2, y: 0.2, e: 20, i: 2, c: 8, v: 1, r: 15, rv: 1), Emitter(t: .mine, e: 20, i: 1.3, c: 2, v: 2, r: 0, k: 2, cr: 3),
        ], lifeMode: .hp, lifeCount: 20).sanitized()))
        // 弾の位置まで最後に比べられるよう、最後まで進むやさしいもの
        for (n, child) in [Emitter(t: .ring, e: 10, i: 1.2, c: 3, v: 1.2, r: 17, k: 1, cr: 1), Emitter(t: .needleRing, e: 10, i: 1.5, c: 2, v: 2, r: 30, k: 2, aim: 2, jr: 30, cr: 1),
                           Emitter(t: .orbit, e: 10, i: 1.6, c: 3, v: 1.5, k: 3, ow: 60, cr: 1), Emitter(t: .homing, e: 10, i: 2, c: 1, v: 1, r: 20, k: 4, mir: 1, bn: 2, bo: 2, cr: 1)].enumerated() {
            stages.append(("survive-carrier170-mild\(n)", Stage(name: "r", mode: .survive, durationSec: 10, emitters: [
                Emitter(t: n == 1 ? .bounce : n == 3 ? .stepShot : .timed, x: 0.3 + 0.1 * Double(n), y: 0.2, e: 10, i: 3.5, c: 3, v: 0.9, r: 50, ub: 1), child], lifeMode: .hp, lifeCount: 20).sanitized()))
            var d = Stage(name: "r", mode: .damage, durationSec: 30, bossMove: 5, emitters: [Emitter(t: .cross, i: 4, c: 4, v: 0.8, r: 20, bs: 1), child], lifeMode: .hp, lifeCount: 20)
            d.hx = [0.3, 0.5, 0.7]; d.hy = [0.1, 0.2, 0.3]
            stages.append(("damage-carrier170-mild\(n)", d.sanitized()))
        }
        stages.append(("boss-carrier170", Stage(name: "r", mode: .boss, durationSec: 60, bossHp: 420, bossMove: 2, emitters: [
            Emitter(t: .homing, i: 2.5, c: 3, v: 1, r: 40), Emitter(t: .ring, i: 0.8, c: 5, v: 1.6, r: 17, ph: 12, gz: 150, cr: 1, fx: 45), Emitter(t: .aim, i: 0.9, c: 2, v: 2, r: 20, k: 3, ph: 3, bs: 2, cr: 1),
        ], lifeMode: .hp, lifeCount: 18, bossLook: 6, awaken: 2).sanitized()))

        // 1.8.0: 羊王(子羊の壁・夢の時間・昼と夜の弾・富士・おみくじ・のびる餅・独楽・大玉・初日の出)。ここより前の並びは変えない
        do {
            func sheep(_ moves: [DanmakuCore.Pattern], i: Double, forms: [Int]?, phases: Int? = nil, mode: DanmakuCore.Mode = .boss,
                       life: LifeMode = .hp, count: Int = 20, hp: Int = 300, move: Int? = nil, size: Int? = nil) -> Stage {
                let ems = moves.enumerated().map { idx, t in Emitter(t: t, x: 0.5, y: 0.2, s: Double(idx) * 0.5, e: 60, i: i, c: 1, v: 1, r: 0, k: idx % 5) }
                var st = Stage(name: "y", mode: mode, durationSec: 60, bossHp: mode == .boss ? hp : nil, bossMove: move, emitters: ems,
                               lifeMode: life, lifeCount: count, bossSize: size, bossLook: BossCharacter.sheep.rawValue)
                st.phases = phases
                st.forms = forms
                return st.sanitized()
            }
            let yAll = DanmakuCore.Pattern.sheep
            // 技を 1 つだけ置いたステージを、10 技 × 4 つの姿で(どの技も必ず照合する)
            for (mi, mv) in yAll.enumerated() {
                for f in 0..<4 { stages.append(("sheep-one-\(mi)-f\(f)", sheep([mv], i: 0.5, forms: [f, f, f]))) }
            }
            stages.append(("sheep-all-normal", sheep(yAll, i: 0.5, forms: nil)))
            stages.append(("sheep-all-forms-0123", sheep(yAll, i: 0.5, forms: [0, 1, 2, 3], phases: 4, hp: 150)))
            stages.append(("sheep-damage-forms", sheep(yAll, i: 0.5, forms: [1, 2, 3], mode: .damage)))
            stages.append(("sheep-lives-gold", sheep(yAll, i: 0.5, forms: [3, 3, 3], life: .lives, count: 3)))
            stages.append(("sheep-moved-big", sheep(Array(yAll.suffix(5)), i: 1.0, forms: [0, 2, 3], move: 4, size: 60)))
            stages.append(("sheep-home-small", moved(sheep([.sheepRoll, .sheepKoma, .sheepDawn, .sheepMochi], i: 0.3, forms: [2, 3, 3]), move: 2, size: 28, x: 0.7, y: 0.3)))
            stages.append(("sheep-doze-flip-count", sheep([.sheepDoze, .sheepFlip, .sheepCount], i: 0.3, forms: [1, 2, 3], life: .lives, count: 5)))
            var w1 = Wave(kind: .boss, durationSec: 40, bossHp: 150, bossMove: 0, emitters: yAll.prefix(5).map { Emitter(t: $0, x: 0.5, y: 0.2, s: 0, e: 40, i: 0.5, c: 1, v: 1, r: 0, k: 0) },
                          bossLook: BossCharacter.sheep.rawValue)
            w1.forms = [0, 1, 2]
            let w2 = Wave(kind: .boss, durationSec: 40, bossHp: 150, bossMove: 1, emitters: yAll.suffix(5).map { Emitter(t: $0, x: 0.5, y: 0.2, s: 0, e: 40, i: 0.5, c: 1, v: 1, r: 0, k: 0) },
                          bossLook: BossCharacter.sheep.rawValue)
            stages.append(("sheep-sequence", Stage(name: "ys", mode: .sequence, durationSec: 0, emitters: [], lifeMode: .hp, lifeCount: 20, waves: [w1, w2]).sanitized()))
        }

        // 手元で一部だけ確かめるとき: EXPORT_SIM_ONLY に名前の頭を渡すと、その名前のステージだけ書き出す(種は全部のときと同じ。CI では使わない)
        let only = ProcessInfo.processInfo.environment["EXPORT_SIM_ONLY"]
        var cases: [Case] = []
        var seed: UInt64 = 1
        let exportStart = Date()
        for (name, st) in stages {
            if let only, !name.hasPrefix(only) { seed += UInt64(ShotType.allCases.count * (name.hasPrefix("bodyhit") ? 5 : 4)); continue }
            print("fixture stage \(name) at \(Int(Date().timeIntervalSince(exportStart)))s")   // 進み具合(遅いときに、どこで止まっているかわかるように)
            for shot in ShotType.allCases {
                for style in (name.hasPrefix("bodyhit") ? Array(0..<5) : Array(0..<4)) {
                    seed += 1
                    let limit = (st.timeLimitSec + 3) * 120 + 144
                    let mv = moves(style: style, count: limit, seed: seed)
                    var sim = Simulation(stage: st, shotType: shot)
                    var used = 0
                    while sim.outcome == .playing && sim.tick < limit { sim.step(sim.tick < mv.count ? mv[sim.tick] : .zero); used += 1 }
                    let trimmed = Array(mv.prefix(used))
                    let r = sim.result
                    let outcome: String
                    switch sim.outcome { case .cleared: outcome = "cleared"; case .hit: outcome = "hit"; case .timeUp: outcome = "timeUp"; case .playing: outcome = "playing" }
                    cases.append(Case(name: "\(name)/\(shot.rawValue)/m\(style)", stage: st, shot: shot.rawValue,
                                      replay: Replay(moves: trimmed).encoded(), steps: used,
                                      expect: Expect(outcome: outcome, tick: sim.tick, hp: sim.hp, damage: sim.damageDealt,
                                                     lifeLeft: sim.lifeLeft, wave: sim.waveIndex, defeats: sim.defeats, bulletCount: r.bulletCount, bulletHash: r.bulletHash, bulletHashCoarse: r.bulletHashCoarse)))
                }
            }
        }
        // 偏りがないか(クリア・被弾・時間切れ)
        let counts = Dictionary(grouping: cases, by: { $0.expect.outcome }).mapValues(\.count)
        print("fixture outcomes:", counts, "total", cases.count)
        if only == nil {
            XCTAssertGreaterThan(counts["cleared"] ?? 0, 10)
            XCTAssertGreaterThan(counts["hit"] ?? 0, 10)
        }
        let enc = JSONEncoder()
        enc.outputFormatting = [.sortedKeys]
        try enc.encode(cases).write(to: URL(fileURLWithPath: path))
    }
}
