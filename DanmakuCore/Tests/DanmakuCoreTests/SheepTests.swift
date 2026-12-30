import XCTest
@testable import DanmakuCore

/// 羊王(1.8.0。2027 年・未年のお正月の期間限定)の技
final class SheepTests: XCTestCase {
    private func stage(_ moves: [DanmakuCore.Pattern], forms: [Int]? = nil, lives: Int = 3, i: Double = 1, mode: DanmakuCore.Mode = .boss) -> Stage {
        var s = Stage(name: "sheep", mode: mode, durationSec: 120, bossHp: 99_999,
                      emitters: moves.map { Emitter(t: $0, x: 0.5, y: 0.2, s: 0, e: 120, i: i, c: 1, v: 1, r: 0, k: 0) },
                      lifeMode: .lives, lifeCount: lives, bossLook: BossCharacter.sheep.rawValue)
        s.forms = forms
        return s.sanitized()
    }

    /// 技が始まって、終わるまで(休みに入るまで)進める
    @discardableResult
    private func runMove(_ p: DanmakuCore.Pattern, lv: Int, invincible: Bool = true, steps: Int = 120 * 60, input: (Simulation) -> Move = { _ in .zero },
                         each: (inout Simulation) -> Void = { _ in }) -> (sim: Simulation, maxBullets: Int, finished: Bool, frames: Int) {
        var sim = Simulation(stage: stage([p], forms: [lv, lv, lv]))
        sim.invincible = invincible
        // 自機の弾がボスに当たって段階が進むと、技が途中で止まる。当たらない端から始める
        sim.player = Point(x: 24, y: 470)
        var maxB = 0, started = false, finished = false, f0 = 0
        for _ in 0..<steps {
            sim.step(input(sim))
            each(&sim)
            if sim.outcome != .playing { break }
            if sim.dragon.stage == .attack && !started { started = true; f0 = sim.dragon.frame }
            maxB = max(maxB, sim.bullets.count)
            if started && sim.dragon.stage == .rest { finished = true; break }
        }
        return (sim, maxB, finished, sim.dragon.frame - f0)
    }

    func testPatternsAreLastInTheList() {
        // 技の並び順の番号は、ステージのシードの計算に入っている。羊王の技は、いちばん後ろの 10 個
        let all = DanmakuCore.Pattern.allCases
        XCTAssertEqual(Array(all.suffix(10)), DanmakuCore.Pattern.sheep)
        XCTAssertEqual(all[all.count - 11], .fanBeam, "その前は、弾幕パック5の最後")
        XCTAssertEqual(DanmakuCore.Pattern.moves(of: .sheep), DanmakuCore.Pattern.sheep)
        for (i, p) in DanmakuCore.Pattern.sheep.enumerated() {
            XCTAssertEqual(p.sheepMove?.rawValue, i)
            XCTAssertEqual(p.bossCharacter, .sheep)
            XCTAssertTrue(p.isGiantMove)
            XCTAssertNil(p.dragonMove)
        }
        XCTAssertEqual(SheepMove.allCases.count, 10)
    }

    func testBulletLooksAreAppended() {
        XCTAssertEqual(BulletLook.Kind.star.rawValue, 35, "既存の番号は変えない")
        XCTAssertEqual(BulletLook.Kind.lamb.rawValue, 36)
        XCTAssertEqual(BulletLook.Kind.fleece.rawValue, 49)
        XCTAssertEqual(BulletLook.Kind.allCases.count, BulletLook.bodyRadius.count)
    }

    func testBossBasics() {
        let b = BossCharacter.sheep
        XCTAssertEqual(b.rawValue, 15)
        XCTAssertEqual(b.productKey, "sheep")
        XCTAssertFalse(b.ticketEligible, "課金専用(チケットでは手に入らない)")
        XCTAssertTrue(b.purchasable, "期間に関係なく true(永久買い切りパックの人が使える)")
        XCTAssertEqual(b.season, .newyear)
        XCTAssertEqual(SaleSeason.newyear.configKey, "newyear_boss_on_sale")
        XCTAssertFalse(b.onShelf([]))
        XCTAssertFalse(b.onShelf([.xmas]))
        XCTAssertTrue(b.onShelf([.newyear]))
        XCTAssertTrue(b.isGiant)
        XCTAssertEqual(BossCharacter.maxLook, 15)
    }

