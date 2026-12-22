import XCTest
@testable import DanmakuCore

/// 1.6.3: 要望の対応(発射台を画面の下まで・72発まで、動きの向き・動き始めの位置・螺旋、はじける数と大きさの引き継ぎ、
/// 曲がり具合・円の広さ・衛星がついていく、段階の名前の帯の間はボスに攻撃が効かない)
final class Release163Tests: XCTestCase {
    func testContentLevel() { XCTAssertGreaterThanOrEqual(DanmakuConfig.contentLevel, 15) }

    // MARK: 範囲

    func testLowerEmittersAndMoreBullets() {
        var m = Emitter(t: .ring, x: 0.5, y: 0.95, e: 20, c: 70)
        let st = Stage(name: "l", mode: .survive, durationSec: 20, emitters: [m]).sanitized()
        XCTAssertEqual(st.emitters[0].y, 0.95)
        XCTAssertEqual(st.emitters[0].c, 70)
        XCTAssertTrue(st.emitters[0].uses163)
        m.y = 1.4; m.c = 200
        let clamped = Stage(name: "l", mode: .survive, durationSec: 20, emitters: [m]).sanitized()
        XCTAssertEqual(clamped.emitters[0].y, 1)
        XCTAssertEqual(clamped.emitters[0].c, 72)
        XCTAssertFalse(Emitter(t: .ring, y: 0.6, c: 36).uses163)
    }

    // MARK: 動き

    func testMoveWithoutNewOptionsIsUnchanged() {
        // 向き・始まりの位置がないときは、1.6.2 と同じ式の値(サーバーと照合済みの記録を壊さない)
        for mv in [1, 2, 3, 4, 5] {
            let m = Emitter(t: .ring, x: 0.5, y: 0.3, e: 20, mv: mv, mw: 80, mt: 3)
            for t in stride(from: 0.0, through: 6, by: 0.37) {
                let o = Emitter.moveOffset(m, t: t)
                let ph = 2 * Double.pi * t / 3
                switch mv {
                case 1: XCTAssertEqual(o.dx, 80 * sin(ph)); XCTAssertEqual(o.dy, 0)
                case 2: XCTAssertEqual(o.dy, 80 * sin(ph))
                case 3: XCTAssertEqual(o.dx, 80 * sin(ph)); XCTAssertEqual(o.dy, 80 * (1 - cos(ph)))
                case 4: XCTAssertEqual(o.dy, 80 * 0.5 * sin(2 * ph))
                default: break
                }
            }
        }
    }

    func testReverseStartsTheOtherWay() {
        let right = Emitter(t: .ring, x: 0.5, y: 0.3, e: 20, mv: 1)
        let left = Emitter(t: .ring, x: 0.5, y: 0.3, e: 20, mv: 1, mr: 1)
        XCTAssertGreaterThan(Emitter.moveOffset(right, t: 0.5).dx, 0)
        XCTAssertLessThan(Emitter.moveOffset(left, t: 0.5).dx, 0)
        XCTAssertEqual(Emitter.moveOffset(left, t: 0.5).dx, -Emitter.moveOffset(right, t: 0.5).dx)
    }

    func testCircleStartAngle() {
        // 始まりの位置 90°: 円の右端から回り始める(決めた位置から幅ぶん右・幅ぶん下)
        let m = Emitter(t: .ring, x: 0.5, y: 0.3, e: 20, mv: 3, mw: 60, ma: 90)
        let o = Emitter.moveOffset(m, t: 0)
        XCTAssertEqual(o.dx, 60, accuracy: 1e-9)
        XCTAssertEqual(o.dy, 60, accuracy: 1e-9)
        XCTAssertNil(Emitter(t: .ring, mv: 3, ma: 360).ma)   // 1周は 0 と同じ(入れない)
        XCTAssertEqual(Emitter(t: .ring, mv: 3, ma: 50).ma, 45)
        XCTAssertNil(Emitter(t: .ring, ma: 90).ma)            // 動かない発射台には付けない
        XCTAssertNil(Emitter(t: .ring, mv: 6, mr: 1, ma: 90).ma)   // 自機を追うには効かない
    }

