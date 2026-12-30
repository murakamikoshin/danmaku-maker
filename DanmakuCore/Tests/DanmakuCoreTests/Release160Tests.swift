import XCTest
@testable import DanmakuCore

/// 1.6.0: 要望の機能(撃つ・止める、下の端ではね返る、回復の弾、だんだん大きく・小さく、ボスが自機を追う、
/// 第1段階から覚醒、段階で弾を残す、体力 10 きざみ、ボス前の会話)と、弾幕パック4、四隅を弱めた生成
final class Release160Tests: XCTestCase {
    func testContentLevel() { XCTAssertGreaterThanOrEqual(DanmakuConfig.contentLevel, 14) }

    // MARK: 撃つ・止める

    func testBurstResume() {
        var m = Emitter(t: .ring, s: 1, e: 30)
        m.bn = 2; m.bo = 3
        XCTAssertNil(Emitter.burstResume(m, at: 0.5))     // 始まる前
        XCTAssertNil(Emitter.burstResume(m, at: 1))
        XCTAssertNil(Emitter.burstResume(m, at: 2.9))
        XCTAssertEqual(Emitter.burstResume(m, at: 3), 6)   // 1 + 2 秒で止まり、1 + 5 秒で撃ち始める
        XCTAssertEqual(Emitter.burstResume(m, at: 5.9), 6)
        XCTAssertNil(Emitter.burstResume(m, at: 6.5))
        m.bo = nil
        XCTAssertNil(Emitter.burstResume(m, at: 4))        // 片方だけなら、ふつうに撃つ
    }

    /// 撃ち始めの時刻ちょうどで、小数の誤差のために同じ時刻を返し続けて止まらなくなる不具合が、もう起きないこと
    func testBurstResumeAlwaysMovesForward() {
        for s in stride(from: 0.0, through: 3.0, by: 0.1) {
            for on in stride(from: 0.5, through: 3.0, by: 0.5) {
                for off in stride(from: 0.5, through: 3.0, by: 0.5) {
                    var m = Emitter(t: .ring, s: s, e: 60, i: 0.1)
                    m.bn = on; m.bo = off
                    var t = s
                    for _ in 0..<400 {
                        if let r = Emitter.burstResume(m, at: t) { XCTAssertGreaterThan(r, t); t = r } else { t += 0.1 }
                    }
                }
            }
        }
    }

    func testBurstFiresLess() {
        func count(_ m: Emitter) -> Int {
            var sim = Simulation(stage: Stage(name: "b", mode: .survive, durationSec: 20, emitters: [m], lifeMode: .hp, lifeCount: 12).sanitized())
            sim.invincible = true
            var shots = 0, last = 0
            while sim.outcome == .playing && sim.tick < 12 * 120 {
                sim.step(.zero)
                if sim.bullets.count > last { shots += 1 }
                last = sim.bullets.count
            }
            return shots
        }
        let plain = Emitter(t: .aim, x: 0.5, y: 0.2, s: 0, e: 20, i: 0.5, c: 1, v: 2, r: 0, k: 0)
        var burst = plain
        burst.bn = 1; burst.bo = 1
        XCTAssertLessThan(count(burst), count(plain))
    }

    // MARK: 回復の弾・大きさの変化

    func testHealRestoresLife() {
        var m = Emitter(t: .aim, x: 0.5, y: 0.2, s: 0, e: 20, i: 0.3, c: 1, v: 3, r: 0, k: 0)
        m.hl = 1
        XCTAssertTrue(Emitter.healPatternOK(.aim))
        let st = Stage(name: "h", mode: .survive, durationSec: 20, emitters: [m], lifeMode: .hp, lifeCount: 6).sanitized()
        XCTAssertEqual(st.emitters.first?.hl, 1)
        var sim = Simulation(stage: st)
        sim.lifeLeft = 2
        while sim.outcome == .playing && sim.tick < 8 * 120 { sim.step(.zero) }
        XCTAssertEqual(sim.outcome, .playing)        // 回復の弾は当たってもやられない
        XCTAssertGreaterThan(sim.healsTaken, 0)
        XCTAssertLessThanOrEqual(sim.lifeLeft, max(sim.lifeMax, 2))
        XCTAssertGreaterThan(sim.lifeLeft, 2)
    }

