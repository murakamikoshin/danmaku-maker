/// 見た目のテーマ。classic は最初から使える
public enum Theme: String, CaseIterable, Codable, Sendable {
    case classic, sakura, ocean, aurora
    /// ステージを投稿した数で解放される、無料のテーマ(買うことはできない)
    case gold, neon, rainbow
    /// クリスマス(1.5.0。期間限定で売る有料のテーマ)。古い版は知らない名前なので、標準の見た目で出る
    case xmas

    /// 有料のテーマ（買って手に入れる）。期間限定のテーマも、期間に関係なく入れる(買った人の復元と、永久買い切りパックに要る)。売り場に出すかは onShelf
    public static var paid: [Theme] { [.sakura, .ocean, .aurora, .xmas] }

    /// 期間限定で売るテーマの、販売期間の名前。nil は、いつでも売っているテーマ
    public var season: SaleSeason? { self == .xmas ? .xmas : nil }

    /// いま売り場(ショップ)に出すか。所持の判定(Ownership.has)には使わない
    public func onShelf(_ open: Set<SaleSeason>) -> Bool {
        guard let season else { return true }
        return open.contains(season)
    }
    /// 投稿数で解放されるテーマ
    public static var reward: [Theme] { [.gold, .neon, .rainbow] }

    /// 解放に必要な、投稿したステージの数(投稿で解放されるテーマだけ)
    public var unlockPosts: Int? {
        switch self {
        case .gold: return 1
        case .neon: return 3
        case .rainbow: return 10
        default: return nil
        }
    }
}

/// テーマの中で、別々に買える部品
public enum ThemePart: String, CaseIterable, Codable, Sendable {
    case bullets, background, ship
}

/// 買って手に入れる、ドット絵の自機(見た目だけ。当たり判定は変わらない)。rawValue は、絵の ID(art/rewards のフォルダ名。ステージの shipSkin に入る名前)。
/// サーバーの PAID_SHIPS と同じにする。招待のごほうびの自機(買えない)は、ここには入れない
public enum PaidShip: String, CaseIterable, Sendable {
    /// クリスマスの自機(1.5.0。期間限定で売る): そり・トナカイに乗ったサンタ・雪の結晶
    case sleigh = "sleigh_xmas"
    case reindeer = "reindeer_xmas"
    case snowflake = "snowflake_xmas"

    /// 期間限定で売る自機の、販売期間の名前。nil は、いつでも売っている自機
    public var season: SaleSeason? { .xmas }

    /// いま売り場(ショップ)に出すか。所持の判定(Ownership.has)には使わない
    public func onShelf(_ open: Set<SaleSeason>) -> Bool {
        guard let season else { return true }
        return open.contains(season)
    }
}

