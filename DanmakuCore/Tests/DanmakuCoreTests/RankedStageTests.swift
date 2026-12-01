import XCTest
@testable import DanmakuCore

/// ランク戦のステージと勝ち負け。サーバー(TypeScript)との照合データも、ここで書き出す
final class RankedStageTests: XCTestCase {
    func testStageShape() {
        let st = RankedStage.stage(seed: 12345)
        XCTAssertEqual(st.mode, .survive)
        XCTAssertEqual(st.durationSec, 180)
        XCTAssertEqual(st.lifeMode, .lives)
        XCTAssertEqual(st.lifeCount, 1)
        // 区切りが進むほど、発射台が多い(難しい)
        // 最後の2つは、ボスの乱入の技
        let normal = Array(st.emitters.dropLast(RankedStage.invasionSegments.count))
        func count(_ k: Int) -> Int { normal.filter { Int($0.s) / RankedStage.segmentSeconds == k }.count }
        XCTAssertLessThanOrEqual(count(0), count(11))
        XCTAssertEqual(RankedStage.hard(segment: 0), 300)
        XCTAssertEqual(RankedStage.hard(segment: 11), 993)
        XCTAssertTrue(st.emitters.allSatisfy { $0.aim == 1 }, "自機狙いにしない(二人が同じ弾をよける)")
        // どの発射台も、自分の区切りの中で始まって終わる
        for e in normal {
            let k = Int(e.s) / RankedStage.segmentSeconds
            XCTAssertEqual(e.e, Double((k + 1) * RankedStage.segmentSeconds))
            XCTAssertLessThan(e.s, e.e)
        }
        XCTAssertEqual(RankedStage.stage(seed: 12345), st, "同じ種なら同じステージ")
        XCTAssertNotEqual(RankedStage.stage(seed: 12346).emitters, st.emitters)
    }

    /// 自機がどこにいても、撃たれる弾と、その動きはまったく同じ(相手の画面に見える弾と、相手がよけている弾が同じになる)。
    /// (シミュレーションどうしで比べると、無敵でも当たった弾は消えるので、撃つところと動きを直接比べる)
    func testBulletsDoNotDependOnPlayer() {
        let W = DanmakuConfig.width, H = DanmakuConfig.height
        for seed: UInt32 in [1, 42, 0xDEAD_BEEF] {
            for m in RankedStage.stage(seed: seed).emitters {
                func shoot(px: Double, py: Double) -> [Bullet] {
                    var out: [Bullet] = []
                    var rng = Mulberry32(seed: 9), aimRng = Mulberry32(seed: 3)
                    for k in 0..<3 {
                        Simulation.emitAimed(m, shot: k, cx: m.x * W, cy: m.y * H, px: px, py: py, aimRng: &aimRng, rng: &rng, into: &out)
                    }
                    for _ in 0..<240 {
                        for i in out.indices { _ = out[i].advance(dt: DanmakuConfig.step, width: W, playerX: px, playerY: py) }
                    }
                    return out
                }
                XCTAssertEqual(shoot(px: W * 0.15, py: H * 0.9), shoot(px: W * 0.85, py: H * 0.6), "seed \(seed) \(m.t)")
            }
        }
    }

    /// ボスの乱入: 2回・別のボス・いつでも売っているボスだけ・その間はふだんの弾幕が休む
    func testInvasions() {
        var seen = Set<BossCharacter>()
        for seed: UInt32 in 0..<300 {
            let inv = RankedStage.invasions(seed: seed &* 2_654_435_761)
            XCTAssertEqual(inv.map(\.start), [60, 120])
            XCTAssertNotEqual(inv[0].boss, inv[1].boss)
            for v in inv {
                seen.insert(v.boss)
                XCTAssertTrue(v.boss.purchasable && v.boss.season == nil && v.boss != .dragon)
                XCTAssertEqual(v.emitter.t.bossCharacter, v.boss, "そのボスの専用の技")
            }
        }
        XCTAssertEqual(seen.count, RankedStage.invasionMoves.count, "どのボスも出る")
        let st = RankedStage.stage(seed: 12345)
        let inv = RankedStage.invasions(seed: 12345)
        XCTAssertEqual(Array(st.emitters.suffix(2)), inv.map(\.emitter))
        for v in inv {
            XCTAssertFalse(st.emitters.dropLast(2).contains { $0.s >= v.start && $0.s < v.leave }, "乱入の間は、ふだんの弾幕を撃たない")
        }
    }

    /// 乱入の技も、自機の位置に左右されない(画面の外へ出るまで、枝分かれも含めて比べる)
    func testInvasionMovesDoNotDependOnPlayer() {
        let W = DanmakuConfig.width, H = DanmakuConfig.height
        for (_, moves) in RankedStage.invasionMoves {
            for m in moves {
                let e = Emitter(t: m.t, x: 0.5, y: 0.2, s: 0, e: 7.5, i: m.i, c: m.c, v: m.v, r: m.r, aim: 1)
                func run(_ px: Double, _ py: Double) -> [Bullet] {
                    var bs: [Bullet] = [], trace: [Bullet] = []
                    var rng = Mulberry32(seed: 9), ar = Mulberry32(seed: 3)
                    var next = 0.0, k = 0
                    for s in 0..<(12 * 120) {
                        while Double(s) / 120 >= next && next < 7.5 {
                            Simulation.emitAimed(e, shot: k, cx: W / 2, cy: H * 0.2, px: px, py: py, aimRng: &ar, rng: &rng, into: &bs)
                            k += 1; next += m.i
                        }
                        var keep: [Bullet] = []
                        for var b in bs {
                            switch b.advance(dt: DanmakuConfig.step, width: W, playerX: px, playerY: py) {
                            case .burst: keep += b.fragments()
                            case .gone: break
                            case .alive:
                                if b.isDormant || b.isBeam || b.isBlast || (b.x > -80 && b.x < W + 80 && b.y > -80 && b.y < H + 80) { keep.append(b) }
                            }
                        }
                        bs = keep
                        if s % 12 == 0 { trace += bs }
                    }
                    return trace
                }
                let a = run(W * 0.15, H * 0.9)
                XCTAssertFalse(a.isEmpty, "\(m.t)")
                XCTAssertEqual(a, run(W * 0.85, H * 0.6), "\(m.t)")
            }
        }
    }

