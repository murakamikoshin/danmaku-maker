import XCTest
@testable import DanmakuCore

/// 1.5.1 の要望: 弾の大きさ(sz)・画面の外でも消さない(om)・発射位置のずれ(jr)・白い弾(k 6)・段階ごとのボスの動き(pm)
final class Release151Tests: XCTestCase {

    // MARK: 値の整え

    func testSizeIsRoundedClampedAndDefaultIsNotStored() {
        XCTAssertNil(Emitter.sanitizedSize(100))
        XCTAssertNil(Emitter.sanitizedSize(nil))
        XCTAssertEqual(Emitter.sanitizedSize(20), 50)
        XCTAssertEqual(Emitter.sanitizedSize(999), 200, "上限は200%(有料の巨大弾と同じ大きさにしない)")
        XCTAssertEqual(Emitter.sanitizedSize(146), 150)
        XCTAssertEqual(Emitter(t: .ring, sz: 120).sz, 120)
    }

    func testJitterIsRoundedAndDroppedForPositionlessAndDragonMoves() {
        XCTAssertNil(Emitter.sanitizedJitter(0))
        XCTAssertEqual(Emitter.sanitizedJitter(3), 10)
        XCTAssertEqual(Emitter.sanitizedJitter(500), 150)
        XCTAssertEqual(Emitter(t: .ring, jr: 40).jr, 40)
        XCTAssertNil(Emitter(t: .rain, jr: 40).jr, "雨は発射位置を使わないので、ずらさない")
        XCTAssertNil(Emitter(t: .sideL, jr: 40).jr)
        let dragon = Emitter(t: .dragonBreath, sz: 200, om: 1, jr: 40)
        XCTAssertNil(dragon.sz); XCTAssertNil(dragon.om); XCTAssertNil(dragon.jr)
    }

    func testNewFieldsRoundTripThroughJSON() throws {
        var st = Stage(name: "r", mode: .boss, durationSec: 60, bossHp: 300, bossMove: 1,
                       emitters: [Emitter(t: .aim, k: Emitter.whiteColor, sz: 150, om: 1, jr: 30)])
        st.pm = [1, 4, 6]
        let back = try JSONDecoder().decode(Stage.self, from: JSONEncoder().encode(st.sanitized()))
        XCTAssertEqual(back.emitters[0].sz, 150)
        XCTAssertEqual(back.emitters[0].om, 1)
        XCTAssertEqual(back.emitters[0].jr, 30)
        XCTAssertEqual(back.emitters[0].k, Emitter.whiteColor, "白(6)は丸められない")
        XCTAssertEqual(back.pm, [1, 4, 6])
        // 標準の値は、データに入れない(これまでのステージと同じ形)
        let plain = String(data: try JSONEncoder().encode(Emitter(t: .ring)), encoding: .utf8)!
        XCTAssertFalse(plain.contains("\"sz\"") || plain.contains("\"om\"") || plain.contains("\"jr\""))
    }

    func testPhaseMovesAreFittedToPhaseCount() {
        XCTAssertEqual(Wave.sanitizedPhaseMoves([1, 4], phases: 4, base: 1), [1, 4, 4, 4], "足りない段階は最後の値で埋める")
        XCTAssertEqual(Wave.sanitizedPhaseMoves([1, 4, 6, 2, 3], phases: 3, base: 1), [1, 4, 6])
        XCTAssertNil(Wave.sanitizedPhaseMoves([2, 2, 2], phases: 3, base: 2), "全部同じなら入れない")
        XCTAssertNil(Wave.sanitizedPhaseMoves([2, 5], phases: 1, base: 2), "段階なしのボスには付けない")
        XCTAssertEqual(Wave.sanitizedPhaseMoves([0, 99], phases: 2, base: 0), [0, Simulation.bossMoveCount - 1])
        // 耐えきるでは使わない
        var s = Stage(name: "s", mode: .survive, durationSec: 20, emitters: [Emitter(t: .ring)])
        s.pm = [1, 2, 3]
        XCTAssertNil(s.sanitized().pm)
    }