/// 購入できる商品（App Store Connect の商品 ID と1対1）
public enum Product: Hashable, Sendable {
    case part(Theme, ThemePart)
    /// テーマの3部品をまとめたセット（単品で買うよりお得）
    case set(Theme)
    case shot(ShotType)
    /// ボス・弾・自機を、自分で選んだ画像に差し替える(見た目だけ。画像は端末の中にだけ置く)
    case customImages
    /// 弾のパターンを、ステージ作りで使える(遊ぶのは誰でもできる)
    case pattern(Pattern)
    /// 買えるパターンの全部入り(単品で全部買うよりお得)
    case patternPack
    /// 弾幕パック2の全部入り(地雷・隕石・格子レーザーなど11個)
    case patternPack2
    /// 弾幕パック3の全部入り(全方位レーザー・落雷・爆撃ラインなど11個。1.4.2)
    case patternPack3
    /// 弾幕パック4の全部入り(警報の豪雨・包囲網・スライドレーザーなど11個。1.6.0)
    case patternPack4
    /// 弾幕パック5(針と光線の8個。1.7.0)。パックだけで売る
    case patternPack5
    /// 弾の演出セット(1.7.0): 回転・光の尾・色の変化・脈打つ光・出現。ステージ作りで使える(見るのは誰でも)
    case bulletFx
    /// 発射台から発射台(1.7.0): 弾にほかの発射台を載せて撃たせる。ステージ作りで使える(遊ぶのは誰でもできる)
    case carrier
    /// じぶんの画像を動かす(1.7.0): GIF と、攻撃・移動のときの別の画像。じぶんの画像を持っている人向けの追加
    case imageMotion
    /// ボスの動き「自機を追う」(1.6.0)。ステージ作りで使える(遊ぶのは誰でもできる)
    case bossChase
    /// 回復の弾(1.6.0)。ステージ作りで使える(遊ぶのは誰でもできる)
    case healShot
    /// ボス前の会話(1.6.0)。ステージ作りで会話を入れられる(会話のあるステージは、誰でも遊べる・見られる)
    case bossTalk
    /// やられる直前のせりふ(1.6.0)。ボスの体力が0になったとき、撃破の演出の前に話させる(遊ぶ・見るのは誰でも)
    case bossLastWords
    /// 発射台を増やす(1.6.3): 1つで置ける発射台が 8 個増える(1〜3。どれを買っても同じ +8。3つで 40 個)。遊ぶのは誰でもできる
    case emitterSlots(Int)
    /// 発射台を 40 個まで(1.6.3。発射台を増やす3つのまとめ)
    case emitterPack
    /// 弾幕パターン作成モード(弾の出る位置と軌道を線で描いて、自分だけの弾幕を作る)
    case patternMaker
    /// 発射台の動き(円・8の字・ジグザグ・自機を追う。1.5.4)。ステージ作りで使える(遊ぶのは誰でもできる)
    case move(EmitterMove)
    /// 発射台の動きの全部入り(単品で全部買うよりお得。1.5.4)
    case movePack
    /// キャラクターのボスを、ステージ作りで公開できるようにする(遊ぶのは誰でもできる。置いて試すのも買う前からできる)
    case boss(BossCharacter)
    /// 雑魚の見た目のセット(公開するステージで使える。遊ぶのは誰でもできる)
    case mooks(MookPack)
    /// ドット絵の自機(1機ずつ買う)
    case ship(PaidShip)
    /// 期間限定のものの全部入り(その期間のボス・雑魚の見た目・自機・テーマ。単品で全部買うよりお得)。期間中だけ売り場に出す
    case seasonPack(SaleSeason)
    /// 永久買い切りパック: いまある課金コンテンツと広告削除を全部、これから増える課金コンテンツも全部、一度の購入で使える
    case lifetime

    public static let idPrefix = "com.koshin.danmakumaker."
    /// 発射台を増やす商品の番号(3つで 16 + 8 × 3 = 40)
    public static let emitterSlotRange = 1...3

    public var id: String {
        switch self {
        case .part(let t, let p): return Product.idPrefix + "\(t.rawValue).\(p.rawValue)"
        case .set(let t): return Product.idPrefix + "\(t.rawValue).set"
        case .shot(let s): return Product.idPrefix + "shot.\(s.rawValue)"
        case .customImages: return Product.idPrefix + "customimages"
        case .pattern(let p): return Product.idPrefix + (p == .homing ? "homing" : "pattern.\(p.rawValue)")
        case .patternPack: return Product.idPrefix + "patternpack"
        case .patternPack2: return Product.idPrefix + "patternpack2"
        case .patternPack3: return Product.idPrefix + "patternpack3"
        case .patternPack4: return Product.idPrefix + "patternpack4"
        case .patternPack5: return Product.idPrefix + "patternpack5"
        case .bulletFx: return Product.idPrefix + "bulletfx"
        case .carrier: return Product.idPrefix + "carrier"
        case .imageMotion: return Product.idPrefix + "imagemotion"
        case .bossChase: return Product.idPrefix + "bossmove.chase"
        case .healShot: return Product.idPrefix + "healshot"
        case .bossTalk: return Product.idPrefix + "bosstalk"
        case .bossLastWords: return Product.idPrefix + "bosslastwords"
        case .patternMaker: return Product.idPrefix + "patternmaker"
        case .emitterSlots(let n): return Product.idPrefix + "emitters.\(n)"
        case .emitterPack: return Product.idPrefix + "emitterpack"
        case .move(let m): return Product.idPrefix + "move." + m.productKey
        case .movePack: return Product.idPrefix + "movepack"
        case .boss(let b): return Product.idPrefix + "boss." + b.productKey
        case .mooks(let m): return Product.idPrefix + "mooks." + m.productKey
        case .ship(let s): return Product.idPrefix + "ship." + s.rawValue
        case .seasonPack(let s): return Product.idPrefix + "pack." + s.rawValue
        case .lifetime: return Product.idPrefix + "lifetime"
        }
    }