    func testHealNotForDragonOrBossMoves() {
        XCTAssertFalse(Emitter.healPatternOK(.dragonBreath))   // 竜王の大技には付けない
        XCTAssertFalse(Emitter.healPatternOK(.zoneRain))   // 予告の印を出すパターンは回復の弾にしない
    }

    func testGrowToZeroVanishes() {
        var b = Bullet(x: 0, y: 0, vx: 0, vy: 0, color: 0)
        b.scaleRate = -0.5; b.scaleTo = 0
        XCTAssertTrue(b.stepScale(dt: 1))
        XCTAssertEqual(b.scale, 0.5, accuracy: 1e-12)
        XCTAssertFalse(b.stepScale(dt: 1.5))
        var g = Bullet(x: 0, y: 0, vx: 0, vy: 0, color: 0)
        g.scaleRate = 1; g.scaleTo = 2
        _ = g.stepScale(dt: 5)
        XCTAssertEqual(g.scale, 2)
        XCTAssertEqual(g.scaleRate, 0)
    }

    func testGrowIsOnlyForBubbleOwners() {
        XCTAssertFalse(Ownership().hasGrowSize)
        XCTAssertTrue(Ownership(owned: [.pattern(.bubble)]).hasGrowSize)
        XCTAssertTrue(Ownership(owned: [.patternPack2]).hasGrowSize)
        XCTAssertFalse(Ownership(owned: [.patternPack3]).hasGrowSize)
    }

    // MARK: ボスが自機を追う・覚醒・弾を残す・体力

    func testBossChasesPlayer() {
        let st = Stage(name: "c", mode: .boss, durationSec: 60, bossHp: 900, bossMove: Simulation.chaseMove,
                       emitters: [Emitter(t: .ring, s: 0, e: 60, i: 5, c: 1, v: 1, r: 0, k: 0)], lifeMode: .hp, lifeCount: 12).sanitized()
        XCTAssertEqual(st.bossMove, Simulation.chaseMove)
        var sim = Simulation(stage: st)
        sim.invincible = true
        let x0 = sim.bossPosition.x
        // 自機を右へ動かし続けると、ボスも右へ寄る(140px まで)
        for _ in 0..<(6 * 120) { sim.step(Move(dx: 6, dy: 0)) }
        XCTAssertGreaterThan(sim.bossPosition.x, x0 + 60)
        XCTAssertLessThanOrEqual(sim.bossPosition.x, x0 + Simulation.bossChaseRange + 1e-6)
    }

    func testAwakenFromPhaseOne() {
        XCTAssertEqual(Wave.sanitizedAwaken(1, phases: 3), 1)
    }

    func testBossHpStepIsTen() {
        let st = Stage(name: "h", mode: .boss, durationSec: 60, bossHp: 437, emitters: [Emitter(t: .ring)]).sanitized()
        XCTAssertEqual(st.bossHp, 440)
    }

    func testKeepBulletsOnlyOnBossStages() {
        var a = Stage(name: "k", mode: .boss, durationSec: 60, bossHp: 400, emitters: [Emitter(t: .ring)])
        a.kb = true
        XCTAssertEqual(a.sanitized().kb, true)
        var b = Stage(name: "k", mode: .survive, durationSec: 20, emitters: [Emitter(t: .ring)])
        b.kb = true
        XCTAssertNil(b.sanitized().kb)
    }

    // MARK: 会話