    func testSegmentSeedWraps() {
        XCTAssertEqual(RankedStage.segmentSeed(0xFFFF_FFFF, 1), 0xFFFF_FFFF &+ 0x9E37_79B1)
        XCTAssertEqual(RankedStage.segmentSeed(7, 0), 7)
    }

    func testScoreAndCompare() {
        let still = RankedStage.score(seed: 99, moves: Array(repeating: .zero, count: 30_000))
        XCTAssertGreaterThan(still.ticks, 0)
        XCTAssertLessThanOrEqual(still.ticks, 180 * 120 + 1)
        // 記録が途中で尽きたら、そこで終わり
        let short = RankedStage.score(seed: 99, moves: Array(repeating: .zero, count: 50))
        XCTAssertLessThanOrEqual(short.ticks, 50)
        XCTAssertEqual(RankedStage.compare(.init(ticks: 100, grazes: 0), .init(ticks: 99, grazes: 50)), 1)
        XCTAssertEqual(RankedStage.compare(.init(ticks: 100, grazes: 3), .init(ticks: 100, grazes: 5)), -1)
        XCTAssertEqual(RankedStage.compare(.init(ticks: 100, grazes: 5), .init(ticks: 100, grazes: 5)), 0)
    }

    /// 無敵で最後まで進めると、180 秒で終わる(上限)
    func testEndsAt180() {
        var sim = Simulation(stage: RankedStage.stage(seed: 5))
        sim.invincible = true
        while sim.outcome == .playing && sim.tick < 200 * 120 { sim.step(.zero) }
        XCTAssertEqual(sim.outcome, .cleared)
        XCTAssertGreaterThanOrEqual(sim.t, 180)
        XCTAssertLessThan(sim.t, 181)
    }

    // MARK: サーバーとの照合データ(EXPORT_RANKED_FIXTURES にファイルの場所を渡したときだけ書き出す)

    struct Fixture: Codable {
        var seed: UInt32
        var stage: Stage
        var style: Int
        var replay: String
        var steps: Int
        var ticks: Int
        var grazes: Int
        /// 無敵で最後まで進めたときの、弾の数・位置(丸め)・かすった数(後半の区切りまで一致を確かめる)
        var fullBullets: Int
        var fullHashCoarse: UInt32
        var fullGrazes: Int
        var fullTicks: Int
    }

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
            case 0: out.append(.zero)
            case 1:
                if i % 24 == 0 { dx = Int(r.unit() * 8) - 4; dy = Int(r.unit() * 6) - 3 }
                out.append(Move(dx: Int8(dx), dy: Int8(dy)))
            case 2: out.append(Move(dx: Int8((i / 90) % 2 == 0 ? 3 : -3), dy: 0))
            default:
                if i % 12 == 0 { dx = Int(r.unit() * 40) - 20; dy = Int(r.unit() * 30) - 15 }
                out.append(Move(dx: Int8(dx), dy: Int8(dy)))
            }
        }
        return out
    }

    func testExportFixtures() throws {
        guard let path = ProcessInfo.processInfo.environment["EXPORT_RANKED_FIXTURES"] else { throw XCTSkip("書き出し先が無いので飛ばす") }
        var out: [Fixture] = []
        let seeds: [UInt32] = [1, 42, 777, 9_999, 123_456, 0xDEAD_BEEF, 0xFFFF_FFFF, 31_337, 12, 14, 72, 2_009]   // 後ろの4つは、乱入の技が全部入るように
        var rs: UInt64 = 10
        for seed in seeds {
            let st = RankedStage.stage(seed: seed)
            var full = Simulation(stage: st)
            full.invincible = true
            while full.outcome == .playing && full.tick < 200 * 120 { full.step(.zero) }
            let fr = full.result
            for style in 0..<4 {
                rs += 1
                let mv = moves(style: style, count: 24_000, seed: rs)
                let sc = RankedStage.score(seed: seed, moves: mv)
                let used = Array(mv.prefix(sc.ticks))
                out.append(Fixture(seed: seed, stage: st, style: style, replay: Replay(moves: used).encoded(), steps: used.count,
                                   ticks: sc.ticks, grazes: sc.grazes, fullBullets: fr.bulletCount, fullHashCoarse: fr.bulletHashCoarse,
                                   fullGrazes: full.grazeCount, fullTicks: full.tick))
            }
        }
        let enc = JSONEncoder()
        enc.outputFormatting = [.sortedKeys]
        try enc.encode(out).write(to: URL(fileURLWithPath: path))
        print("ranked fixtures:", out.count, "ticks:", out.map(\.ticks))
    }
}