    public init?(id: String) {
        guard id.hasPrefix(Product.idPrefix) else { return nil }
        if id == Product.idPrefix + "customimages" { self = .customImages; return }
        if id == Product.idPrefix + "homing" { self = .pattern(.homing); return }
        if id == Product.idPrefix + "patternpack" { self = .patternPack; return }
        if id == Product.idPrefix + "patternpack2" { self = .patternPack2; return }
        if id == Product.idPrefix + "patternpack3" { self = .patternPack3; return }
        if id == Product.idPrefix + "patternpack4" { self = .patternPack4; return }
        if id == Product.idPrefix + "patternpack5" { self = .patternPack5; return }
        if id == Product.idPrefix + "bulletfx" { self = .bulletFx; return }
        if id == Product.idPrefix + "carrier" { self = .carrier; return }
        if id == Product.idPrefix + "imagemotion" { self = .imageMotion; return }
        if id == Product.idPrefix + "bossmove.chase" { self = .bossChase; return }
        if id == Product.idPrefix + "healshot" { self = .healShot; return }
        if id == Product.idPrefix + "bosstalk" { self = .bossTalk; return }
        if id == Product.idPrefix + "bosslastwords" { self = .bossLastWords; return }
        if id == Product.idPrefix + "patternmaker" { self = .patternMaker; return }
        if id == Product.idPrefix + "emitterpack" { self = .emitterPack; return }
        if id.hasPrefix(Product.idPrefix + "emitters."), let n = Int(id.dropFirst((Product.idPrefix + "emitters.").count)), Product.emitterSlotRange.contains(n) {
            self = .emitterSlots(n); return
        }
        if id == Product.idPrefix + "lifetime" { self = .lifetime; return }
        if id == Product.idPrefix + "movepack" { self = .movePack; return }
        if id.hasPrefix(Product.idPrefix + "move."), let m = EmitterMove.paid.first(where: { $0.productKey == String(id.dropFirst((Product.idPrefix + "move.").count)) }) {
            self = .move(m); return
        }
        if id.hasPrefix(Product.idPrefix + "boss."), let b = BossCharacter.allCases.first(where: { $0.productKey == String(id.dropFirst((Product.idPrefix + "boss.").count)) }) {
            self = .boss(b); return
        }
        if id.hasPrefix(Product.idPrefix + "mooks."), let m = MookPack.allCases.first(where: { $0.productKey == String(id.dropFirst((Product.idPrefix + "mooks.").count)) }) {
            self = .mooks(m); return
        }
        if id.hasPrefix(Product.idPrefix + "ship."), let s = PaidShip(rawValue: String(id.dropFirst((Product.idPrefix + "ship.").count))) {
            self = .ship(s); return
        }
        if id.hasPrefix(Product.idPrefix + "pack."), let s = SaleSeason(rawValue: String(id.dropFirst((Product.idPrefix + "pack.").count))), s.hasPack {
            self = .seasonPack(s); return
        }
        if id.hasPrefix(Product.idPrefix + "pattern."), let p = Pattern(rawValue: String(id.dropFirst((Product.idPrefix + "pattern.").count))), p.isPaid, !p.isPack5, p != .homing {
            self = .pattern(p); return
        }
        let rest = id.dropFirst(Product.idPrefix.count).split(separator: ".").map(String.init)
        if rest.count == 2, rest[0] == "shot", let s = ShotType(rawValue: rest[1]), s != .standard {
            self = .shot(s); return
        }
        guard rest.count == 2, let t = Theme(rawValue: rest[0]), Theme.paid.contains(t) else { return nil }
        if rest[1] == "set" { self = .set(t); return }
        if let p = ThemePart(rawValue: rest[1]) { self = .part(t, p); return }
        return nil
    }

