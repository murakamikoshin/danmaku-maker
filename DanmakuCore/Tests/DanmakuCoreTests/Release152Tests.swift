import XCTest
@testable import DanmakuCore

/// 1.5.2 の要望: 耐久の段階(pd)・8色目と9色目の弾(k 7・8)
final class Release152Tests: XCTestCase {

    private func boss(pd: [Int]?, phases: Int? = nil, hp: Int = 100, mode: DanmakuCore.Mode = .boss, limit: Int = 60) -> Stage {
        var st = Stage(name: "hold", mode: mode, durationSec: limit, bossHp: mode == .boss ? hp : nil, bossMove: 0,
                       emitters: [Emitter(t: .ring, i: 3, c: 1, v: 1)], lifeMode: .hp, lifeCount: 20)
        st.phases = phases
        st.pd = pd
        return st.sanitized()
    }

    /// 止まったまま(ボスの真下で撃ち続ける)、終わるまで進める。段階が変わった時刻と、終わりを返す
    private func play(_ st: Stage) -> (changes: [Int: Double], end: Double, sim: Simulation) {
        var sim = Simulation(stage: st)
        sim.invincible = true
        var changes: [Int: Double] = [1: 0], last = 1
        while sim.outcome == .playing && sim.tick < 200 * 120 {
            sim.step(.zero)
            if sim.phase != last { last = sim.phase; changes[last] = sim.waveT }
        }
        return (changes, sim.t, sim)
    }

    func testHoldsAreFittedAndClamped() {
        XCTAssertEqual(Wave.sanitizedPhaseHolds([0, 10], phases: 3), [0, 10, 0], "足りない段階は、ふつうの段階")
        XCTAssertEqual(Wave.sanitizedPhaseHolds([1, 99, 5, 5], phases: 3), [3, 60, 5])
        XCTAssertNil(Wave.sanitizedPhaseHolds([0, 0, 0], phases: 3))
        XCTAssertNil(Wave.sanitizedPhaseHolds([10], phases: 1), "段階なしのボスには付けない")
        XCTAssertNil(boss(pd: [5, 5, 5], mode: .damage).pd, "ダメージ勝負には付けない")
        var s = Stage(name: "s", mode: .survive, durationSec: 20, emitters: [Emitter(t: .ring)])
        s.pd = [5, 5, 5]
        XCTAssertNil(s.sanitized().pd)
    }

    func testRoundTripAndContentLevel() throws {
        var st = boss(pd: [0, 12, 0])
        st.emitters[0].k = 8
        let back = try JSONDecoder().decode(Stage.self, from: JSONEncoder().encode(st.sanitized()))
        XCTAssertEqual(back.pd, [0, 12, 0])
        XCTAssertEqual(back.emitters[0].k, 8)
        XCTAssertFalse(String(data: try JSONEncoder().encode(boss(pd: nil)), encoding: .utf8)!.contains("\"pd\""))
        XCTAssertGreaterThanOrEqual(DanmakuConfig.contentLevel, 11)   // いまの値は Release154Tests
        XCTAssertEqual(Set(Emitter.colorOrder), Set(0...Emitter.lastColor), "並べる色に、抜けも重なりもない")
    }

    func testBossTakesNoDamageUntilTimeIsUp() {
        let normal = play(boss(pd: nil))
        let held = play(boss(pd: [0, 10, 0]))
        XCTAssertEqual(normal.sim.outcome, .cleared)
        XCTAssertEqual(held.sim.outcome, .cleared)
        XCTAssertEqual(held.changes[2]!, normal.changes[2]!, accuracy: 1e-9, "耐久の前の段階は、これまでと同じ")
        // 帯の 1.2 秒 + 10 秒を耐えてから、第3段階へ
        XCTAssertEqual(held.changes[3]! - held.changes[2]!, 11.2, accuracy: 0.03)
    }

    func testFirstAndLastPhaseCanBeEndurance() {
        let r = play(boss(pd: [5, 0, 7]))
        XCTAssertEqual(r.sim.outcome, .cleared)
        XCTAssertEqual(r.changes[2]!, 5, accuracy: 0.03, "第1段階は、始まりから数える")
        XCTAssertEqual(r.end - r.changes[3]!, 8.2, accuracy: 0.03, "最後の段階は、耐えたら倒したことになる")
        XCTAssertEqual(r.sim.defeats, 1)
    }

    func testEveryPhaseEnduranceAndFivePhases() {
        let r = play(boss(pd: [4, 4, 4, 4, 4], phases: 5, hp: 100))
        XCTAssertEqual(r.sim.outcome, .cleared)
        XCTAssertEqual(r.changes.keys.sorted(), [1, 2, 3, 4, 5], "飛ばさずに全部の段階を通る")
        XCTAssertEqual(r.sim.damageDealt, 0, "耐久の間は、ダメージが入らない")
        XCTAssertEqual(r.end, 4 * 5 + 1.2 * 4, accuracy: 0.1)
    }

    func testStrongShotsCannotSkipAnEndurancePhase() {
        for shot in ShotType.allCases {
            for n in 2...5 {
                var pd = Array(repeating: 0, count: n); pd[n - 1] = 3
                var sim = Simulation(stage: boss(pd: pd, phases: n, hp: 100), shotType: shot)
                sim.invincible = true
                var seen = false
                while sim.outcome == .playing && sim.tick < 100 * 120 { sim.step(.zero); if sim.phase == n && sim.holdLeft != nil { seen = true } }
                XCTAssertTrue(seen, "\(shot) \(n)段階: 最後の耐久を通らずに倒せてしまう")
            }
        }
    }

