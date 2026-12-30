import XCTest
@testable import DanmakuCore

final class ShopTests: XCTestCase {
    private func boss(hp: Int = 600) -> Stage {
        Stage(name: "t", mode: .boss, durationSec: 60, bossHp: hp, bossMove: 0, emitters: [])
    }

    /// 動かさずに撃ち続けて、ボスを倒すまでにかかるステップ数
    private func stepsToKill(_ type: ShotType) -> Int {
        var sim = Simulation(stage: boss(), shotType: type)
        while sim.outcome == .playing && sim.tick < 120 * 80 { sim.step(.zero) }
        return sim.outcome == .cleared ? sim.tick : -1
    }

    func testAllShotTypesHaveSameDamagePerSecond() {
        let base = ShotType.standard.damagePerSecond
        for t in ShotType.allCases { XCTAssertEqual(t.damagePerSecond, base, accuracy: 0.01, "\(t)") }
    }

    func testStandardShotMatchesLegacyBehaviour() {
        var a = Simulation(stage: boss())
        var b = Simulation(stage: boss(), shotType: .standard)
        for _ in 0..<2000 { a.step(.zero); b.step(.zero) }
        XCTAssertEqual(a.hp, b.hp)
        XCTAssertEqual(a.result, b.result)
    }

    func testEveryShotTypeCanKillBossStandingStill() {
        for t in ShotType.allCases {
            let n = stepsToKill(t)
            XCTAssertGreaterThan(n, 0, "\(t) cannot clear")
        }
    }

    func testClearTimesAreComparable() {
        let std = Double(stepsToKill(.standard))
        for t in ShotType.allCases {
            let ratio = Double(stepsToKill(t)) / std
            XCTAssertEqual(ratio, 1, accuracy: 0.15, "\(t) differs too much from standard: \(ratio)")
        }
    }

    func testSpreadShotsFanOut() {
        var sim = Simulation(stage: boss(), shotType: .spread)
        for _ in 0..<(120 * 4) where sim.tick < 120 * 3 + 20 { sim.step(.zero) }
        let xs = sim.shots.map(\.x)
        XCTAssertGreaterThan((xs.max() ?? 0) - (xs.min() ?? 0), 8)
    }

    func testRewardThemesUnlockByPostCountAndCannotBeBought() {
        XCTAssertEqual(Theme.reward.map(\.unlockPosts), [1, 3, 10])
        XCTAssertFalse(Theme.paid.contains(.gold))
        XCTAssertNil(Product(id: "com.koshin.danmakumaker.gold.set"))
        XCTAssertNil(Product(id: "com.koshin.danmakumaker.rainbow.bullets"))
        var o = Ownership()
        for t in Theme.reward { for p in ThemePart.allCases { XCTAssertFalse(o.has(p, of: t)) } }
        o.posts = 1
        XCTAssertTrue(o.hasUnlocked(.gold)); XCTAssertFalse(o.hasUnlocked(.neon))
        for p in ThemePart.allCases { XCTAssertTrue(o.has(p, of: .gold)) }
        o.posts = 3
        XCTAssertTrue(o.hasUnlocked(.neon)); XCTAssertFalse(o.hasUnlocked(.rainbow))
        o.posts = 10
        XCTAssertTrue(o.hasUnlocked(.rainbow))
        XCTAssertFalse(Ownership(owned: Set(Product.all)).hasUnlocked(.gold), "買っても、投稿数で解放されるものは解放されない")
        XCTAssertEqual(Product.all.count, 101)   // 1.8.0 で1個(羊王)。1.7.0 で4個(弾幕パック5・弾の演出・発射台から発射台・じぶんの画像を動かす)。1.6.3 で4個(発射台を増やす3つとまとめ)。1.6.0 で16個(ボス前の会話・やられる直前のせりふを含む)。発射台の動き(1.5.4)で5個。弾幕パック2で12個、ボス(堕天使・九尾の巫女・雪の女王・死神・深海の魔女・機神)で6個増えた(金魚姫で48個、竜王で49個、弾幕パック3の12個で61個)
    }

    func testLifetimeGrantsPurchasableBossesButNotInviteOnly() {
        let own = Ownership(owned: [.lifetime])
        for b in BossCharacter.allCases where b.purchasable { XCTAssertTrue(own.has(b), "永久買い切りで \(b) が使える") }
        XCTAssertFalse(own.has(.puni), "招待限定のぷにまるは、永久買い切りでは使えない")
        var invited = own
        invited.freeBosses = [.puni]
        XCTAssertTrue(invited.has(.puni), "招待の特典でもらえば使える")
    }