    /// 購入前に画面に出す目安の価格（円）。実際の表示は App Store の価格を使う
    public var yen: Int {
        switch self {
        case .part: return 100
        case .set: return 200
        case .shot: return 300
        case .customImages: return 500
        case .pattern(let p): return [.homing, .mine, .meteor, .gridLaser, .radialLaser, .lightning, .carpetBomb, .zoneRain, .encircle, .slideLaser].contains(p) ? 300 : 100
        case .patternPack: return 600
        case .patternPack2: return 600
        case .patternPack3: return 600
        case .patternPack4: return 600
        case .patternPack5: return 600
        case .bulletFx: return 500
        case .carrier: return 500
        case .imageMotion: return 500
        case .bossChase: return 100
        case .healShot: return 100
        case .bossTalk: return 500
        case .bossLastWords: return 500
        case .patternMaker: return 1000
        case .emitterSlots: return 500
        case .emitterPack: return 1200
        case .move: return 100
        case .movePack: return 300
        case .boss(let b): return b == .dragon ? 1200 : b == .sheep ? 800 : 400
        case .mooks: return 200
        case .ship: return 100
        case .seasonPack: return 600
        case .lifetime: return 3000
        }
    }

    /// 全商品（広告削除は含まない）
    public static var all: [Product] {
        var list: [Product] = []
        for t in Theme.paid {
            for p in ThemePart.allCases { list.append(.part(t, p)) }
            list.append(.set(t))
        }
        for s in ShotType.allCases where s != .standard { list.append(.shot(s)) }
        list.append(.customImages)
        for p in Pattern.paid { list.append(.pattern(p)) }
        list.append(.patternPack)
        for p in Pattern.pack2 { list.append(.pattern(p)) }
        list.append(.patternPack2)
        for p in Pattern.pack3 { list.append(.pattern(p)) }
        list.append(.patternPack3)
        for p in Pattern.pack4 { list.append(.pattern(p)) }
        list.append(.patternPack4)
        list.append(.patternPack5)
        list.append(.bulletFx)
        list.append(.carrier)
        list.append(.imageMotion)
        list.append(.bossChase)
        list.append(.healShot)
        list.append(.bossTalk)
        list.append(.bossLastWords)
        list.append(.patternMaker)
        for n in Product.emitterSlotRange { list.append(.emitterSlots(n)) }
        list.append(.emitterPack)
        for m in EmitterMove.paid { list.append(.move(m)) }
        list.append(.movePack)
        // 期間限定のボスも、期間に関係なく入れる(買った人の復元と、商品 ID の読み取りに要る)。売り場に出すかは BossCharacter.onShelf
        for b in BossCharacter.allCases where b.purchasable { list.append(.boss(b)) }
        // 期間限定のセット・全部入りも、期間に関係なく入れる(同じ理由)
        for m in MookPack.allCases { list.append(.mooks(m)) }
        for s in PaidShip.allCases { list.append(.ship(s)) }
        for s in SaleSeason.allCases where s.hasPack { list.append(.seasonPack(s)) }
        list.append(.lifetime)
        return list
    }
}

/// 購入済みの商品から、何が使えるかを決める
public struct Ownership: Equatable, Sendable {
    public private(set) var owned: Set<Product>
    /// 投稿したステージの数(投稿で解放されるテーマの判定に使う。サーバーの記録で数える)
    public var posts: Int

    /// 広告を見て解放した、無料のパターン(買う商品ではない)
    public var adPatterns: Set<Pattern> = []

    /// 無料チケットでもらったボス(買う商品ではない。サーバーの記録)
    public var freeBosses: Set<BossCharacter> = []

    public init(owned: Set<Product> = [], posts: Int = 0) { self.owned = owned; self.posts = posts }

    /// RevenueCat などから得た、購入済みの商品 ID の一覧から作る
    public init(productIDs: some Sequence<String>, posts: Int = 0) {
        owned = Set(productIDs.compactMap(Product.init(id:)))
        self.posts = posts
    }

