import XCTest
@testable import DanmakuCore

/// 1.7.0 の要望の機能
final class Release170Tests: XCTestCase {
    private func run(_ st: Stage, seconds: Double, each: (Simulation) -> Void = { _ in }) -> Simulation {
        var sim = Simulation(stage: st)
        sim.invincible = true
        while sim.outcome == .playing && sim.t < seconds { sim.step(.zero); each(sim) }
        return sim
    }
    private func boss(_ ems: [Emitter], move: Int = 11) -> Stage {
        Stage(name: "t", mode: .boss, durationSec: 60, bossHp: 300, bossMove: move, emitters: ems, lifeMode: .hp, lifeCount: 20)
    }

    func testPhaseHomeMovesBossSmoothly() {
        // 自機の弾が当たらなくても段階が進むよう、時間で進むダメージ勝負で見る
        var st = boss([Emitter(t: .ring, i: 1, c: 8)]); st.mode = .damage; st.durationSec = 30; st.bossHp = nil
        st.hx = [0.5, 0.2, 0.8]; st.hy = [0.2, 0.3, 0.1]
        st = st.sanitized()
        XCTAssertEqual(st.hx, [0.5, 0.2, 0.8])
        var seen: [Int: Point] = [:]
        var last: Point?, jump = 0.0
        _ = run(st, seconds: 60) { s in
            let p = s.bossPosition
            if let l = last { jump = max(jump, abs(p.x - l.x) + abs(p.y - l.y)) }
            last = p; seen[s.phase] = p
        }
        XCTAssertEqual(seen[1]!.x, 180, accuracy: 0.01)
        XCTAssertEqual(seen[2]!.x, 72, accuracy: 0.01)
        XCTAssertEqual(seen[3]!.x, 288, accuracy: 0.01)
        XCTAssertLessThan(jump, 5, "段階が変わっても、瞬間移動しない")
    }

    func testPhaseHomeSameAsBaseIsDropped() {
        var st = boss([Emitter(t: .ring)]); st.bossX = 0.3; st.hx = [0.3, 0.3, 0.3]; st.hy = [0.2, 0.2, 0.2]
        XCTAssertNil(st.sanitized().hx)
        st.hx = [0.3, 0.6]; st.hy = [0.2, 0.2]
        XCTAssertEqual(st.sanitized().hx, [0.3, 0.6, 0.6], "足りない段階は、最後の値で埋める")
        st.mode = .survive; st.durationSec = 20
        XCTAssertNil(st.sanitized().hx)
    }

    func testBossStartDelaysEachPhase() {
        var first: [Int: Double] = [:], phaseAt: [Int: Double] = [:]
        _ = run(boss([Emitter(t: .ring, i: 0.5, c: 8, bs: 2)]).sanitized(), seconds: 60) { s in
            if s.waveT >= 0, phaseAt[s.phase] == nil { phaseAt[s.phase] = s.waveT }
            if !s.bullets.isEmpty, first[s.phase] == nil { first[s.phase] = s.waveT }
        }
        XCTAssertEqual(first[1]!, 2, accuracy: 0.02)
        XCTAssertEqual(first[2]! - phaseAt[2]!, 2 + Simulation.phaseBannerSeconds, accuracy: 0.03)
        XCTAssertNil(Stage(name: "s", mode: .survive, durationSec: 20, emitters: [Emitter(t: .ring, e: 20, bs: 2)]).sanitized().emitters[0].bs)
    }

    func testSweepRotates() {
        var rng = Mulberry32(seed: 1), up: [Bullet] = [], down: [Bullet] = []
        Emit.emit(Emitter(t: .sweep, c: 1, r: 60, a: 180), shot: 0, cx: 180, cy: 300, px: 0, py: 0, rng: &rng, into: &up)
        Emit.emit(Emitter(t: .sweep, c: 1, r: 60), shot: 0, cx: 180, cy: 300, px: 0, py: 0, rng: &rng, into: &down)
        XCTAssertLessThan(up[0].vy, 0); XCTAssertGreaterThan(down[0].vy, 0)
        XCTAssertEqual(Stage(name: "s", mode: .survive, durationSec: 20, emitters: [Emitter(t: .sweep, e: 20, a: 90)]).sanitized().emitters[0].a, 90)
    }

    func testCeilBounce() {
        func minY(_ ub: Int?) -> Double {
            var m = 1000.0
            _ = run(Stage(name: "s", mode: .survive, durationSec: 10, emitters: [Emitter(t: .bounceRing, x: 0.5, y: 0.2, e: 0.5, i: 1, c: 12, v: 3, ub: ub)]).sanitized(), seconds: 6) { s in
                for b in s.bullets { m = min(m, b.y) }
            }
            return m
        }
        XCTAssertLessThan(minY(nil), -3)
        XCTAssertGreaterThanOrEqual(minY(1), 0)
        XCTAssertNil(Emitter(t: .ring, ub: 1).ub, "はね返らないパターンには付かない")
    }