    func testTalkSanitize() {
        let long = String(repeating: "あ", count: 80)
        let lines = TalkLine.sanitized([TalkLine(w: 0, n: " 魔王さま \n", x: "  よく来たな\n\n勇者よ\nここまでだ "),
                                        TalkLine(w: 1, n: "", x: "   "),
                                        TalkLine(w: 1, n: String(repeating: "名", count: 20), x: long)])
        XCTAssertEqual(lines?.count, 2)   // 空のせりふは捨てる
        XCTAssertEqual(lines?[0].n, "魔王さま")
        XCTAssertEqual(lines?[0].x.filter { $0 == "\n" }.count, 1)   // 改行は1つまで
        XCTAssertEqual(lines?[1].x.count, TalkLine.maxText)
        XCTAssertEqual(lines?[1].n?.count, TalkLine.maxName)
        var st = Stage(name: "t", mode: .boss, durationSec: 60, bossHp: 400, emitters: [Emitter(t: .ring)])
        st.talk = [TalkLine(w: 0, x: "やあ")]
        XCTAssertEqual(st.sanitized().talk?.count, 1)
        var sv = Stage(name: "t", mode: .survive, durationSec: 20, emitters: [Emitter(t: .ring)])
        sv.talk = [TalkLine(w: 0, x: "やあ")]
        XCTAssertNil(sv.sanitized().talk)   // 耐久には会話を付けない
    }

    func testLastWordsOnlyWhereTheBossCanBeDefeated() {
        // やられる直前のせりふ(dtalk): ボス戦と、連戦のボスの場面だけ。ダメージ勝負はボスを倒さないので付けない
        let line = [TalkLine(w: 0, n: "魔王", x: "ば、ばかな…")]
        var st = Stage(name: "d", mode: .boss, durationSec: 60, bossHp: 400, emitters: [Emitter(t: .ring)])
        st.dtalk = line
        XCTAssertEqual(st.sanitized().dtalk, line)
        var dmg = Stage(name: "d", mode: .damage, durationSec: 60, bossHp: 400, emitters: [Emitter(t: .ring)])
        dmg.dtalk = line
        dmg.talk = line
        XCTAssertNil(dmg.sanitized().dtalk)
        XCTAssertEqual(dmg.sanitized().talk, line)
        var w = Wave(kind: .boss, durationSec: 60, bossHp: 300, bossMove: 0, emitters: [Emitter(t: .ring)])
        w.dtalk = line
        XCTAssertEqual(w.sanitized().dtalk, line)
        var sw = Wave(kind: .survive, durationSec: 20, emitters: [Emitter(t: .ring)])
        sw.dtalk = line
        XCTAssertNil(sw.sanitized().dtalk)
        // 読み書きしても残る
        let back = try! JSONDecoder().decode(Stage.self, from: JSONEncoder().encode(st.sanitized()))
        XCTAssertEqual(back.dtalk, line)
    }