    /// 売り方: ¥800 の課金専用。買った人・永久買い切りパックの人は、期間が終わっても使える。お正月には「全部入り」の商品が無い
    func testProductAndOwnership() {
        let sheep = BossCharacter.sheep
        let id = Product.idPrefix + "boss.sheep"
        XCTAssertEqual(Product(id: id), .boss(.sheep))
        XCTAssertEqual(Product.boss(.sheep).yen, 800)
        XCTAssertTrue(Product.all.contains(.boss(.sheep)), "期間外でも、商品の一覧(復元・価格の取得)に残す")
        XCTAssertTrue(Ownership(productIDs: [id]).has(sheep))
        XCTAssertTrue(Ownership(owned: [.lifetime]).has(sheep))
        XCTAssertFalse(Ownership(owned: [.lifetime]).canBuy(.boss(sheep)))
        XCTAssertFalse(Ownership().has(sheep))
        XCTAssertFalse(Ownership(owned: [.boss(.santa), .seasonPack(.xmas)]).has(sheep), "クリスマスの全部入りでは手に入らない")
        XCTAssertFalse(sheep.inviteLimited)
        XCTAssertEqual(sheep.ticketCost, 1)
        // 全部入りの商品は、クリスマスだけ
        XCTAssertTrue(SaleSeason.xmas.hasPack)
        XCTAssertFalse(SaleSeason.newyear.hasPack)
        XCTAssertFalse(Product.all.contains(.seasonPack(.newyear)))
        XCTAssertNil(Product(id: Product.idPrefix + "pack.newyear"))
        XCTAssertFalse(Ownership().canBuy(.seasonPack(.newyear)), "無い商品の買うボタンは出さない")
        XCTAssertTrue(Ownership().canBuy(.seasonPack(.xmas)))
        // 羊王のステージは、保存しても姿と技が残る
        let st = stage(DanmakuCore.Pattern.sheep, forms: [0, 1, 3])
        XCTAssertEqual(st.bossLook, 15)
        XCTAssertEqual(st.emitters.map(\.t), DanmakuCore.Pattern.sheep)
        XCTAssertNil(st.awaken, "覚醒の設定は使わない(姿で決める)")
    }

    func testFormsAreKeptForSheepOnly() {
        XCTAssertEqual(stage([.sheepCount], forms: [0, 2, 3]).forms, [0, 2, 3])
        var other = Stage(name: "x", mode: .boss, durationSec: 60, bossHp: 300, emitters: [Emitter(t: .ring, x: 0.5, y: 0.2, s: 0, e: 60, i: 1, c: 8, v: 2, r: 0, k: 0)], bossLook: BossCharacter.santa.rawValue)
        other.forms = [0, 2, 3]
        XCTAssertNil(other.sanitized().forms)
    }

    /// どの技も、どの姿でも、始まって終わる(弾の上限を超えない)
    func testEveryMoveRunsAndEnds() {
        for p in DanmakuCore.Pattern.sheep {
            for lv in 0..<4 {
                let r = runMove(p, lv: lv)
                XCTAssertTrue(r.finished, "\(p) lv\(lv) が終わらない")
                XCTAssertLessThan(r.maxBullets, DanmakuConfig.maxBullets, "\(p) lv\(lv)")
                XCTAssertEqual(r.sim.dragon.boff, Point(x: 0, y: 0), "\(p) lv\(lv): 本体が元の場所に戻る")
                XCTAssertEqual(r.sim.dragon.sheep.bscale, 1)
                XCTAssertFalse(r.sim.dragon.sheep.dreaming)
                XCTAssertFalse(r.sim.bullets.contains { $0.script == Bullet.dragonBodyScript })
                print("sheep \(p) lv\(lv): \(r.frames) フレーム, 弾は最大 \(r.maxBullets)")
            }
        }
    }

    /// 同じ入力なら、同じ結果(コピーして進めても同じ)
    func testDeterministic() {
        for p in DanmakuCore.Pattern.sheep {
            var a = Simulation(stage: stage([p], forms: [2, 2, 2])), b = Simulation(stage: stage([p], forms: [2, 2, 2]))
            a.invincible = true; b.invincible = true
            for i in 0..<(120 * 14) {
                let m = Move(dx: Int8((i / 40) % 2 == 0 ? 3 : -3), dy: Int8((i / 70) % 2 == 0 ? 1 : -1))
                a.step(m)
                var c = b; c.step(m); b = c
            }
            XCTAssertEqual(a.result, b.result, "\(p)")
            XCTAssertEqual(a.dragon, b.dragon, "\(p)")
        }
    }