    func testContentLevelIsAtLeast10() {
        XCTAssertGreaterThanOrEqual(DanmakuConfig.contentLevel, 10)   // いまの値は Release152Tests
    }

    // MARK: 当たり判定

    func testScaleMultipliesHitAndGrazeAndBeamWidth() {
        var b = Bullet(x: 0, y: 0, vx: 0, vy: 0, color: 0)
        let base = b.hitDistanceSquared
        b.scale = 2
        // 倍率が掛かるのは弾の半径(3)だけ。自機の半径(2.5)は変わらない(1.6.2)
        XCTAssertEqual(base.squareRoot(), 5.5, accuracy: 1e-9)
        XCTAssertEqual(b.hitDistanceSquared.squareRoot(), 3 * 2 + 2.5, accuracy: 1e-9)
        b.scale = 0.2
        XCTAssertEqual(b.hitDistanceSquared.squareRoot(), 3 * 0.2 + 2.5, accuracy: 1e-9)
        b.scale = 2
        XCTAssertGreaterThan(b.grazeDistanceSquared, DanmakuConfig.grazeRadiusSquared)
        // 光線: 標準の太さでは当たらない距離でも、2倍の太さなら当たる
        var beam = Bullet.beam(x: 0, y: 100, angle: 0, color: 0)
        beam.age = DanmakuConfig.beamCharge + 0.01
        XCTAssertFalse(beam.beamHits(50, 100 + 12))
        beam.scale = 2
        XCTAssertTrue(beam.beamHits(50, 100 + 12))
    }

    func testBigBulletsHitFromFurtherAway() {
        // 自機の真上から1発だけ落とす。大きい弾は、標準の弾より早く(遠くで)当たる
        func hitTick(_ sz: Int?) -> Int {
            let st = Stage(name: "h", mode: .survive, durationSec: 20,
                           emitters: [Emitter(t: .aim, x: 0.5, y: 0.3, s: 0, e: 1, i: 5, c: 1, v: 1, r: 0, k: 0, sz: sz)]).sanitized()
            var sim = Simulation(stage: st)
            while sim.outcome == .playing && sim.tick < 20 * 120 { sim.step(.zero) }
            XCTAssertEqual(sim.outcome, .hit, "自機狙いの1発に当たる(大きさ \(sz ?? 100)%)")
            return sim.tick
        }
        XCTAssertLessThan(hitTick(200), hitTick(nil))
        XCTAssertLessThan(hitTick(nil), hitTick(50))
    }

    // MARK: 画面の外でも消さない

    func testWideCullKeepsBulletsJustOutsideTheScreen() {
        var b = Bullet(x: -60, y: 100, vx: 0, vy: 0, color: 0)
        XCTAssertEqual(b.offscreenMargin, 20)
        b.wideCull = true
        XCTAssertEqual(b.offscreenMargin, Emitter.wideMargin)
        // 実際のステージでも、画面の外に出た弾の数が多く残る
        func count(_ om: Int?) -> Int {
            let st = Stage(name: "o", mode: .survive, durationSec: 20,
                           emitters: [Emitter(t: .ring, x: 0.5, y: 0.2, s: 0, e: 20, i: 0.3, c: 16, v: 3, r: 0, k: 0, om: om)]).sanitized()
            var sim = Simulation(stage: st)
            sim.invincible = true
            for _ in 0..<(6 * 120) { sim.step(.zero) }
            return sim.bullets.count
        }
        XCTAssertGreaterThan(count(1), count(nil))
    }

    // MARK: 発射位置のずれ

    func testJitterIsDeterministicAndInsideTheSquare() {
        let m = Emitter(t: .ring, x: 0.4, y: 0.3, jr: 60)
        var seen = Set<Int>()
        for shot in 0..<200 {
            let a = Emitter.jitterOffset(m, shot: shot, radius: 60)
            let b = Emitter.jitterOffset(m, shot: shot, radius: 60)
            XCTAssertEqual(a.dx, b.dx); XCTAssertEqual(a.dy, b.dy)
            XCTAssertLessThanOrEqual(abs(a.dx), 60); XCTAssertLessThanOrEqual(abs(a.dy), 60)
            seen.insert(Int(a.dx.rounded()))
        }
        XCTAssertGreaterThan(seen.count, 50, "撃つたびに、ちがう場所へずれる")
    }