    // MARK: 期間限定のボス(「商品として存在する」と「いま売り場に出す」は別)

    func testSeasonalBossIsInLifetimeRegardlessOfSeason() {
        let santa = BossCharacter.santa
        XCTAssertEqual(santa.season, .xmas)
        XCTAssertTrue(santa.purchasable, "商品として存在する(永久買い切りパックに含む)。期間外でも true")
        // 所持の判定は、販売中かどうかを受け取らない。永久買い切りパックの人は、期間に関係なく使える(期間のあとに買った人も)
        XCTAssertTrue(Ownership(owned: [.lifetime]).has(santa))
        XCTAssertFalse(Ownership(owned: [.lifetime]).canBuy(.boss(santa)), "永久買い切りパックの人に、買うボタンは出さない")
    }

    func testSeasonalBossOwnedByPurchaseForever() {
        // 期間中に買った人: 期間が終わっても使える。商品 ID は期間外でも読める(購入の復元)
        let id = Product.idPrefix + "boss.santa"
        XCTAssertEqual(Product(id: id), .boss(.santa))
        XCTAssertTrue(Product.all.contains(.boss(.santa)), "期間外でも、商品の一覧(復元・価格の取得)に残す")
        let restored = Ownership(productIDs: [id])
        XCTAssertTrue(restored.has(.santa))
        XCTAssertFalse(restored.has(.kitsune))
        XCTAssertEqual(Product.boss(.santa).yen, 400)
    }

    func testSeasonalBossNotOwnedWithoutPurchase() {
        XCTAssertFalse(Ownership().has(.santa))
        XCTAssertFalse(Ownership(owned: [.boss(.kitsune), .patternPack, .set(.sakura)]).has(.santa))
        // 無料チケットではもらえない(サーバーの PAID_ONLY_BOSSES と同じ)
        XCTAssertFalse(BossCharacter.santa.ticketEligible)
        XCTAssertFalse(BossCharacter.santa.inviteLimited)
    }

    func testShelfFollowsSeasonButOwnershipDoesNot() {
        let santa = BossCharacter.santa
        XCTAssertFalse(santa.onShelf([]), "期間外は売り場に出さない")
        XCTAssertTrue(santa.onShelf([.xmas]), "期間中は売り場に出す")
        // いつも売っているボスは、期間に関係なく売り場に出る。招待限定は出ない
        for b in BossCharacter.allCases where b.season == nil && !b.inviteLimited {
            XCTAssertTrue(b.onShelf([])); XCTAssertTrue(b.onShelf([.xmas]))
        }
        XCTAssertFalse(BossCharacter.puni.onShelf([.xmas]))
        // 期間限定のボスは、どれも商品として存在する(= 永久買い切りパックに含む)
        for b in BossCharacter.allCases where b.season != nil {
            XCTAssertTrue(b.purchasable)
            XCTAssertTrue(Ownership(owned: [.lifetime]).has(b))
            XCTAssertTrue(Ownership(owned: [.boss(b)]).has(b))
        }
        XCTAssertEqual(SaleSeason.xmas.configKey, "xmas_boss_on_sale")
    }

    func testSeasonalBossStageSurvivesSanitizeAndNeedsNewApp() {
        XCTAssertEqual(BossCharacter.maxLook, 15)
        XCTAssertEqual(DanmakuConfig.contentLevel, 17)   // 17 は 1.8.0 の羊王。16 は 1.7.0 の要望の機能と弾幕パック5。15 は 1.6.3 の要望の機能(発射台の下の位置・72発・動きの向き・螺旋・はじける数など)。14 は 1.6.0 の要望の機能と弾幕パック4。13 は 1.5.6 の「動かない」。8 は 1.4.3 の暗い色の弾。サンタ娘は 9(サーバーの needs も 9)。10 は 1.5.1、11 は 1.5.2、12 は 1.5.4 の要望の機能
        let st = Stage(name: "x", mode: .boss, durationSec: 60, bossHp: 300, emitters: [], bossLook: 14).sanitized()
        XCTAssertEqual(st.bossLook, 14)
    }

    // MARK: 雑魚の見た目のセットと、期間の全部入り