    /// 子羊: 柵のそばでは当たらない。柵から離れていると当たる。黒い子羊は柵でも当たる
    func testLambsJumpTheFence() {
        var b = Bullet(x: 100, y: 300, vx: 150, vy: 0, color: 0)
        b.script = Bullet.sheepLambScript; b.radius = 8; b.u0 = 120; b.u1 = 44
        XCTAssertTrue(b.lambInAir)
        XCTAssertGreaterThan(b.lambAir, 0.5)
        b.x = 180
        XCTAssertFalse(b.lambInAir)
        XCTAssertEqual(b.lambAir, 0)
        b.x = 120; b.u2 = 1
        XCTAssertFalse(b.lambInAir, "黒い子羊は跳ばない")
        // 柵の真上で止まっていれば、通常の姿では 1 回も当たらない
        var hits = 0
        var sim = Simulation(stage: stage([.sheepCount], forms: nil, lives: 9))
        var before = sim.lifeLeft
        for _ in 0..<(120 * 30) {
            // 柵が出たら、そこへ走る
            var m = Move.zero
            if let f = sim.dragon.marks.first(where: { $0.kind == .fence }) {
                let d = f.x - sim.player.x
                m = Move(dx: Int8(max(-12, min(12, (d * 4).rounded()))), dy: 0)
                // 走っている子羊を追い越さない(すぐ前に、跳んでいない子羊がいたら待つ)
                let px = sim.player.x, py = sim.player.y
                if sim.bullets.contains(where: { $0.script == Bullet.sheepLambScript && !$0.lambInAir && abs($0.y - py) < 16 && ($0.x - px) * d > 0 && abs($0.x - px) < 18 }) { m = .zero }
            }
            sim.step(m)
            if sim.lifeLeft < before { hits += 1; before = sim.lifeLeft }
            if sim.outcome != .playing { break }
        }
        XCTAssertEqual(hits, 0, "柵のそばで待てば、子羊は当たらない")
        // 柵を無視して端で止まっていれば、当たる
        var lazy = Simulation(stage: stage([.sheepCount], forms: nil, lives: 9))
        for _ in 0..<(120 * 30) { lazy.step(Move(dx: -12, dy: 0)); if lazy.outcome != .playing { break } }
        XCTAssertLessThan(lazy.lifeLeft, 9)
    }

    /// 子羊の壁は、画面の上から下まで(上に逃げ場がない)
    func testLambWallSpansTheField() {
        let r = runMove(.sheepCount, lv: 0, steps: 120 * 6)
        let ys = r.sim.bullets.filter { $0.script == Bullet.sheepLambScript }.map(\.y)
        XCTAssertLessThan(ys.min() ?? 999, 20)
        XCTAssertGreaterThan(ys.max() ?? 0, DanmakuConfig.height - 10)
    }

    /// まどろみ: 止まっていれば、毛玉は動かない(増えもしない)。動くと進む
    func testDreamBulletsMoveOnlyWhenThePlayerMoves() {
        var sim = Simulation(stage: stage([.sheepDoze], forms: nil))
        sim.invincible = true
        // 技が始まるまで
        while !sim.dragon.sheep.dreaming { sim.step(.zero) }
        // 少し動いて毛玉を出す
        for i in 0..<240 { sim.step(Move(dx: Int8(i % 60 < 30 ? 8 : -8), dy: 0)) }
        let wool = sim.bullets.filter { $0.script == Bullet.sheepDreamScript }
        XCTAssertFalse(wool.isEmpty)
        // 貯まった夢の時間を使い切るまで待ってから、止まる
        for _ in 0..<120 { sim.step(.zero) }
        let a = sim.bullets.filter { $0.script == Bullet.sheepDreamScript }.map { Point(x: $0.x, y: $0.y) }
        for _ in 0..<60 { sim.step(.zero) }
        let b = sim.bullets.filter { $0.script == Bullet.sheepDreamScript }.map { Point(x: $0.x, y: $0.y) }
        XCTAssertEqual(a, b, "止まっている間は、毛玉は動かない")
        for _ in 0..<30 { sim.step(Move(dx: 8, dy: 0)) }
        let c = sim.bullets.filter { $0.script == Bullet.sheepDreamScript }.map { Point(x: $0.x, y: $0.y) }
        XCTAssertNotEqual(b.prefix(5).map(\.x), c.prefix(5).map(\.x))
        // 悪夢は、止まっていても追ってくる
        XCTAssertTrue(sim.bullets.contains { $0.script == Bullet.sheepChaseScript })
    }