    func testSpiralGrowsAndComesBack() {
        let m = Emitter(t: .ring, x: 0.5, y: 0.3, e: 20, mv: EmitterMove.spiral.rawValue, mw: 100, mt: 2)
        func r(_ t: Double) -> Double { let o = Emitter.moveOffset(m, t: t); return (o.dx * o.dx + o.dy * o.dy).squareRoot() }
        XCTAssertEqual(r(0), 0, accuracy: 1e-9)
        XCTAssertEqual(r(4), 100, accuracy: 1e-6)        // 2周で幅まで
        XCTAssertEqual(r(8), 0, accuracy: 1e-6)          // 4周で中心へ
        XCTAssertLessThan(r(1), r(3))
    }

    func testSpiralComesWithCircle() {
        XCTAssertFalse(EmitterMove.paid.contains(EmitterMove.spiral))   // 商品にはしない
        XCTAssertEqual(EmitterMove.spiral.includedWith, .circle)
        XCTAssertFalse(Ownership().has(EmitterMove.spiral))
        XCTAssertTrue(Ownership(owned: [.move(.circle)]).has(EmitterMove.spiral))
        XCTAssertTrue(Ownership(owned: [.movePack]).has(EmitterMove.spiral))
        XCTAssertFalse(Ownership(owned: [.move(.eight)]).has(EmitterMove.spiral))
    }

    // MARK: はじける数・大きさの引き継ぎ

    private func burst(_ m: Emitter) -> [Bullet] {
        var rng = Mulberry32(seed: 3), aim = Mulberry32(seed: 4), out: [Bullet] = []
        Simulation.emitAimed(m, shot: 0, cx: 180, cy: 100, px: 180, py: 450, aimRng: &aim, rng: &rng, into: &out)
        return out
    }

    func testBurstCountAndInheritedSize() {
        for t in Emitter.burstPatterns {
            let e = Emitter(t: t, x: 0.5, y: 0.2, e: 20, c: 2, sz: 160, bk: 13)
            XCTAssertEqual(e.bk, 13)
            let shot = burst(e)
            guard let parent = shot.first(where: { $0.burstN == 13 }) else { XCTFail("\(t): はじける弾が出ない"); continue }
            let kids = parent.fragments().filter { !$0.isBlast }
            XCTAssertEqual(kids.count, 13, "\(t)")
            XCTAssertTrue(kids.allSatisfy { $0.scale == 1.6 }, "\(t): 大きさを引き継ぐ")
        }
        XCTAssertNil(Emitter(t: .ring, bk: 9).bk)   // はじけないパターンには付けない
    }

    func testBurstPatternsAreExactlyTheBurstingOnes() {
        // はじける弾を出す、ボス専用でないパターンが、burstPatterns とそろっていること(サーバーの BURST_PATTERNS と同じ)
        var found: Set<DanmakuCore.Pattern> = []
        for t in DanmakuCore.Pattern.allCases where t.bossCharacter == nil && t.dragonMove == nil && t != .custom {
            for shot in 0..<4 {
                let b = burst(Emitter(t: t, x: 0.5, y: 0.2, e: 20, c: 4, v: 2))
                _ = shot
                if b.contains(where: { $0.script == 2 || $0.isMine || $0.script == Bullet.proximityScript }) { found.insert(t) }
            }
        }
        XCTAssertEqual(found, Emitter.burstPatterns)
    }

    func testGrowingParentPassesItsCurrentSize() {
        var p = Bullet(x: 100, y: 100, vx: 0, vy: 120, color: 0, script: 2)
        p.scale = 0.6; p.scaleRate = 0.5; p.scaleTo = 2
        let kids = p.fragments()
        XCTAssertEqual(kids.count, DanmakuConfig.splitCount)
        XCTAssertTrue(kids.allSatisfy { $0.scale == 0.6 && $0.scaleRate == 0.5 && $0.scaleTo == 2 })
    }

