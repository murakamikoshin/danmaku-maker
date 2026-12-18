import XCTest
@testable import DanmakuCore

/// 1.5.4 の要望: 逆再生(rv)・発射台の動き(mv・mw・mt)・1 より遅い弾・発射台の動きの課金
final class Release154Tests: XCTestCase {
    private let W = DanmakuConfig.width, H = DanmakuConfig.height

    // MARK: データ

    func testContentLevel() {
        XCTAssertGreaterThanOrEqual(DanmakuConfig.contentLevel, 12)   // いまの値は Release156Tests
    }

    func testRoundTripAndSanitize() throws {
        var m = Emitter(t: .ring, x: 0.3, y: 0.2, v: 0.1)
        m.rv = 1; m.mv = EmitterMove.eight.rawValue; m.mw = 90; m.mt = 2.5
        let st = Stage(name: "r", mode: .survive, durationSec: 20, emitters: [m]).sanitized()
        let back = try JSONDecoder().decode(Stage.self, from: JSONEncoder().encode(st))
        XCTAssertEqual(back.emitters[0].rv, 1)
        XCTAssertEqual(back.emitters[0].mv, 4)
        XCTAssertEqual(back.emitters[0].mw, 90)
        XCTAssertEqual(back.emitters[0].mt, 2.5)
        XCTAssertEqual(back.emitters[0].v, 0.1, "0.1 まで遅くできる")

        // 標準の幅・秒数は保存しない。動きのない発射台は、幅・秒数も持たない
        var d = Emitter(t: .ring); d.mv = 1; d.mw = 60; d.mt = 4
        let json = String(data: try JSONEncoder().encode(Stage(name: "d", mode: .survive, durationSec: 20, emitters: [d]).sanitized()), encoding: .utf8)!
        XCTAssertTrue(json.contains("\"mv\":1"))
        XCTAssertFalse(json.contains("\"mw\"")); XCTAssertFalse(json.contains("\"mt\""))
        XCTAssertNil(Emitter(t: .ring, mw: 100).mw)

        // 範囲の外は収める(幅 10〜150 の 10 刻み、秒数 1〜10 の 0.5 刻み、速さ 0.1〜5)
        XCTAssertEqual(Emitter.sanitizedMoveWidth(155), 150)
        XCTAssertEqual(Emitter.sanitizedMoveWidth(3), 10)
        XCTAssertEqual(Emitter.sanitizedMovePeriod(0.2), 1)
        XCTAssertEqual(Emitter.sanitizedMovePeriod(2.7), 2.5)
        let slow = Stage(name: "s", mode: .survive, durationSec: 20, emitters: [Emitter(t: .ring, v: 0.01)]).sanitized()
        XCTAssertEqual(slow.emitters[0].v, 0.1)
        XCTAssertNil(EmitterMove.sanitized(8))   // 7 は 1.6.3 の螺旋
    }

    func testMoveOnlyWhereThePositionIsUsed() {
        // 位置を使わないパターン(雨など)・竜王の大技は動かせない。竜王の大技は逆再生もしない
        XCTAssertNil(Emitter(t: .rain, mv: 1).mv)
        XCTAssertNil(Emitter(t: .dragonBreath, rv: 1, mv: 1).mv)
        XCTAssertNil(Emitter(t: .dragonBreath, rv: 1).rv)
        XCTAssertEqual(Emitter(t: .rain, rv: 1).rv, 1, "雨も逆再生できる")
        // ボス戦は「決めた場所」から撃つ発射台だけ
        var atBoss = Emitter(t: .ring, mv: 1)
        var atPoint = Emitter(t: .ring, mv: 1); atPoint.p = 1
        let st = Stage(name: "b", mode: .boss, durationSec: 60, bossHp: 300, bossMove: 1, emitters: [atBoss, atPoint]).sanitized()
        XCTAssertNil(st.emitters[0].mv)
        XCTAssertEqual(st.emitters[1].mv, 1)
        atBoss.p = 0
        var w = Wave(kind: .boss, durationSec: 60, bossHp: 200, bossMove: 0, emitters: [atBoss, atPoint])
        w = w.sanitized()
        XCTAssertNil(w.emitters[0].mv)
        XCTAssertEqual(w.emitters[1].mv, 1)
    }

    // MARK: 逆再生