    /// 夢の時間は、速く動いても決まった倍までしか進まず、動いた分はあとで進む(貯まるのは 1 秒まで)
    func testDreamTimeIsBanked() {
        var sim = Simulation(stage: stage([.sheepDoze], forms: nil))
        sim.invincible = true
        while !sim.dragon.sheep.dreaming { sim.step(.zero) }
        sim.step(Move(dx: 127, dy: 0))      // 1 ステップで 31.75px
        XCTAssertEqual(sim.dragon.sheep.dreamStep, DanmakuConfig.step * SheepState.dreamMaxRate, accuracy: 1e-12)
        var total = sim.dragon.sheep.dreamStep, n = 0
        while sim.dragon.sheep.dreamStep > 0 && n < 1000 { sim.step(.zero); total += sim.dragon.sheep.dreamStep; n += 1 }
        XCTAssertEqual(total, 31.75 / SheepState.dreamSpeed, accuracy: 1e-9)
    }

    /// 昼の弾は昼だけ、夜の弾は夜だけ当たる
    func testDayAndNightBullets() {
        func hits(pol: Int, phase: Int) -> Bool {
            var sim = Simulation(stage: stage([.sheepFlip], forms: nil, lives: 3))
            sim.dragon.sheep.phase = phase
            var b = Bullet(x: sim.player.x, y: sim.player.y - 2, vx: 0, vy: 0, color: 0)
            b.script = Bullet.sheepPolScript; b.radius = 4; b.u0 = Double(pol)
            sim.bullets.append(b)
            sim.step(.zero)
            return sim.lifeLeft < 3
        }
        XCTAssertTrue(hits(pol: 0, phase: 0))
        XCTAssertFalse(hits(pol: 1, phase: 0))
        XCTAssertFalse(hits(pol: 0, phase: 1))
        XCTAssertTrue(hits(pol: 1, phase: 1))
        // 技の間に、昼と夜が入れ替わる
        var seen = Set<Int>()
        runMove(.sheepFlip, lv: 0) { seen.insert($0.dragon.sheep.phase) }
        XCTAssertEqual(seen, [0, 1])
    }

    /// 餅: 塊は 2 つずつ。のびた線に触れると当たる。切れたあと、塊はふつうの弾になって落ちる
    func testMochiStrand() {
        var sawPair = false, sawStretch = false, hitByStrand = false
        var sim = Simulation(stage: stage([.sheepMochi], forms: nil, lives: 9))
        for _ in 0..<(120 * 30) {
            sim.step(.zero)
            if let p = sim.dragon.sheep.pairs.first {
                sawPair = true
                XCTAssertEqual(sim.bullets.filter { $0.script == Bullet.sheepHeldScript }.count, sim.dragon.sheep.pairs.count * 2)
                if p.stage == 1 && p.len > 100 { sawStretch = true }
            }
            if sim.lifeLeft < 9 { hitByStrand = true }
            if sim.outcome != .playing { break }
        }
        XCTAssertTrue(sawPair); XCTAssertTrue(sawStretch)
        XCTAssertTrue(hitByStrand, "動かなければ、沈んでくる餅に当たる")
        let r = runMove(.sheepMochi, lv: 3)
        XCTAssertTrue(r.sim.dragon.sheep.pairs.isEmpty, "技が終わるころには、餅は全部切れている")
        XCTAssertFalse(r.sim.bullets.contains { $0.script == Bullet.sheepHeldScript })
    }

    /// 独楽: 画面の中ではね返り続け、速さは上限を超えない。終わると消える
    func testTopsStayInsideAndVanish() {
        var maxSpeed = 0.0, sawTops = 0
        let r = runMove(.sheepKoma, lv: 3) { sim in
            sawTops = max(sawTops, sim.dragon.sheep.tops.count)
            for t in sim.dragon.sheep.tops where t.life < 0 {
                maxSpeed = max(maxSpeed, (t.vx * t.vx + t.vy * t.vy).squareRoot())
                XCTAssertGreaterThan(t.x, -20); XCTAssertLessThan(t.x, DanmakuConfig.width + 20)
                XCTAssertGreaterThan(t.y, -20); XCTAssertLessThan(t.y, DanmakuConfig.height + 20)
            }
        }
        XCTAssertEqual(sawTops, 6)
        XCTAssertLessThanOrEqual(maxSpeed, 4.4 + 1e-9)
        XCTAssertTrue(r.sim.dragon.sheep.tops.isEmpty)
        XCTAssertFalse(r.sim.bullets.contains { $0.script == Bullet.sheepTopScript })
    }