    // MARK: 曲がり具合・円の広さ

    func testCurveScalesTurn() {
        let base = burst(Emitter(t: .swirl, x: 0.5, y: 0.2, e: 20, c: 4))
        let more = burst(Emitter(t: .swirl, x: 0.5, y: 0.2, e: 20, c: 4, cv: 250))
        XCTAssertEqual(base.count, more.count)
        for (a, b) in zip(base, more) { XCTAssertEqual(b.turn, a.turn * 2.5, accuracy: 1e-12) }
        XCTAssertNil(Emitter(t: .ring, cv: 200).cv)
    }

    func testRingSizeWidensSatellites() {
        let base = burst(Emitter(t: .orbit, x: 0.5, y: 0.2, e: 20, c: 6))
        let wide = burst(Emitter(t: .orbit, x: 0.5, y: 0.2, e: 20, c: 6, ow: 200))
        for (a, b) in zip(base, wide) {
            let ra = ((a.x - 180) * (a.x - 180) + (a.y - 100) * (a.y - 100)).squareRoot()
            let rb = ((b.x - 180) * (b.x - 180) + (b.y - 100) * (b.y - 100)).squareRoot()
            XCTAssertEqual(rb, ra * 2, accuracy: 1e-9)
            XCTAssertEqual(b.turn, a.turn / 2, accuracy: 1e-12)
        }
        let whirl = burst(Emitter(t: .whirlwind, x: 0.5, y: 0.2, e: 20, c: 6, ow: 300))
        XCTAssertTrue(whirl.allSatisfy { $0.u3 == 48 })
    }

    func testSatellitesFollowMovingEmitter() {
        func spread(follow: Bool) -> Double {
            var m = Emitter(t: .orbit, x: 0.5, y: 0.2, e: 20, i: 5, c: 6, v: 1, mv: 1, mw: 150, mt: 1)
            m.fo = follow ? 1 : nil
            var sim = Simulation(stage: Stage(name: "f", mode: .survive, durationSec: 20, emitters: [m]).sanitized())
            var seen = 0.0
            while sim.outcome == .playing && sim.waveT < 1.4 {
                sim.step(.zero)
                if sim.waveT > 0.3, sim.bullets.count == 6 {
                    let cx = sim.bullets.map(\.x).reduce(0, +) / 6
                    let p = sim.emitterPoint(0)
                    seen = max(seen, abs(cx - p.x))
                }
            }
            return seen
        }
        // ついていくと、輪の中心が発射台から離れない
        XCTAssertLessThan(spread(follow: true), 5)
        XCTAssertGreaterThan(spread(follow: false), 30)
    }

    // MARK: 段階の名前の帯

    func testBossTakesNoDamageDuringPhaseBanner() {
        let st = Stage(name: "b", mode: .boss, durationSec: 60, bossHp: 300, bossMove: 0,
                       emitters: [Emitter(t: .ring, x: 0.5, y: 0.2, e: 60, i: 3, c: 2, v: 1)]).sanitized()
        var sim = Simulation(stage: st)
        // ボスの真下で撃ち続ける
        while sim.outcome == .playing && sim.phase == 1 { sim.step(.zero) }
        guard sim.outcome == .playing else { return XCTFail("段階2まで届かない") }
        let hp = sim.hp
        while sim.banner > 0 { sim.step(.zero) }
        XCTAssertEqual(sim.hp, hp, "名前の帯の間は減らない")
        for _ in 0..<60 { sim.step(.zero) }
        XCTAssertLessThan(sim.hp, hp, "帯のあとは減る")
    }

    // MARK: 発射台を増やす