    func testStoredKeysKeepTalkForOtherPlayers() throws {
        // 世界のステージは storedKeys の項目だけを受け取って読む。会話・やられる直前のせりふ・段階で弾を残す設定が、遊ぶ人にも届くこと
        var st = Stage(name: "w", mode: .boss, durationSec: 60, bossHp: 400, emitters: [Emitter(t: .ring)])
        st.talk = [TalkLine(w: 0, n: "魔王", x: "よく来たな"), TalkLine(w: 1, x: "いくぞ")]
        st.dtalk = [TalkLine(w: 0, n: "魔王", x: "ば、ばかな…")]
        st.kb = true
        let clean = st.sanitized()
        let all = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(clean)) as? [String: Any])
        XCTAssertTrue(Set(all.keys).isSubset(of: Set(Stage.storedKeys)))
        let received = all.filter { Stage.storedKeys.contains($0.key) }
        let back = try JSONDecoder().decode(Stage.self, from: JSONSerialization.data(withJSONObject: received)).sanitized()
        XCTAssertEqual(back.talk, clean.talk)
        XCTAssertEqual(back.dtalk, clean.dtalk)
        XCTAssertEqual(back.kb, true)
    }

    func testStepOnACopyMatchesTheRealStep() {
        // やられる直前のせりふは、写しで1歩進めて「この1歩で倒すか」を見てから止める。写しと本物で結果が同じであること
        let st = Stage(name: "c", mode: .boss, durationSec: 60, bossHp: 100, bossMove: 0, emitters: [Emitter(t: .ring)]).sanitized()
        var sim = Simulation(stage: st)
        sim.invincible = true
        var checked = false
        while sim.outcome == .playing && sim.tick < 120 * 60 {
            var probe = sim
            probe.step(.zero)
            if probe.defeats > sim.defeats {
                sim.step(.zero)
                XCTAssertEqual(sim.defeats, probe.defeats)
                XCTAssertEqual(sim.tick, probe.tick)
                XCTAssertEqual(sim.outcome, probe.outcome)
                XCTAssertEqual(sim.bullets.count, probe.bullets.count)
                XCTAssertEqual(sim.player.x, probe.player.x)
                checked = true
                break
            }
            sim.step(.zero)
        }
        XCTAssertTrue(checked, "ボスを倒せなかった")
    }

    // MARK: 弾幕パック4

    func testPack4IsPaidAndAppendedAtTheEnd() {
        XCTAssertEqual(Pattern.pack4.count, 11)
        XCTAssertTrue(Pattern.pack4.allSatisfy { $0.isPaid && $0.isPack4 && !$0.isPack3 })
        // 並びの番号が種に入るので、必ずいちばん後ろに足している
        let all = Pattern.allCases
        XCTAssertEqual(Array(all.filter { !$0.isPack5 && $0.sheepMove == nil }.suffix(11)), Pattern.pack4)   // そのうしろは、1.7.0 のパック5と、1.8.0 の羊王の技だけ
        XCTAssertEqual(Array(all.dropLast(10).suffix(8)), Pattern.pack5)
        XCTAssertEqual(Product.patternPack4.yen, 600)
        XCTAssertEqual(Product.pattern(.zoneRain).yen, 300)
        XCTAssertEqual(Product.pattern(.pinball).yen, 100)
        XCTAssertEqual(Product.bossChase.yen, 100)
        XCTAssertEqual(Product.healShot.yen, 100)
        XCTAssertEqual(Product.bossTalk.yen, 500)
        XCTAssertEqual(Product.bossTalk.id, "com.koshin.danmakumaker.bosstalk")
        for p in [Product.patternPack4, .bossChase, .healShot, .bossTalk] { XCTAssertEqual(Product(id: p.id), p) }
        XCTAssertTrue(Ownership(owned: [.patternPack4]).has(.encircle))
        XCTAssertFalse(Ownership(owned: [.patternPack3]).has(.encircle))
    }

    func testBossTalkIsPaid() {
        // ボス前の会話は 500円。買った人と永久買い切りパックの人だけが、ステージ作りで足せる
        XCTAssertFalse(Ownership(owned: []).hasBossTalk)
        XCTAssertTrue(Ownership(owned: []).canBuy(.bossTalk))
        XCTAssertTrue(Ownership(owned: [.bossTalk]).hasBossTalk)
        XCTAssertFalse(Ownership(owned: [.bossTalk]).canBuy(.bossTalk))
        XCTAssertTrue(Ownership(owned: [.lifetime]).hasBossTalk)
        // ほかの追加機能を買っても、会話は付かない
        XCTAssertFalse(Ownership(owned: [.bossChase, .healShot, .patternPack4]).hasBossTalk)
        // やられる直前のせりふは別の商品(500円)。ボス前の会話を買っても付かない
        XCTAssertEqual(Product.bossLastWords.yen, 500)
        XCTAssertEqual(Product(id: "com.koshin.danmakumaker.bosslastwords"), .bossLastWords)
        XCTAssertFalse(Ownership(owned: [.bossTalk]).hasBossLastWords)
        XCTAssertTrue(Ownership(owned: [.bossLastWords]).hasBossLastWords)
        XCTAssertFalse(Ownership(owned: [.bossLastWords]).hasBossTalk)
        XCTAssertTrue(Ownership(owned: [.lifetime]).hasBossLastWords)
    }

    func testPack4NamesDoNotOverlap() {
        // 名前は既存のパターンと重ならない(内部名)
        let old = Set(Pattern.allCases.filter { !$0.isPack4 }.map(\.rawValue))
        XCTAssertTrue(Pattern.pack4.allSatisfy { !old.contains($0.rawValue) })
    }

    func testPack4EmitsAndMoves() {
        for p in Pattern.pack4 {
            let d = p.pack4Defaults!
            let m = Emitter(t: p, x: 0.5, y: 0.2, s: 0, e: 20, i: d.i, c: d.c, v: d.v, r: d.r, k: 0)
            var sim = Simulation(stage: Stage(name: "p", mode: .survive, durationSec: 20, emitters: [m], lifeMode: .hp, lifeCount: 12).sanitized())
            sim.invincible = true
            var most = 0
            while sim.outcome == .playing && sim.tick < 6 * 120 { sim.step(.zero); most = max(most, sim.bullets.count) }
            XCTAssertGreaterThan(most, 0, "\(p)")
        }
    }

    func testMarksNeverHit() {
        // 予告の印だけを、自機の上に置いても当たらない
        let m = Emitter(t: .encircle, x: 0.5, y: 0.2, s: 0, e: 20, i: 9, c: 1, v: 0.1, r: 0, k: 0)
        var sim = Simulation(stage: Stage(name: "m", mode: .survive, durationSec: 3, emitters: [m], lifeMode: .lives, lifeCount: 1).sanitized())
        var firstMarkTick: Int?
        while sim.outcome == .playing && sim.tick < 240 {
            sim.step(.zero)
            if firstMarkTick == nil && sim.bullets.contains(where: { $0.isMark }) { firstMarkTick = sim.tick }
        }
        XCTAssertNotNil(firstMarkTick)
        XCTAssertEqual(sim.outcome, .playing)
    }

    func testProximityBurstsNearPlayer() {
        var b = Bullet(x: 100, y: 100, vx: 0, vy: 60, color: 0, script: Bullet.proximityScript)
        b.u0 = 64
        XCTAssertEqual(b.advance(dt: 1.0 / 120, width: DanmakuConfig.width, playerX: 100, playerY: 300), .alive)
        XCTAssertEqual(b.advance(dt: 1.0 / 120, width: DanmakuConfig.width, playerX: 100, playerY: 140), .burst)
        XCTAssertEqual(b.fragments().count, 6)
    }

    func testPinballBouncesThreeTimes() {
        var b = Bullet(x: 5, y: 100, vx: -600, vy: 0, color: 0, script: Bullet.pinballScript)
        b.u0 = 3
        for _ in 0..<2000 { _ = b.advance(dt: 1.0 / 120, width: DanmakuConfig.width, playerX: 0, playerY: 0) }
        XCTAssertEqual(b.u0, 0)
        XCTAssertTrue(b.x < 0 || b.x > DanmakuConfig.width)   // 3回はね返ったら、外へ出ていく
    }

    // MARK: 四隅を弱めた生成(スワイプ・弾幕バトル)

    func testCornerIsWeakerInVersion2() {
        var found = false
        for s in 1..<300 {
            let seed = UInt32(s) &* 2_654_435_761
            let a = SwipeGenerator.stage(seed: seed, hard: 900).emitters
            let b = SwipeGenerator.stage(seed: seed, hard: 900, version: 2).emitters
            XCTAssertEqual(a.count, b.count)
            for (x, y) in zip(a, b) {
                if x.t == .corner { found = true; XCTAssertEqual(y.c, max(2, (x.c + 3) / 4)) } else { XCTAssertEqual(x, y) }
            }
        }
        XCTAssertTrue(found)
        XCTAssertEqual(SwipeGenerator.id(seed: 1, hard: 5, version: 2), "H00000001005")
        XCTAssertEqual(SwipeGenerator.parse(id: "H00000001005")?.version, 2)
        XCTAssertEqual(SwipeGenerator.parse(id: "G00000001005")?.version, 1)
    }
}