    func testMookPackLooksAndProduct() {
        XCTAssertEqual(MookPack.xmas.looks, 5...8)
        XCTAssertEqual(MookPack.lookCount, 9); XCTAssertEqual(DanmakuConfig.mookLooks, 9)
        for l in 0..<5 { XCTAssertNil(MookPack.of(look: l)) }
        for l in 5...8 { XCTAssertEqual(MookPack.of(look: l), .xmas) }
        XCTAssertNil(MookPack.of(look: 9))
        XCTAssertEqual(Product.mooks(.xmas).id, Product.idPrefix + "mooks.xmas")
        XCTAssertEqual(Product(id: Product.idPrefix + "mooks.xmas"), .mooks(.xmas))
        XCTAssertNil(Product(id: Product.idPrefix + "mooks.nope"))
        XCTAssertEqual(Product.mooks(.xmas).yen, 200)
        XCTAssertFalse(MookPack.xmas.onShelf([])); XCTAssertTrue(MookPack.xmas.onShelf([.xmas]))
    }

    func testMookPackOwnership() {
        // 最初から使える 0〜4 は誰でも。5 以降は、買った人・全部入りの人・永久買い切りパックの人だけ(期間は見ない)
        for l in 0..<5 { XCTAssertTrue(Ownership().has(mookLook: l)) }
        for l in 5...8 {
            XCTAssertFalse(Ownership().has(mookLook: l))
            XCTAssertFalse(Ownership(owned: [.boss(.santa), .patternPack]).has(mookLook: l), "ボスだけ買っても、雑魚の見た目は付かない")
            XCTAssertTrue(Ownership(owned: [.mooks(.xmas)]).has(mookLook: l))
            XCTAssertTrue(Ownership(owned: [.seasonPack(.xmas)]).has(mookLook: l))
            XCTAssertTrue(Ownership(owned: [.lifetime]).has(mookLook: l))
        }
        XCTAssertTrue(Ownership().has(mookLook: 99), "範囲外は標準の見た目になるだけ(止めない)")
        XCTAssertTrue(Ownership(productIDs: [Product.idPrefix + "mooks.xmas"]).has(.xmas), "購入の復元")
        XCTAssertFalse(Ownership(owned: [.lifetime]).canBuy(.mooks(.xmas)))
        XCTAssertTrue(Ownership().canBuy(.mooks(.xmas)))
    }

    func testSeasonPackGivesEverythingOfTheSeason() {
        XCTAssertEqual(Product.seasonPack(.xmas).id, Product.idPrefix + "pack.xmas")
        XCTAssertEqual(Product(id: Product.idPrefix + "pack.xmas"), .seasonPack(.xmas))
        XCTAssertNil(Product(id: Product.idPrefix + "pack.nope"))
        XCTAssertEqual(Product.seasonPack(.xmas).yen, 600)
        let pack = Ownership(owned: [.seasonPack(.xmas)])
        XCTAssertTrue(pack.has(.santa)); XCTAssertTrue(pack.has(MookPack.xmas)); XCTAssertTrue(pack.hasAll(of: .xmas))
        XCTAssertFalse(pack.has(.kitsune), "期間限定でないボスは付かない")
        XCTAssertFalse(pack.has(.puni))
        XCTAssertFalse(pack.canBuy(.boss(.santa))); XCTAssertFalse(pack.canBuy(.mooks(.xmas))); XCTAssertFalse(pack.canBuy(.seasonPack(.xmas)))
        for sh in PaidShip.allCases { XCTAssertTrue(pack.has(sh)) }
        for part in ThemePart.allCases { XCTAssertTrue(pack.has(part, of: .xmas)); XCTAssertFalse(pack.has(part, of: .sakura), "ほかのテーマは付かない") }
        // 単品で全部そろえた人・永久買い切りパックの人に、全部入りの買うボタンは出さない。足りないものがあれば出す
        XCTAssertTrue(Ownership(owned: [.boss(.santa), .mooks(.xmas)]).canBuy(.seasonPack(.xmas)), "自機とテーマがまだ")
        XCTAssertFalse(Ownership(owned: [.boss(.santa), .mooks(.xmas), .ship(.sleigh), .ship(.reindeer), .ship(.snowflake), .set(.xmas)]).canBuy(.seasonPack(.xmas)))
        XCTAssertFalse(Ownership(owned: [.lifetime]).canBuy(.seasonPack(.xmas)))
        XCTAssertTrue(Ownership(owned: [.boss(.santa)]).canBuy(.seasonPack(.xmas)))
        XCTAssertTrue(Ownership().canBuy(.seasonPack(.xmas)))
        // 全部入りは、単品の合計より安い
        let singles = Product.boss(.santa).yen + Product.mooks(.xmas).yen + PaidShip.allCases.map { Product.ship($0).yen }.reduce(0, +) + Product.set(.xmas).yen
        XCTAssertEqual(singles, 1100)
        XCTAssertLessThan(Product.seasonPack(.xmas).yen, singles)
    }