    func testEmitterSlots() {
        XCTAssertEqual(Ownership().emitterLimit, 16)
        XCTAssertEqual(Ownership(owned: [.emitterSlots(1)]).emitterLimit, 24)
        XCTAssertEqual(Ownership(owned: [.emitterSlots(3)]).emitterLimit, 24)   // どれを買っても +8
        XCTAssertEqual(Ownership(owned: [.emitterSlots(1), .emitterSlots(2)]).emitterLimit, 32)
        XCTAssertEqual(Ownership(owned: [.emitterSlots(1), .emitterSlots(2), .emitterSlots(3)]).emitterLimit, 40)
        XCTAssertEqual(Ownership(owned: [.emitterPack]).emitterLimit, 40)
        XCTAssertEqual(Ownership(owned: [.lifetime]).emitterLimit, 40)
        XCTAssertEqual(Ownership().nextEmitterSlots, .emitterSlots(1))
        XCTAssertEqual(Ownership(owned: [.emitterSlots(1)]).nextEmitterSlots, .emitterSlots(2))
        XCTAssertNil(Ownership(owned: [.emitterPack]).nextEmitterSlots)
        XCTAssertFalse(Ownership(owned: [.emitterPack]).canBuy(.emitterSlots(1)))
        XCTAssertFalse(Ownership(owned: [.lifetime]).canBuy(.emitterPack))
        // +8個を1つでも買った人には、まとめ(+24個)は売らない・出さない
        XCTAssertTrue(Ownership().canBuy(.emitterPack))
        XCTAssertTrue(Ownership().showsEmitterPack)
        XCTAssertFalse(Ownership(owned: [.emitterSlots(1)]).canBuy(.emitterPack))
        XCTAssertFalse(Ownership(owned: [.emitterSlots(1)]).showsEmitterPack)
        XCTAssertFalse(Ownership(owned: [.emitterSlots(2), .emitterSlots(3)]).showsEmitterPack)
        XCTAssertTrue(Ownership(owned: [.emitterPack]).showsEmitterPack)   // 持っている表示で出す
        XCTAssertTrue(Ownership(owned: [.lifetime]).showsEmitterPack)
        XCTAssertFalse(Ownership(owned: [.emitterSlots(1), .emitterSlots(2)]).canBuy(.emitterPack))   // 残り +8 個なので、まとめではなく +8個を買う
        XCTAssertEqual(Product.emitterSlots(2).yen, 500)
        XCTAssertEqual(Product.emitterPack.yen, 1200)
        for p in [Product.emitterSlots(1), .emitterSlots(2), .emitterSlots(3), .emitterPack] {
            XCTAssertEqual(Product(id: p.id), p)
            XCTAssertTrue(Product.all.contains(p))
        }
        XCTAssertNil(Product(id: Product.idPrefix + "emitters.4"))
    }

    func testFortyEmittersSurviveSanitize() {
        let ems = (0..<45).map { Emitter(t: .ring, x: Double($0 % 10) / 10, y: 0.2, e: 20, c: 4) }
        let st = Stage(name: "m", mode: .survive, durationSec: 20, emitters: ems).sanitized()
        XCTAssertEqual(st.emitters.count, 40)
        var sim = Simulation(stage: st)
        for _ in 0..<600 { sim.step(.zero) }
        XCTAssertLessThanOrEqual(sim.bullets.count, DanmakuConfig.maxBullets)
    }

    // MARK: 保存

    func testNewFieldsRoundTrip() throws {
        let m = Emitter(t: .orbit, x: 0.5, y: 0.9, e: 20, c: 50, mv: 3, mr: 1, ma: 120, ow: 150, fo: 1)
        let d = try JSONDecoder().decode(Emitter.self, from: JSONEncoder().encode(m))
        XCTAssertEqual(d, m)
        let s = try JSONDecoder().decode(Emitter.self, from: JSONEncoder().encode(Emitter(t: .split, bk: 20)))
        XCTAssertEqual(s.bk, 20)
        let c = try JSONDecoder().decode(Emitter.self, from: JSONEncoder().encode(Emitter(t: .swirl, cv: 40)))
        XCTAssertEqual(c.cv, 40)
    }
}