    func testBeamWidth() {
        func hits(_ bw: Int?) -> Bool {
            var rng = Mulberry32(seed: 1), aim = Mulberry32(seed: 2), out: [Bullet] = []
            Simulation.emitAimed(Emitter(t: .chargeBeam, c: 1, bw: bw), shot: 0, cx: 180, cy: 50, px: 180, py: 400, aimRng: &aim, rng: &rng, into: &out)
            out[0].age = 1.2
            return out[0].beamHits(180 + 20, 300)
        }
        XCTAssertFalse(hits(nil)); XCTAssertTrue(hits(300)); XCTAssertFalse(hits(30))
        XCTAssertNil(Emitter(t: .ring, bw: 200).bw)
    }

    func testRiderFiresFromFlyingBullets() {
        let st = Stage(name: "s", mode: .survive, durationSec: 20, emitters: [
            Emitter(t: .aim, x: 0.5, y: 0.1, e: 20, i: 10, c: 1, v: 1, r: 0), Emitter(t: .ring, x: 0, y: 0, e: 20, i: 1, c: 6, v: 1, k: 2, cr: 1)]).sanitized()
        XCTAssertEqual(st.emitters[1].cr, 1)
        var firstY: Double?
        let sim = run(st, seconds: 3.5) { s in if firstY == nil, let b = s.bullets.first(where: { $0.color == 2 }) { firstY = b.y } }
        XCTAssertEqual(sim.bullets.filter { $0.color == 2 }.count, 18, "1秒ごとに6発が、3回")
        XCTAssertEqual(firstY!, 54 + 60, accuracy: 3, "1秒飛んだ弾の場所から出る")
        XCTAssertFalse(Simulation.hasMook(st.emitters[1], boss: false))
    }

    func testRiderRulesAndRemoval() {
        func crs(_ l: [Emitter]) -> [Int?] { Stage(name: "s", mode: .survive, durationSec: 20, emitters: l).sanitized().emitters.map(\.cr) }
        XCTAssertEqual(crs([Emitter(t: .ring, cr: 1), Emitter(t: .ring)]), [nil, nil], "自分には載れない")
        XCTAssertEqual(crs([Emitter(t: .ring), Emitter(t: .ring, cr: 1), Emitter(t: .ring, cr: 2)]), [nil, 1, nil], "載っている発射台には載れない")
        XCTAssertEqual(crs([Emitter(t: .chargeBeam), Emitter(t: .ring, cr: 1)]), [nil, nil], "光線には載れない")
        XCTAssertEqual(crs([Emitter(t: .ring), Emitter(t: .rain, cr: 1)]), [nil, nil])
        XCTAssertEqual(crs([Emitter(t: .ring), Emitter(t: .ring, cr: 9)]), [nil, nil])
        let after = Emitter.ridersAfterRemoving([Emitter(t: .ring), Emitter(t: .ring, cr: 3), Emitter(t: .ring, cr: 1)], removed: 0)
        XCTAssertEqual(after.map(\.cr), [nil, 2, nil])
    }

    /// 載せる弾がどれだけ多くても、弾の上限を超えず、計算も重くなりすぎない
    func testManyCarriersStayWithinLimits() {
        var ems = [Emitter(t: .ring, x: 0.5, y: 0.5, e: 20, i: 0.2, c: 72, v: 0.3)]
        for _ in 0..<10 { ems.append(Emitter(t: .ring, e: 20, i: 0.05, c: 72, v: 1, cr: 1)) }
        let start = Date()
        var most = 0
        _ = run(Stage(name: "s", mode: .survive, durationSec: 10, emitters: ems).sanitized(), seconds: 8) { s in most = max(most, s.bullets.count) }
        XCTAssertLessThanOrEqual(most, DanmakuConfig.maxBullets)
        XCTAssertLessThan(Date().timeIntervalSince(start), 60)
    }

    func testEffectsDoNotChangeTheGame() {
        let plain = [Emitter(t: .split, e: 20, i: 0.6, c: 5, v: 2, r: 60)]
        var fancy = plain; fancy[0].fx = 45
        func result(_ l: [Emitter]) -> Simulation.Result { Simulation.run(stage: Stage(name: "s", mode: .survive, durationSec: 10, emitters: l, lifeMode: .hp, lifeCount: 20).sanitized(), moves: []) }
        XCTAssertEqual(result(plain), result(fancy))
        XCTAssertEqual(BulletFx.sanitized(6), 4); XCTAssertNil(BulletFx.sanitized(0)); XCTAssertNil(BulletFx.sanitized(64))
        XCTAssertEqual(BulletFx.longTail.tailSeconds(bullets: 900), 0)
        for m in EnemyMotion.allCases { let p = m.pose(at: 12.3); XCTAssertLessThan(abs(p.dx) + abs(p.dy), 10) }
    }

    func testLocksAndMemoStayInDraftsOnly() throws {
        var m = Emitter(t: .ring); m.lk = ["speed"]; m.nm = "a"
        let back = try JSONDecoder().decode(Emitter.self, from: JSONEncoder().encode(m))
        XCTAssertEqual(back.lk, ["speed"])
        XCTAssertNil(Stage(name: "s", mode: .survive, durationSec: 20, emitters: [m]).sanitized().emitters[0].lk)
    }