    /// 永久買い切りパックを持っているか(持っていれば、課金コンテンツは全部使える)
    public var hasLifetime: Bool { owned.contains(.lifetime) }

    /// 投稿数で解放されるテーマを、もう使えるか
    public func hasUnlocked(_ theme: Theme) -> Bool {
        guard let need = theme.unlockPosts else { return false }
        return posts >= need
    }

    public func has(_ part: ThemePart, of theme: Theme) -> Bool {
        if theme == .classic { return true }
        if theme.unlockPosts != nil { return hasUnlocked(theme) }
        return hasLifetime || owned.contains(.part(theme, part)) || owned.contains(.set(theme)) || hasSeasonPack(theme.season)
    }

    public func has(_ shot: ShotType) -> Bool {
        shot == .standard || hasLifetime || owned.contains(.shot(shot))
    }

    /// そのパターンをステージ作りで使えるか(無料のパターンは、いつでも使える)
    public func has(_ pattern: Pattern) -> Bool {
        if pattern.isAd { return hasLifetime || adPatterns.contains(pattern) }
        if pattern.isPack2 { return hasLifetime || owned.contains(.pattern(pattern)) || owned.contains(.patternPack2) }
        if pattern.isPack3 { return hasLifetime || owned.contains(.pattern(pattern)) || owned.contains(.patternPack3) }
        if pattern.isPack4 { return hasLifetime || owned.contains(.pattern(pattern)) || owned.contains(.patternPack4) }
        if pattern.isPack5 { return hasLifetime || owned.contains(.patternPack5) }
        return !pattern.isPaid || hasLifetime || owned.contains(.pattern(pattern)) || owned.contains(.patternPack)
    }

    /// そのボスを、公開するステージで使えるか(エディタで置いて試すだけなら、持っていなくてもできる)
    /// 永久買い切りで使えるのは、商品として存在するボスだけ(招待限定のぷにまるは、招待の特典でしか手に入らない)。
    /// 期間限定のボスは、売り場に出ていない期間も、永久買い切りの人・買った人は使える(販売中かどうかは、ここでは見ない)
    /// 期間限定のボスは、その期間の全部入り(seasonPack)でも手に入る
    public func has(_ boss: BossCharacter) -> Bool {
        (hasLifetime && boss.purchasable) || owned.contains(.boss(boss)) || freeBosses.contains(boss) || hasSeasonPack(boss.season)
    }

    /// その期間の全部入りを持っているか(season が nil = 期間限定でないものは false)
    private func hasSeasonPack(_ season: SaleSeason?) -> Bool {
        guard let season else { return false }
        return season.hasPack && owned.contains(.seasonPack(season))
    }

    /// その雑魚の見た目のセットを、公開するステージで使えるか(エディタで置いて試すだけなら、持っていなくてもできる)。
    /// 期間限定のセットも、売り場に出ていない期間に、永久買い切りの人・買った人は使える(販売中かどうかは、ここでは見ない)
    public func has(_ pack: MookPack) -> Bool { hasLifetime || owned.contains(.mooks(pack)) || hasSeasonPack(pack.season) }

    /// その雑魚の見た目の番号を、公開するステージで使えるか(0〜4 は誰でも)
    public func has(mookLook: Int) -> Bool { MookPack.of(look: mookLook).map { has($0) } ?? true }

    /// その自機を持っているか(買った・その期間の全部入り・永久買い切りパック)。販売中かどうかは見ない
    public func has(_ ship: PaidShip) -> Bool { hasLifetime || owned.contains(.ship(ship)) || hasSeasonPack(ship.season) }

    /// その期間の全部入りの中身(ボス・雑魚の見た目・自機・テーマ)を、もう全部持っているか
    public func hasAll(of season: SaleSeason) -> Bool {
        BossCharacter.allCases.filter { $0.season == season }.allSatisfy { has($0) }
            && MookPack.allCases.filter { $0.season == season }.allSatisfy { has($0) }
            && PaidShip.allCases.filter { $0.season == season }.allSatisfy { has($0) }
            && Theme.paid.filter { $0.season == season }.allSatisfy { t in ThemePart.allCases.allSatisfy { has($0, of: t) } }
    }