    func testPaidShips() {
        XCTAssertEqual(PaidShip.allCases.map(\.rawValue), ["sleigh_xmas", "reindeer_xmas", "snowflake_xmas"])
        for sh in PaidShip.allCases {
            XCTAssertEqual(Product.ship(sh).id, Product.idPrefix + "ship." + sh.rawValue)
            XCTAssertEqual(Product(id: Product.idPrefix + "ship." + sh.rawValue), .ship(sh))
            XCTAssertEqual(Product.ship(sh).yen, 100)
            XCTAssertEqual(sh.season, .xmas); XCTAssertFalse(sh.onShelf([])); XCTAssertTrue(sh.onShelf([.xmas]))
            XCTAssertFalse(Ownership().has(sh))
            XCTAssertTrue(Ownership(owned: [.ship(sh)]).has(sh))
            XCTAssertTrue(Ownership(owned: [.lifetime]).has(sh))
            XCTAssertTrue(Ownership(owned: [.seasonPack(.xmas)]).has(sh))
            // 自機の ID は、ステージの shipSkin にそのまま入れられる形
            var st = Stage(name: "s", mode: .survive, durationSec: 20, emitters: []); st.shipSkin = sh.rawValue
            XCTAssertEqual(st.sanitized().shipSkin, sh.rawValue)
        }
        XCTAssertFalse(Ownership(owned: [.ship(.sleigh)]).has(.reindeer), "1機ずつ")
        XCTAssertNil(Product(id: Product.idPrefix + "ship.ace_gold"), "招待のごほうびの自機は、商品ではない")
    }

    func testSeasonalTheme() {
        XCTAssertTrue(Theme.paid.contains(.xmas)); XCTAssertEqual(Theme.xmas.season, .xmas)
        XCTAssertFalse(Theme.xmas.onShelf([])); XCTAssertTrue(Theme.xmas.onShelf([.xmas]))
        for t in [Theme.sakura, .ocean, .aurora] { XCTAssertNil(t.season); XCTAssertTrue(t.onShelf([])) }
        XCTAssertEqual(Product.set(.xmas).id, Product.idPrefix + "xmas.set")
        XCTAssertEqual(Product(id: Product.idPrefix + "xmas.bullets"), .part(.xmas, .bullets))
        for p in ThemePart.allCases {
            XCTAssertFalse(Ownership().has(p, of: .xmas))
            XCTAssertTrue(Ownership(owned: [.set(.xmas)]).has(p, of: .xmas))
            XCTAssertTrue(Ownership(owned: [.lifetime]).has(p, of: .xmas))
        }
        XCTAssertTrue(Ownership(owned: [.part(.xmas, .bullets)]).has(.bullets, of: .xmas))
        XCTAssertFalse(Ownership(owned: [.part(.xmas, .bullets)]).has(.ship, of: .xmas))
        // ステージに付けたテーマは、保存して読み戻せる
        let st = Stage(name: "s", mode: .survive, durationSec: 20, emitters: [], themeBullets: .xmas, themeBackground: .xmas).sanitized()
        let back = try! JSONDecoder().decode(Stage.self, from: JSONEncoder().encode(st))
        XCTAssertEqual(back.themeBullets, .xmas); XCTAssertEqual(back.themeBackground, .xmas)
    }

    func testStageReportsUsedMookPacks() {
        let free = Stage(name: "s", mode: .survive, durationSec: 20, emitters: [], mooks: 1, mookLook: 4).sanitized()
        XCTAssertEqual(free.usedMookPacks, [])
        let x = Stage(name: "s", mode: .survive, durationSec: 20, emitters: [], mooks: 1, mookLook: 6).sanitized()
        XCTAssertEqual(x.mookLook, 6, "5 以降も保存される"); XCTAssertEqual(x.usedMookPacks, [.xmas])
        let none = Stage(name: "s", mode: .survive, durationSec: 20, emitters: [], mooks: nil, mookLook: 6).sanitized()
        XCTAssertEqual(none.usedMookPacks, [], "雑魚を出さないなら、要らない")
        let over = Stage(name: "s", mode: .survive, durationSec: 20, emitters: [], mooks: 1, mookLook: 9).sanitized()
        XCTAssertNil(over.mookLook); XCTAssertEqual(over.usedMookPacks, [])
        let seq = Stage(name: "q", mode: .sequence, durationSec: 20, emitters: [], waves: [
            Wave(kind: .survive, durationSec: 10, emitters: [], mooks: 1, mookLook: 2),
            Wave(kind: .boss, durationSec: 30, bossHp: 200, emitters: [], mooks: 0, mookLook: 8),
        ]).sanitized()
        XCTAssertEqual(seq.usedMookPacks, [.xmas])
    }