    func testReversedBulletsComeBackToTheEmitter() {
        var m = Emitter(t: .ring, x: 0.5, y: 0.3, c: 12, v: 2)
        m.rv = 1
        var rng = Mulberry32(seed: 1), aim = Mulberry32(seed: 2), out: [Bullet] = []
        let cx = 0.5 * W, cy = 0.3 * H
        Simulation.emitAimed(m, shot: 0, cx: cx, cy: cy, px: cx, py: H * 0.85, aimRng: &aim, rng: &rng, into: &out)
        XCTAssertEqual(out.count, 12)
        for var b in out {
            // 画面の端から出て、発射台へ向かう
            let onEdge = abs(b.x) < 1e-6 || abs(b.x - W) < 1e-6 || abs(b.y) < 1e-6 || abs(b.y - H) < 1e-6
            XCTAssertTrue(onEdge, "端から出る: \(b.x), \(b.y)")
            XCTAssertGreaterThan(b.revLeft, 0)
            XCTAssertLessThan((b.x - cx) * b.vx + (b.y - cy) * b.vy, 0, "発射台のほうへ進む")
            // 戻り着いたら消える。消える直前は、発射台のすぐそば
            var last = (x: b.x, y: b.y), steps = 0
            while b.advance(dt: DanmakuConfig.step, width: W, playerX: 0, playerY: 0) == .alive {
                last = (b.x, b.y); steps += 1
                XCTAssertLessThan(steps, 120 * 10)
            }
            XCTAssertLessThan(hypot(last.x - cx, last.y - cy), 2 * 120 * DanmakuConfig.step + 1)
        }
    }

    func testReverseLeavesLasersAndBlastsAlone() {
        for t in Emitter.beamPatterns where t.bossCharacter == nil {
            var m = Emitter(t: t, x: 0.5, y: 0.2, s: 0, e: 60, i: 0.5, c: 8, v: 2, r: 0, k: 1); m.rv = 1
            var rng = Mulberry32(seed: 1), aim = Mulberry32(seed: 2), out: [Bullet] = []
            for shot in 0..<6 {
                Simulation.emitAimed(m, shot: shot, cx: 180, cy: 100, px: 180, py: 460, aimRng: &aim, rng: &rng, into: &out)
            }
            for b in out where b.isBeam || b.isBlast || b.isMine { XCTAssertEqual(b.revLeft, 0, "\(t)") }
        }
    }

    func testCustomPathIsWalkedBackwards() {
        var m = Emitter(t: .custom, x: 0.5, y: 0.3, c: 1, v: 2, path: [0, 0, 0, 30, 0, 60, 0, 90])
        m.rv = 1
        var rng = Mulberry32(seed: 1), aim = Mulberry32(seed: 2), out: [Bullet] = []
        Simulation.emitAimed(m, shot: 0, cx: 100, cy: 100, px: 100, py: 400, aimRng: &aim, rng: &rng, into: &out)
        XCTAssertEqual(out.count, 1)
        var b = out[0]
        XCTAssertEqual(b.revLeft, 0.3, accuracy: 1e-9, "3 区間 × 0.1 秒")
        XCTAssertEqual(hypot(b.x - 100, b.y - 100), 90, accuracy: 1e-6, "最後の点から始まる")
        while b.advance(dt: DanmakuConfig.step, width: W, playerX: 0, playerY: 0) == .alive {}
        XCTAssertEqual(hypot(b.x - 100, b.y - 100), 0, accuracy: 3.1, "発射位置に戻って消える")
        XCTAssertEqual(PathData.reversed([1, 2, 3, 4, 5, 6]), [5, 6, 3, 4, 1, 2])
    }

    // MARK: 発射台の動き

    func testMoveOffsets() {
        for mv in EmitterMove.allCases where mv != .chase {
            var m = Emitter(t: .ring); m.mv = mv.rawValue
            let o = Emitter.moveOffset(m, t: 0)
            XCTAssertEqual(o.dx, 0, accuracy: 1e-9, "\(mv) は決めた場所から始まる")
            XCTAssertEqual(o.dy, 0, accuracy: 1e-9, "\(mv)")
            // 螺旋(1.6.3)は、4周かけて広がって戻る
            let back = Emitter.moveOffset(m, t: m.movePeriod * (mv == .spiral ? 4 : 1))
            XCTAssertEqual(back.dx, 0, accuracy: 1e-6, "\(mv) は1周で戻る")
            XCTAssertEqual(back.dy, 0, accuracy: 1e-6, "\(mv)")
        }
        var sway = Emitter(t: .ring); sway.mv = 1; sway.mw = 80; sway.mt = 2
        XCTAssertEqual(Emitter.moveOffset(sway, t: 0.5).dx, 80, accuracy: 1e-9)
        var zig = Emitter(t: .ring); zig.mv = 5; zig.mw = 100; zig.mt = 4
        XCTAssertEqual(Emitter.moveOffset(zig, t: 1).dx, 100, accuracy: 1e-9)
        XCTAssertEqual(Emitter.moveOffset(zig, t: 2).dx, 0, accuracy: 1e-9)
        XCTAssertEqual(Emitter.moveOffset(zig, t: 3).dx, -100, accuracy: 1e-9)
        // 画面の外には出ない
        var edge = Emitter(t: .ring, x: 0.95); edge.mv = 1; edge.mw = 150
        XCTAssertEqual(edge.movedPoint(t: 1).x, W)
    }