    /// ステージ作りで置ける発射台の数(1.6.3): 16 に、発射台を増やす1つにつき 8。まとめ・永久買い切りパックは 40
    public var emitterLimit: Int {
        if hasLifetime || owned.contains(.emitterPack) { return DanmakuConfig.maxEmitters }
        let n = Product.emitterSlotRange.filter { owned.contains(.emitterSlots($0)) }.count
        return min(DanmakuConfig.maxEmitters, DanmakuConfig.freeEmitters + DanmakuConfig.emitterStep * n)
    }
    /// 「発射台を増やす」(+8個)を1つでも持っているか
    public var hasAnyEmitterSlots: Bool { Product.emitterSlotRange.contains { owned.contains(.emitterSlots($0)) } }
    /// ショップに「発射台 +24個(まとめ)」の行を出すか。+8個を1つでも買った人には出さない(まとめは +24 個で、残りの数と合わず損になるため)。持っている人には「持っている」で出す
    public var showsEmitterPack: Bool { hasLifetime || owned.contains(.emitterPack) || !hasAnyEmitterSlots }
    /// 次に売る「発射台を増やす」(まだ持っていない、いちばん小さい番号)。もう 40 個置ける人は nil
    public var nextEmitterSlots: Product? {
        guard emitterLimit < DanmakuConfig.maxEmitters else { return nil }
        return Product.emitterSlotRange.first { !owned.contains(.emitterSlots($0)) }.map { .emitterSlots($0) }
    }

    /// 発射台の動きを、ステージ作りで使えるか(左右・上下の往復は、いつでも使える)
    public func has(_ move: EmitterMove) -> Bool {
        if let base = move.includedWith { return has(base) }
        return move.isFree || hasLifetime || owned.contains(.move(move)) || owned.contains(.movePack)
    }

    /// ボスの動き「自機を追う」を、ステージ作りで使えるか
    public var hasBossChase: Bool { hasLifetime || owned.contains(.bossChase) }
    /// 回復の弾を、ステージ作りで使えるか
    public var hasHealShot: Bool { hasLifetime || owned.contains(.healShot) }
    /// ボス前の会話を、ステージ作りで足せるか
    public var hasBossTalk: Bool { hasLifetime || owned.contains(.bossTalk) }
    /// やられる直前のせりふを、ステージ作りで足せるか
    public var hasBossLastWords: Bool { hasLifetime || owned.contains(.bossLastWords) }
    /// だんだん大きく・小さく(1.6.0)を使えるか: 膨らむ泡を持っている人の特典(膨らむ泡・弾幕パック2・永久買い切りパック)
    public var hasGrowSize: Bool { has(.bubble) }

    /// 弾幕パターン作成モードを使えるか
    public var hasPatternMaker: Bool { hasLifetime || owned.contains(.patternMaker) }

    /// 自分の画像を使う権利があるか
    public var hasCustomImages: Bool { hasLifetime || owned.contains(.customImages) }

    /// 弾の演出(1.7.0)を、ステージ作りで選べるか
    public var hasBulletFx: Bool { hasLifetime || owned.contains(.bulletFx) }
    /// 発射台を弾に載せる設定(1.7.0)を、ステージ作りで使えるか
    public var hasCarrier: Bool { hasLifetime || owned.contains(.carrier) }
    /// じぶんの画像を動かせるか(1.7.0)。じぶんの画像そのものを持っていないと使い道がないので、両方要る
    public var hasImageMotion: Bool { hasLifetime || (owned.contains(.imageMotion) && hasCustomImages) }