    func testTooLongEnduranceRunsOutOfTime() {
        XCTAssertEqual(play(boss(pd: [60, 0, 0], limit: 30)).sim.outcome, .timeUp)
    }

    func testBarAndTimerForDisplay() {
        var sim = Simulation(stage: boss(pd: [10, 0, 0], hp: 300))
        sim.invincible = true
        XCTAssertEqual(sim.holdLeft, 10)
        XCTAssertEqual(sim.bossBarRatio, 1)
        while sim.waveT < 5 { sim.step(.zero) }
        XCTAssertEqual(sim.holdLeft!, 5, accuracy: 0.02)
        XCTAssertEqual(sim.bossBarRatio, 1 - 1.0 / 6, accuracy: 0.01, "バーは、次の段階の始まりまで、時間に合わせて減る")
        while sim.phase == 1 { sim.step(.zero) }
        XCTAssertNil(sim.holdLeft)
        XCTAssertEqual(sim.hp, 200)
    }

    func testSequenceResetsEnduranceForEachBoss() {
        var w1 = Wave(kind: .boss, durationSec: 30, bossHp: 100, bossMove: 0, emitters: [Emitter(t: .ring, i: 3, c: 1)])
        w1.phases = 2; w1.pd = [4, 0]
        var w2 = w1; w2.pd = [0, 6]
        var sim = Simulation(stage: Stage(name: "q", mode: .sequence, durationSec: 0, emitters: [], lifeMode: .hp, lifeCount: 20, waves: [w1, w2]).sanitized())
        sim.invincible = true
        XCTAssertEqual(sim.holdLeft, 4)
        var secondHold = false
        while sim.outcome == .playing && sim.tick < 100 * 120 {
            sim.step(.zero)
            if sim.waveIndex == 1 && sim.phase == 1 { XCTAssertNil(sim.holdLeft) }
            if sim.waveIndex == 1 && sim.phase == 2 && sim.holdLeft != nil { secondHold = true }
        }
        XCTAssertTrue(secondHold)
        XCTAssertEqual(sim.outcome, .cleared)
    }

    // MARK: 光線の予告・照射の秒数、発射台の名前

    func testBeamTimesAreRoundedAndOnlyForBeamPatterns() {
        XCTAssertNil(Emitter.sanitizedBeamCharge(1))
        XCTAssertEqual(Emitter.sanitizedBeamCharge(0.1), 0.3)
        XCTAssertEqual(Emitter.sanitizedBeamCharge(9), 3)
        XCTAssertEqual(Emitter.sanitizedBeamFire(0.649), 0.6)
        XCTAssertTrue(Emitter.beamPatterns.contains(.chargeBeam))
        XCTAssertFalse(Emitter.beamPatterns.contains(.ring))
        func kept(_ t: DanmakuCore.Pattern) -> Emitter { Stage(name: "b", mode: .survive, durationSec: 20, emitters: [Emitter(t: t, bc: 2, bf: 1.5)]).sanitized().emitters[0] }
        XCTAssertEqual(kept(.chargeBeam).bc, 2); XCTAssertEqual(kept(.chargeBeam).bf, 1.5)
        XCTAssertNil(kept(.ring).bc, "光線を撃たないパターンには付けない"); XCTAssertNil(kept(.ring).bf)
    }

    func testBeamFiresAfterChargeAndLastsForFireTime() {
        let st = Stage(name: "b", mode: .survive, durationSec: 20, emitters: [Emitter(t: .chargeBeam, s: 0, e: 0.5, i: 15, bc: 0.4, bf: 1.2)], lifeMode: .hp, lifeCount: 20).sanitized()
        var sim = Simulation(stage: st)
        sim.invincible = true
        var first: Double?, start: Double?, end: Double?
        while sim.waveT < 6 {
            sim.step(.zero)
            if first == nil, sim.bullets.contains(where: \.isBeam) { first = sim.waveT }
            if start == nil, sim.bullets.contains(where: \.beamFiring) { start = sim.waveT }
            if start != nil, end == nil, !sim.bullets.contains(where: \.isBeam) { end = sim.waveT }
        }
        XCTAssertEqual(start! - first!, 0.4, accuracy: 0.02)
        XCTAssertEqual(end! - start!, 1.2, accuracy: 0.02)
    }

    func testEmitterMemoStaysInDraftButNotInStage() throws {
        var m = Emitter(t: .ring)
        m.nm = "追尾の輪"
        let back = try JSONDecoder().decode(Emitter.self, from: JSONEncoder().encode(m))
        XCTAssertEqual(back.nm, "追尾の輪", "下書きには残る")
        XCTAssertNil(Stage(name: "n", mode: .survive, durationSec: 20, emitters: [m]).sanitized().emitters[0].nm, "ステージ(投稿・クリア確認)には入らない")
        let w = Wave(kind: .boss, durationSec: 60, bossHp: 200, bossMove: 0, emitters: [m])
        XCTAssertNil(Stage(name: "n", mode: .sequence, durationSec: 0, emitters: [], waves: [w]).sanitized().waves![0].emitters[0].nm)
    }

    func testSpeedKeepsTwoDecimals() {
        XCTAssertEqual(Stage(name: "v", mode: .survive, durationSec: 20, emitters: [Emitter(t: .ring, v: 2.37)]).sanitized().emitters[0].v, 2.37, "細かい速さ(0.01 刻み)が丸められない")
    }
}