    /// 大玉: 本体が動き、当たると 1 回だけ減る(続けては減らない)
    func testRollMovesTheBodyAndHitsOnce() {
        var far = 0.0
        runMove(.sheepRoll, lv: 1) { sim in far = max(far, abs(sim.dragon.boff.y) + abs(sim.dragon.boff.x)) }
        XCTAssertGreaterThan(far, 200)
        var sim = Simulation(stage: stage([.sheepRoll], forms: nil, lives: 9))
        for _ in 0..<(120 * 9) { sim.step(.zero); if sim.outcome != .playing { break } }
        XCTAssertLessThan(sim.lifeLeft, 9)
        XCTAssertGreaterThan(sim.lifeLeft, 0)
    }

    /// 初日の出: 影の中にいれば焼けない。影の外(羊王の上)にいると焼ける
    func testDawnShadowIsSafe() {
        // 影の真ん中を追いかける
        var sim = Simulation(stage: stage([.sheepDawn], forms: nil, lives: 9))
        var burned = false
        for _ in 0..<(120 * 20) {
            var m = Move.zero
            if let d = sim.dragon.sheep.dawn {
                let tx = d.piv.x + sin(d.th) * 250, ty = d.piv.y + cos(d.th) * 250
                let mx: Double = max(-16, min(16, ((tx - sim.player.x) * 4).rounded()))
                let my: Double = max(-16, min(16, ((ty - sim.player.y) * 4).rounded()))
                m = Move(dx: Int8(mx), dy: Int8(my))
            }
            let before = sim.lifeLeft
            sim.step(m)
            if sim.lifeLeft < before, sim.dragon.zones.contains(where: { $0.style == .dawn && sim.dragonZoneHits($0) }) { burned = true }
            if sim.outcome != .playing { break }
        }
        XCTAssertFalse(burned, "影の中は焼けない")
        var top = Simulation(stage: stage([.sheepDawn], forms: nil, lives: 9))
        for _ in 0..<(120 * 12) { top.step(Move(dx: 0, dy: -12)); if top.outcome != .playing { break } }
        XCTAssertLessThan(top.lifeLeft, 7, "影の外は焼ける")
    }

    /// 富士: 山の中は当たる。おみくじ: 4 本のうち自機の列のくじで決まる
    func testFujiAndKuji() {
        var sawFuji = false, got = Set<Int>()
        runMove(.sheepOmen, lv: 2) { sim in sawFuji = sawFuji || sim.dragon.zones.contains { $0.style == .fuji } }
        XCTAssertTrue(sawFuji)
        for lv in 0..<4 {
            runMove(.sheepKuji, lv: lv) { sim in if let k = sim.dragon.sheep.kuji, k.got >= 0 { got.insert(k.slips[k.got].f) } }
        }
        XCTAssertFalse(got.isEmpty)
        XCTAssertTrue(got.isSubset(of: [0, 1, 2, 3]))
    }

    /// 段階が変わると、技をやめて元に戻る
    func testAbortResetsSheepState() {
        var sim = Simulation(stage: stage([.sheepRoll], forms: [0, 1, 2]))
        sim.invincible = true
        while sim.dragon.sheep.bscale > 0.6 { sim.step(.zero) }
        sim.dragon.abort()
        XCTAssertEqual(sim.dragon.sheep.bscale, 1)
        XCTAssertFalse(sim.dragon.sheep.rolling)
        XCTAssertEqual(sim.dragon.boff, Point(x: 0, y: 0))
    }

    /// 竜王は、これまでどおり(羊王の仕組みを足しても、竜王の技は変わらない)
    func testDragonStillUsesDragonMoves() {
        var s = Stage(name: "d", mode: .boss, durationSec: 60, bossHp: 9999,
                      emitters: [Emitter(t: .dragonBreath, x: 0.5, y: 0.2, s: 0, e: 60, i: 1, c: 1, v: 1, r: 0, k: 0)], bossLook: BossCharacter.dragon.rawValue)
        s.forms = [1, 1, 1]
        var sim = Simulation(stage: s.sanitized())
        sim.invincible = true
        for _ in 0..<600 { sim.step(.zero) }
        XCTAssertEqual(sim.dragon.move, .breath)
        XCTAssertNil(sim.dragon.sheepMove)
    }
}