    /// その商品を買う意味があるか（すでに全部使えるなら false）
    public func canBuy(_ product: Product) -> Bool {
        switch product {
        case .part(let t, let p): return !has(p, of: t)
        case .set(let t): return !ThemePart.allCases.allSatisfy { has($0, of: t) }
        case .shot(let s): return !has(s)
        case .customImages: return !hasCustomImages
        case .pattern(let p): return !has(p)
        case .patternPack: return !Pattern.paid.allSatisfy { has($0) }
        case .patternPack2: return !Pattern.pack2.allSatisfy { has($0) }
        case .patternPack3: return !Pattern.pack3.allSatisfy { has($0) }
        case .patternPack4: return !Pattern.pack4.allSatisfy { has($0) }
        case .patternPack5: return !Pattern.pack5.allSatisfy { has($0) }
        case .bulletFx: return !hasBulletFx
        case .carrier: return !hasCarrier
        case .imageMotion: return !hasImageMotion
        case .bossChase: return !hasBossChase
        case .healShot: return !hasHealShot
        case .bossTalk: return !hasBossTalk
        case .bossLastWords: return !hasBossLastWords
        case .patternMaker: return !hasPatternMaker
        case .emitterSlots(let n): return !owned.contains(.emitterSlots(n)) && emitterLimit < DanmakuConfig.maxEmitters
        case .emitterPack: return emitterLimit < DanmakuConfig.maxEmitters && !hasAnyEmitterSlots
        case .move(let m): return !has(m)
        case .movePack: return !EmitterMove.paid.allSatisfy { has($0) }
        case .boss(let b): return !has(b)
        case .mooks(let m): return !has(m)
        case .ship(let s): return !has(s)
        case .seasonPack(let s): return s.hasPack && !hasAll(of: s)
        case .lifetime: return !hasLifetime
        }
    }
}

/// いま選んでいる組み合わせ。持っていないものを指していたら、標準に戻して使う
public struct Loadout: Equatable, Codable, Sendable {
    public var bullets: Theme = .classic
    public var background: Theme = .classic
    public var ship: Theme = .classic
    public var shot: ShotType = .standard
    /// 自分の画像を使うか(権利があり、画像が登録されているものだけ実際に使われる)
    public var customBoss = false
    public var customBullet = false
    public var customShip = false
    public var customMook = false
    /// 招待のごほうびなどで手に入れた、ドット絵の自機(art/rewards の ID)。見た目だけで、当たり判定は変わらない
    public var shipSkin: String?

    public init() {}

    private enum CodingKeys: String, CodingKey {
        case bullets, background, ship, shot, customBoss, customBullet, customShip, customMook, shipSkin
    }

    /// 古い保存データ(自分の画像の項目がない)も読めるようにする
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        bullets = try c.decodeIfPresent(Theme.self, forKey: .bullets) ?? .classic
        background = try c.decodeIfPresent(Theme.self, forKey: .background) ?? .classic
        ship = try c.decodeIfPresent(Theme.self, forKey: .ship) ?? .classic
        shot = try c.decodeIfPresent(ShotType.self, forKey: .shot) ?? .standard
        customBoss = try c.decodeIfPresent(Bool.self, forKey: .customBoss) ?? false
        customBullet = try c.decodeIfPresent(Bool.self, forKey: .customBullet) ?? false
        customShip = try c.decodeIfPresent(Bool.self, forKey: .customShip) ?? false
        customMook = try c.decodeIfPresent(Bool.self, forKey: .customMook) ?? false
        shipSkin = try c.decodeIfPresent(String.self, forKey: .shipSkin)
    }

    public func theme(for part: ThemePart) -> Theme {
        switch part {
        case .bullets: return bullets
        case .background: return background
        case .ship: return ship
        }
    }

    public mutating func set(_ theme: Theme, for part: ThemePart) {
        switch part {
        case .bullets: bullets = theme
        case .background: background = theme
        case .ship: ship = theme
        }
    }

    /// 持っていないものを標準に置き換えた、実際に使う組み合わせ
    public func effective(_ own: Ownership) -> Loadout {
        var l = self
        for p in ThemePart.allCases where !own.has(p, of: theme(for: p)) { l.set(.classic, for: p) }
        if !own.has(shot) { l.shot = .standard }
        if !own.hasCustomImages { l.customBoss = false; l.customBullet = false; l.customShip = false; l.customMook = false }
        return l
    }
}