    func testRoundTripAndOwnership() throws {
        var st = boss([Emitter(t: .bounce, a: 10, bs: 3, ub: 1, fx: 9), Emitter(t: .wideBeam, bw: 200, cr: 1)], move: 1)
        st.hx = [0.2, 0.4, 0.6]; st.hy = [0.1, 0.2, 0.3]; st.bmo = 3; st.mooks = 1; st.mmo = 2
        st = st.sanitized()
        XCTAssertEqual(try JSONDecoder().decode(Stage.self, from: JSONEncoder().encode(st)), st)
        XCTAssertEqual(st.emitters[1].cr, 1)
        XCTAssertTrue(Set(["hx", "hy", "bmo", "mmo"]).isSubset(of: Set(Stage.storedKeys)))
        let none = Ownership(), life = Ownership(owned: [.lifetime])
        XCTAssertFalse(none.has(DanmakuCore.Pattern.needleRing) || none.hasBulletFx || none.hasCarrier || none.hasImageMotion)
        XCTAssertTrue(life.has(DanmakuCore.Pattern.needleRing) && life.hasBulletFx && life.hasCarrier && life.hasImageMotion)
        XCTAssertFalse(Ownership(owned: [.imageMotion]).hasImageMotion, "じぶんの画像を持っていないと使えない")
        XCTAssertNil(Product(id: Product.idPrefix + "pattern.needleRing"), "パック5は、1つずつは売らない")
    }

    /// 「被弾すると弾幕の軌道が変わる」という報告(2026-12-17)の確かめ: ボスが撃っている間に被弾しても、しなくても、
    /// 残っている弾の数・位置・向きは、全部のパターンで同じ
    func testBeingHitDoesNotChangeTrajectories() {
        var hitsSeen = 0
        for p in DanmakuCore.Pattern.allCases where p.dragonMove == nil && p != .custom {
            var ems = [Emitter(t: p, i: 0.5, c: 10, v: 2.2, r: 20), Emitter(t: .aim, i: 0.7, c: 5, v: 3, r: 30)]
            ems[0].fo = p == .orbit ? 1 : nil
            var st = Stage(name: "h", mode: .damage, durationSec: 30, bossMove: 2, emitters: ems, lifeMode: .lives, lifeCount: 5)
            if let c = p.bossCharacter { st.bossLook = c.rawValue }
            st.kb = true
            st = st.sanitized()
            var a = Simulation(stage: st), b = Simulation(stage: st)
            b.invincible = true
            while a.outcome == .playing && a.t < 14 {
                a.step(.zero); b.step(.zero)
                guard a.outcome == .playing else { break }
                // 光線・爆風は当たると「もう当たらない」印が付くだけなので、位置と向きを比べる
                let same = a.bullets.count == b.bullets.count && zip(a.bullets, b.bullets).allSatisfy { $0.x == $1.x && $0.y == $1.y && $0.vx == $1.vx && $0.vy == $1.vy }
                XCTAssertTrue(same, "\(p.rawValue) t=\(a.t)")
                if !same { break }
            }
            hitsSeen += a.lifeMax - a.lifeLeft
        }
        XCTAssertGreaterThan(hitsSeen, 100)
    }
}

/// 光線のパターンの表は、アプリとサーバーの2か所にある。どちらかだけに足すと、投稿が拒否される
final class ServerTableTests: XCTestCase {
    func testBeamPatternsMatchTheServer() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let src = try String(contentsOf: root.appendingPathComponent("firebase/functions/src/validate.ts"), encoding: .utf8)
        let line = try XCTUnwrap(src.split(separator: "\n").first { $0.contains("export const BEAM_PATTERNS") })
        let server = Set(line.split(separator: "\"").enumerated().filter { $0.offset % 2 == 1 }.map { String($0.element) })
        XCTAssertEqual(server, Set(Emitter.beamPatterns.map(\.rawValue)))
    }
}

/// 弾の演出(見た目だけ)の計算
final class BulletFxTests: XCTestCase {
    /// 瞬間移動・端から端への移動で、尾が画面を横切らない
    func testTeleportDoesNotStretchTheTail() {
        for t in Pattern.allCases where t.dragonMove == nil && t != .custom && !Emitter.beamPatterns.contains(t) {
            var m = Emitter(t: t, x: 0.5, y: 0.3, e: 12, i: 1, c: 6, v: 2, r: 20, k: 0)
            m.fx = BulletFx([.longTail]).rawValue
            var sim = Simulation(stage: Stage(name: "t", mode: .survive, durationSec: 15, emitters: [m], lifeMode: .hp, lifeCount: 15), seed: 3)
            for _ in 0..<(12 * 120) {
                sim.step(.zero)
                for b in sim.bullets where b.fx != 0 {
                    XCTAssertLessThan((b.fxVX * b.fxVX + b.fxVY * b.fxVY).squareRoot() * 0.22, 460, "\(t)")
                }
            }
        }
    }
}