    func testJitterMovesTheFirstBullet() {
        func first(_ jr: Int?) -> Point {
            var out: [Bullet] = []
            var r1 = Mulberry32(seed: 1), r2 = Mulberry32(seed: 2)
            Simulation.emitAimed(Emitter(t: .ring, x: 0.5, y: 0.2, c: 1, jr: jr), shot: 3, cx: 180, cy: 100, px: 180, py: 400,
                                 aimRng: &r1, rng: &r2, into: &out)
            return Point(x: out[0].x, y: out[0].y)
        }
        let p0 = first(nil), p1 = first(80)
        XCTAssertNotEqual(p0, p1)
        XCTAssertLessThanOrEqual(abs(p1.x - p0.x), 80)
        XCTAssertLessThanOrEqual(abs(p1.y - p0.y), 80)
    }

    func testScaleAndWideCullAreSetOnFiredBulletsOnly() {
        var out: [Bullet] = []
        var r1 = Mulberry32(seed: 1), r2 = Mulberry32(seed: 2)
        Simulation.emitAimed(Emitter(t: .ring, c: 8, sz: 200, om: 1), shot: 0, cx: 180, cy: 100, px: 180, py: 400, aimRng: &r1, rng: &r2, into: &out)
        XCTAssertEqual(out.count, 8)
        XCTAssertTrue(out.allSatisfy { $0.scale == 2 && $0.wideCull })
    }

    // MARK: 段階ごとの動き

    func testBossMovementChangesWithPhaseAndGlidesWithoutJumping() {
        var st = Stage(name: "pm", mode: .boss, durationSec: 60, bossHp: 120, bossMove: 0,
                       emitters: [Emitter(t: .ring, i: 3, c: 1, v: 1)], lifeMode: .hp, lifeCount: 20)
        st.pm = [0, 6, 6]   // 止まる → ワープ
        var sim = Simulation(stage: st.sanitized())
        sim.invincible = true
        var last = sim.bossPosition
        var maxJump = 0.0
        var moved = false
        var reachedPhase2 = false
        // 自機をボスの真下へ動かして撃ち続ける(HP を減らして段階を進める)
        while sim.outcome == .playing && sim.tick < 60 * 120 {
            let dx = sim.bossPosition.x - sim.player.x
            sim.step(Move(dx: Int8(max(-8, min(8, dx * 4))), dy: 0))
            let p = sim.bossPosition
            maxJump = max(maxJump, hypot(p.x - last.x, p.y - last.y))
            if sim.phase >= 2 { reachedPhase2 = true; if hypot(p.x - 180, p.y - 0.18 * 540) > 5 { moved = true } }
            last = p
        }
        XCTAssertTrue(reachedPhase2, "段階2まで進む")
        XCTAssertTrue(moved, "段階2から、止まっていたボスが動き出す")
        // ワープの動きそのものが、速いところで 1 ステップ 4.35px ほど動く(1.6.3 で、段階の名前の帯の間はボスが倒れにくくなり、そこまで見えるようになった)。
        // 瞬間移動なら何十 px も飛ぶ
        XCTAssertLessThan(maxJump, 4.5, "段階が変わっても、ボスは瞬間移動しない(1ステップの移動が小さい)")
    }

    func testWithoutPhaseMovesNothingChanges() {
        // pm が無いステージは、これまでとまったく同じ動き(照合データとも一致する)
        let st = Stage(name: "b", mode: .boss, durationSec: 60, bossHp: 150, bossMove: 4,
                       emitters: [Emitter(t: .ring, i: 0.5, c: 8)], lifeMode: .hp, lifeCount: 20).sanitized()
        var a = Simulation(stage: st)
        for _ in 0..<(30 * 120) {
            let before = Simulation.bossPoint(move: 4, t: a.waveT)
            if a.waveT >= 0 { XCTAssertEqual(a.bossPosition, before) }
            a.step(.zero)
            if a.outcome != .playing { break }
        }
    }
}