    func testMovingEmitterFiresFromWhereItIsAndMooksFollow() {
        var m = Emitter(t: .ring, x: 0.5, y: 0.2, s: 0, e: 30, i: 0.25, c: 1, v: 2)
        m.mv = 1; m.mw = 100; m.mt = 4
        var st = Stage(name: "m", mode: .survive, durationSec: 20, emitters: [m], mooks: 1)
        st.mooksBreakable = true
        var sim = Simulation(stage: st.sanitized())
        sim.invincible = true
        while sim.waveT < 1.0 { sim.step(.zero) }
        let p = sim.emitterPoint(0)
        XCTAssertEqual(p.x, 0.5 * W + 100 * sin(2 * Double.pi * sim.waveT / 4), accuracy: 1e-9)
        XCTAssertGreaterThan(p.x, 0.5 * W + 90)
    }

    func testChaseFollowsThePlayerWithinItsRange() {
        var m = Emitter(t: .aim, x: 0.5, y: 0.2, s: 0, e: 30, i: 1, c: 1, v: 2)
        m.mv = EmitterMove.chase.rawValue; m.mw = 50; m.mt = 2
        var sim = Simulation(stage: Stage(name: "c", mode: .survive, durationSec: 20, emitters: [m]).sanitized())
        sim.invincible = true
        // 自機を右へ寄せる。追う速さは 4 × 50 / 2 = 100 px/秒 なので、0.5 秒では 50px に届く(幅で止まる)
        for _ in 0..<(120 * 3) { sim.step(Move(dx: 8, dy: 0)) }
        XCTAssertEqual(sim.emitterPoint(0).x, 0.5 * W + 50, accuracy: 1e-6, "幅より先へは行かない")
        for _ in 0..<(120 * 3) { sim.step(Move(dx: -8, dy: 0)) }
        XCTAssertEqual(sim.emitterPoint(0).x, 0.5 * W - 50, accuracy: 1e-6)
    }

    // MARK: 課金

    func testMoveProducts() {
        for mv in EmitterMove.paid {
            XCTAssertEqual(Product(id: Product.move(mv).id), .move(mv))
            XCTAssertTrue(Product.move(mv).id.hasPrefix("com.koshin.danmakumaker.move."))
        }
        XCTAssertEqual(Product(id: "com.koshin.danmakumaker.movepack"), .movePack)
        XCTAssertNil(Product(id: "com.koshin.danmakumaker.move.sway"), "無料の動きは商品にしない")
        XCTAssertEqual(EmitterMove.paid, [.circle, .eight, .zigzag, .chase])

        let none = Ownership()
        XCTAssertTrue(none.has(.sway)); XCTAssertTrue(none.has(.bob))
        XCTAssertFalse(none.has(.circle))
        XCTAssertTrue(none.canBuy(.movePack))
        let one = Ownership(owned: [.move(.eight)])
        XCTAssertTrue(one.has(.eight)); XCTAssertFalse(one.has(.chase))
        let pack = Ownership(owned: [.movePack])
        XCTAssertTrue(EmitterMove.allCases.allSatisfy { pack.has($0) })
        XCTAssertFalse(pack.canBuy(.move(.zigzag)))
        let life = Ownership(owned: [.lifetime])
        XCTAssertTrue(EmitterMove.allCases.allSatisfy { life.has($0) })
        XCTAssertTrue(Product.all.contains(.movePack))
        XCTAssertEqual(Product.move(.circle).yen, 100)
        XCTAssertEqual(Product.movePack.yen, 300)
    }

    // MARK: おすすめ(世界のステージ一覧)

    func testRecommendPlayerLang() {
        XCTAssertEqual(WorldRecommend.playerLang("ja-JP"), "ja")
        XCTAssertEqual(WorldRecommend.playerLang("zh-Hant-TW"), "zh")
        XCTAssertEqual(WorldRecommend.playerLang("pt-BR"), "pt")
        XCTAssertEqual(WorldRecommend.playerLang("it"), "it")
        XCTAssertEqual(WorldRecommend.playerLang(nil), "en")
        XCTAssertEqual(WorldRecommend.playerLang(""), "en")
        XCTAssertEqual(WorldRecommend.playerLang("x"), "en")
    }

    func testRecommendTiers() {
        // 対応している言語: 同じ言語 → それ以外
        XCTAssertEqual(WorldRecommend.tiers(for: "ja"), [.same("ja"), .others(["ja"])])
        XCTAssertEqual(WorldRecommend.tiers(for: "en"), [.same("en"), .others(["en"])])
        // 対応していない言語: 同じ言語 → 英語 → それ以外(最後のまとまりで、残りの全部が出る)
        XCTAssertEqual(WorldRecommend.tiers(for: "it"), [.same("it"), .same("en"), .others(["it", "en"])])
        for l in WorldRecommend.supported { XCTAssertEqual(WorldRecommend.tiers(for: l).count, 2) }
    }
}