    func testProductIDRoundTrip() {
        XCTAssertEqual(Product.all.count, 101)   // 1.8.0 で1個(羊王)。1.7.0 で4個(弾幕パック5・弾の演出・発射台から発射台・じぶんの画像を動かす)。1.6.3 で4個(発射台を増やす3つとまとめ)。1.6.0 で16個(弾幕パック4の11個と全部入り・ボスの動き「自機を追う」・回復の弾・ボス前の会話・やられる直前のせりふ)。発射台の動き(1.5.4)で5個(円・8の字・ジグザグ・自機を追う・全部入り)。弾幕パック3(1.4.2)で12個、クリスマス(1.5.0)で10個増えた(サンタ娘・雑魚・全部入り・自機3・テーマの部品3とセット)
        XCTAssertEqual(Set(Product.all.map(\.id)).count, 101)
        for p in Product.all { XCTAssertEqual(Product(id: p.id), p) }
        XCTAssertNil(Product(id: "com.koshin.danmakumaker.removeads"))
        XCTAssertNil(Product(id: "com.koshin.danmakumaker.classic.set"))
        XCTAssertNil(Product(id: "com.koshin.danmakumaker.shot.standard"))
        XCTAssertNil(Product(id: "other.sakura.set"))
    }

    func testSetGrantsAllPartsOfThatThemeOnly() {
        let own = Ownership(productIDs: [Product.set(.sakura).id])
        for p in ThemePart.allCases {
            XCTAssertTrue(own.has(p, of: .sakura))
            XCTAssertFalse(own.has(p, of: .ocean))
        }
        XCTAssertFalse(own.canBuy(.set(.sakura)))
        XCTAssertFalse(own.canBuy(.part(.sakura, .ship)))
        XCTAssertTrue(own.canBuy(.set(.ocean)))
    }

    func testPartsOnlyGrantThatPart() {
        let own = Ownership(productIDs: [Product.part(.ocean, .bullets).id, "garbage"])
        XCTAssertTrue(own.has(.bullets, of: .ocean))
        XCTAssertFalse(own.has(.background, of: .ocean))
        XCTAssertTrue(own.canBuy(.set(.ocean)))
        XCTAssertTrue(own.has(.background, of: .classic))
    }

    func testSetIsCheaperThanBuyingAllParts() {
        XCTAssertLessThan(Product.set(.aurora).yen, 3 * Product.part(.aurora, .ship).yen)
    }

    func testLoadoutFallsBackWhenNotOwned() {
        var l = Loadout()
        l.bullets = .sakura; l.ship = .ocean; l.shot = .heavy
        let own = Ownership(productIDs: [Product.part(.sakura, .bullets).id])
        let e = l.effective(own)
        XCTAssertEqual(e.bullets, .sakura)
        XCTAssertEqual(e.ship, .classic)
        XCTAssertEqual(e.shot, .standard)
    }

    func testCustomImagesProduct() {
        XCTAssertEqual(Product.customImages.id, "com.koshin.danmakumaker.customimages")
        XCTAssertEqual(Product(id: "com.koshin.danmakumaker.customimages"), .customImages)
        XCTAssertEqual(Product.customImages.yen, 500)
        XCTAssertFalse(Ownership().hasCustomImages)
        XCTAssertTrue(Ownership().canBuy(.customImages))
        let own = Ownership(productIDs: [Product.customImages.id])
        XCTAssertTrue(own.hasCustomImages)
        XCTAssertFalse(own.canBuy(.customImages))
    }

    func testCustomImageFlagsOnlyWorkWhenOwned() {
        var l = Loadout()
        l.customBoss = true; l.customBullet = true; l.customShip = true
        let none = l.effective(Ownership())
        XCTAssertFalse(none.customBoss || none.customBullet || none.customShip)
        let owned = l.effective(Ownership(productIDs: [Product.customImages.id]))
        XCTAssertTrue(owned.customBoss && owned.customBullet && owned.customShip)
    }

    func testOldSavedLoadoutStillDecodes() throws {
        let old = #"{"bullets":"sakura","background":"classic","ship":"classic","shot":"spread"}"#.data(using: .utf8)!
        let l = try JSONDecoder().decode(Loadout.self, from: old)
        XCTAssertEqual(l.bullets, .sakura)
        XCTAssertEqual(l.shot, .spread)
        XCTAssertFalse(l.customBoss)
    }

    func testLoadoutCodable() throws {
        var l = Loadout(); l.background = .aurora; l.shot = .spread
        let back = try JSONDecoder().decode(Loadout.self, from: JSONEncoder().encode(l))
        XCTAssertEqual(back, l)
    }
}
