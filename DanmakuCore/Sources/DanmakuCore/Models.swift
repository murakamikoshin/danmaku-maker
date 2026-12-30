import Foundation

/// 論理画面・固定ステップなどの定数
public enum DanmakuConfig {
    public static let formatVersion = 1
    /// このアプリが遊べる内容のレベル(1=1.1.2 まで、2=1.2.0〜の新しいボス、3=1.2.1〜の体当たり・2つの段階、4=1.3.0〜の狙い方・4〜5段階・1UP、
    /// 5=1.4.0〜の竜王、6=1.4.1〜の発射台9〜16個、7=1.4.2〜の弾幕パック3・段階なし/2段階のボス・左右からの弾の高さ、
    /// 8=1.4.3〜の暗い色の弾、9=1.5.0〜のサンタ娘(期間限定のボス)、
    /// 10=1.5.1〜の弾の大きさ・白い弾・画面の外から戻る弾・発射位置のランダム・段階ごとのボスの動き、
    /// 11=1.5.2〜の耐久の段階・8色目と9色目の弾、12=1.5.4〜の逆再生・発射台の動き・1より遅い弾、13=1.5.6〜のボスの「動かない」)。
    /// サーバーが、これより高いレベルのステージに needs を付けたら、遊ばせずにアップデートを案内する
    /// 16=1.7.0〜の段階ごとのボスの位置・ボス戦の撃ち始め・首ふり扇の向き・上の端の反射・光線の太さ・弾に載る発射台・弾幕パック5
    /// 17=1.8.0〜の羊王(2027 年のお正月の期間限定のボス)
    public static let contentLevel = 17
    public static let width = 360.0
    public static let height = 540.0
    /// 固定ステップ（秒）。描画フレームとは無関係に、必ずこの刻みで進める
    public static let step = 1.0 / 120.0
    public static let readySeconds = 1.2
    public static let maxBullets = 1600
    /// 1つのステージ(連戦は1つの場面)の発射台の上限。1.4.0 までは 8(9個目からは古い版では捨てられるので、サーバーが needs: 6 を付ける)、
    /// 1.6.2 までは 16。1.6.3 から、作る人が「発射台を増やす」を買うと 40 まで置ける(遊ぶのは誰でもできる。17個目からは needs: 15)
    public static let maxEmitters = 40
    /// 買わなくても置ける発射台の数(1.6.2 までの上限と同じ)
    public static let freeEmitters = 16
    /// 「発射台を増やす」1つで増える数
    public static let emitterStep = 8
    /// 1.4.0 までの発射台の上限(これを超えると needs: 6)
    public static let legacyMaxEmitters = 8
    /// 追尾弾が曲がり続ける時間(秒)
    public static let homingSeconds = 2.5
    /// ボスの大きさ(0=小 1=中 2=大)ごとの、プレイヤーの弾が当たる半径(論理px)。見た目の大きさも同じ比率で変わる
    public static let bossRadii: [Double] = [17, 24, 34]
    /// ボスの大きさの指定(Stage.bossSize)。0〜2 は小・中・大(上の半径)。10〜44 は、半径そのもの(px)。スライダーで細かく決める
    public static let bossRadiusRange = 10...44
    /// 倒せる雑魚を倒すのに当てる回数の標準(どの撃ち方でも、1発当たるごとに1減る)。作者が 1〜50 回で決められる(Stage.mookHits)
    public static let mookHp = 20
    public static let mookHitsRange = 1...50
    /// キャラクターのボスの大きさ(当たり判定の半径 px)。標準は 40(これまでの大きさ)。絵と技の出る場所も、同じ倍率で変わる
    public static let characterRadiusRange = 20...60
    public static let characterBaseRadius = 40.0
    /// 大きさの指定から、弾が当たる半径(論理px)を出す。範囲外は中
    public static func bossRadius(size: Int) -> Double {
        if bossRadiusRange.contains(size) { return Double(size) }
        return bossRadii[min(max(size, 0), 2)]
    }
    /// 半径(px)から、保存する大きさの指定にする。小・中・大と同じ半径は、これまでの 0・1・2 に戻す(古いアプリでも遊べる)
    public static func bossSize(forRadius px: Int) -> Int {
        let r = min(bossRadiusRange.upperBound, max(bossRadiusRange.lowerBound, px))
        if let i = bossRadii.firstIndex(of: Double(r)) { return i }
        return r
    }
    /// ボス・雑魚の見た目の種類の数(0 は標準)。見た目だけで、計算には関わらない
    public static let enemyLooks = 5
    /// 雑魚の見た目の番号の数(0〜4 は最初から使える図形、5 以降は買うセットの絵。MookPack)
    public static var mookLooks: Int { MookPack.lookCount }
    /// ボスの見た目の番号の数(0〜4 が図形、5 以降が BossCharacter)
    public static var bossLooks: Int { BossCharacter.maxLook + 1 }
    /// 停止弾: 進む秒数 / 止まっている秒数 / 飛び出すときの速さの倍率
    public static let stopGoMove = 0.55
    public static let stopGoHold = 0.6
    public static let stopGoBoost = 1.3
    /// 分裂弾: はじけるまでの秒数 / 散る弾の数 / 散る弾の速さの倍率
    public static let splitAfter = 0.7
    public static let splitCount = 6
    public static let splitSpeed = 0.7
    /// 時差弾: 止まっている秒数
    public static let timedHold = 1.1
    /// チャージビーム: ためる(予告線だけで当たらない)時間と、撃っている(当たる)時間(秒)
    public static let beamCharge = 1.0
    public static let beamFire = 0.5
    /// チャージビームの当たる太さ(光線の中心からの距離の2乗。自機の当たり判定の大きさも含む)
    public static let beamHitRadiusSquared = 81.0
    /// 巨大弾の当たる範囲(中心からの距離の2乗。自機の当たり判定の大きさも含む)と、見た目の半径
    public static let giantHitRadiusSquared = 400.0
    public static let giantDrawRadius = 18.0
    /// ふつうの弾の当たる半径(hitRadiusSquared の平方根)。広さを持つ弾(膨らむ泡など)は、これに広さを足す
    public static let hitRadius = 5.5
    /// 爆風(隕石・地雷の爆発)が当たる時間(秒)。予告のあとに、この間だけ当たる
    public static let blastActive = 0.35
    /// 地雷が爆発したときの、爆風の半径と、散る弾の数
    public static let mineBlastRadius = 30.0
    public static let mineRing = 8
    /// 判定距離の2乗（5.5 未満で被弾）
    public static let hitRadiusSquared = 30.25
    /// スワイプ弾幕のかすり: その弾の当たり判定から、さらにこの距離まで近づいたら 1 かすり(ふつうの弾なら 5.5 + 12.5 = 18px)
    public static let grazeMargin = 12.5
    public static let grazeRadius = hitRadius + grazeMargin
    public static let grazeRadiusSquared = grazeRadius * grazeRadius
}

public enum Pattern: String, Codable, CaseIterable, Sendable {
    // 並びを変えない(乱数シードに順番を使っているので、新しいものは必ず後ろに足す)
    case ring, spiral, aim, rain, sweep
    /// 左の端から、右へ向かって飛んでくる(高さはばらばら)
    case sideL
    /// 右の端から、左へ向かって飛んでくる(高さはばらばら)
    case sideR
    /// 四隅から、自機に向けて扇状に飛んでくる
    case corner
    /// 追尾弾: 自機に向かって曲がりながら飛んでくる(曲がるのは最初の数秒だけ)。課金で作れる(遊ぶのは誰でもできる)
    case homing
    // ここから下も、課金で作れる(遊ぶのは誰でもできる)。並びは変えない
    /// 花: 5枚の花びらの形に広がる輪(花びらの先ほど速い)
    case flower
    /// 星: 5つの角をもつ星の形に広がる輪
    case star
    /// ハート: ハートの形に広がる輪
    case heart
    /// 光線: 自機に向けて、速さの違う弾が一直線に伸びる
    case beam
    /// 十字: 上下左右の4方向に、弾が列になって伸びる
    case cross
    /// 加速弾: ゆっくり出て、どんどん速くなる(自機狙いの扇)
    case accel
    /// 反射弾: 左右の壁で2回はね返る(自機狙いの扇)
    case bounce
    /// 停止弾: 前に進んでぴたっと止まり、少しして自機に向かって飛び出す
    case stopgo
    /// 分裂弾: 少し進むと、小さな弾にはじけて散る
    case split
    /// 時差弾: 輪になったまま止まっていて、合図でいっせいに動き出す
    case timed
    // ここから下は、広告を見て解放するパターン(弾の出し方は AdPatterns.swift。並びは変えない)
    case twinRing, tripleRing, pinwheel, ripple, whirl, slither, curtain, swayFan, drizzle, comet, shotgun, sniper, twinAim, zigzagAim, accelRing, homingRing, bounceRing, freezeRing, shatterRing, pulseRing, freezeCurtain, splitCurtain, wavyRing, petalFan, waveSpiral, tide, ladder, helix, rapidFan, lightRain
    // ここから下は、弾幕作成モード(有料)で自分で描いたパターン。弾の動きは Emitter.path(描いた軌道)に入っている
    case custom
    // ここから下は、あとから足した、広告を見て解放するパターン(乱数シードに順番を使うので、custom より後ろに足す)
    /// チャージビーム: 細い予告線をためてから、太い光線を撃つ
    case chargeBeam
    /// ブーメラン: 弧を描いて、戻ってくる
    case boomerang
    /// 巨大弾: 大きくて当たる範囲も広い弾を、1発ずつ撃つ
    case giantOrb
    /// なぎ払いレーザー: ためてから、光線が首を振って画面をなぎ払う
    case sweepLaser
    // ここから下は、弾幕パック2(課金)だけのパターン(弾の出し方は AdPatterns.swift)
    /// 地雷: ばらまかれて止まり、少しして爆発する(爆風と弾の輪)
    case mine
    /// 隕石: 自機のいる場所に予告の円が出て、そこに大きな衝撃が落ちる
    case meteor
    /// 格子レーザー: 縦と横の光線を、格子の形にためてから撃つ
    case gridLaser
    /// 重力弾: 投げ上げられて、放物線を描いて落ちてくる
    case gravity
    /// 衛星: 発射口のまわりを回ってから、外へ飛び出す
    case orbit
    /// スネーク: 列になって、自機を追いかけてくる
    case snake
    /// 膨らむ泡: ゆっくり進みながら、だんだん大きくなる
    case bubble
    /// 渦巻き: 弾が少しずつ曲がって、渦の腕のように広がる(無料)。
    /// これまでの spiral は放射(ring)と同じ計算だったので、投稿済みのステージの動きを変えないように残し、エディタには出さない
    case swirl
    // ここから下は、堕天使(ボスのキャラクター)だけが使える技。その見た目を選んでいるときだけ、ステージ作りで置ける(遊ぶのは誰でもできる)
    /// 双月「紅き双環」: 両手のオーブから、逆回転の螺旋を撃つ
    case angelTwin
    /// 堕羽「フォールン・フェザー」: 翼から羽の弾を扇状に撃つ。減速して止まり、揺れながら落ちる
    case angelFeather
    /// 輪符「砕けし光輪」: 光輪から破片が輪になって広がり、回ったあと、端から順に自機へ突進する
    case angelHalo
    /// 審判「逆さ十字の裁き」: 胸を中心にした逆さ十字のレーザーが、ためてから回りながら撃たれる
    case angelCross
    /// 終焉「失楽園」: 自機を中心にした弾の輪が閉じてくる。抜け道は1か所だけ
    case angelParadise
    // 九尾の巫女だけが使える技(並びは変えない。足すときは必ず後ろへ)
    /// 狐火「九つの灯」: 九本の尻尾の先に狐火が灯り、順に自機へ飛ぶ
    case kitsuneLanterns
    /// 御札「直角結界」: 御札が輪になって広がり、直角に曲がって格子の結界になる
    case kitsuneBarrier
    /// 狐雨「天気雨」: 空から狐火が降り、自機狙いの御札が混ざる
    case kitsuneSunshower
    /// 鳥居「千本鳥居」: 御札の壁が下りてくる。通り道は1か所
    case kitsuneTorii
    /// 九尾「玉藻の舞」: 九本の尻尾の先から、扇に狐火を撃ち続ける
    case kitsuneDance
    // 雪の女王だけが使える技
    /// 六花「結晶の檻」: 六方向の氷片が、枝分かれして雪の結晶の形に広がる
    case iceCage
    /// 氷柱「アイシクル・フォール」: 画面の上で氷柱が待ち、だんだん速く落ちてくる
    case iceIcicles
    /// 吹雪「ホワイトアウト」: 横風に流される雪の結晶が降り続く
    case iceBlizzard
    /// 凍結「時の氷結」: 氷片の輪が止まって結晶になり、砕けて散る
    case iceFreeze
    /// 氷鏡「ダイヤモンドダスト」: 自機狙いの氷片の扇が、壁で跳ね返る
    case iceMirror
    // 死神だけが使える技
    /// 刈取「三日月の大鎌」: 刃が弧の形に並んで止まり、いっせいに落ちてくる
    case reaperScythe
    /// 魂魄「さまよう魂」: 魂が死神のまわりを回って広がり、自機のほうへ漂ってくる
    case reaperSouls
    /// 鎖「冥府の鎖」: 画面の端から、自機のいた場所へ鎖が伸びる
    case reaperChains
    /// 宣告「デッドライン」: 刃の壁がゆっくり下りてくる。通り道は1か所
    case reaperDeadline
    /// 冥途「三途の渡し」: 魂の流れが、1本ごとに逆向きに流れる
    case reaperRiver
    // 深海の魔女だけが使える技
    /// 深淵「提灯の誘い」: 画面が暗くなり、提灯と自機のまわりしか見えない
    case witchAbyss
    /// 泡沫「膨らむ泡」: 触手の先の泡が膨らみ、弾けて夜光虫が散る
    case witchBubbles
    /// 触手「八腕の抱擁」: 八本の触手から、夜光虫が波打つ列になって伸びる
    case witchTentacles
    /// 渦潮「メイルシュトローム」: 渦の腕が回りながら伸びる
    case witchMaelstrom
    /// 墨「黒潮の帳」: 大きな墨のしずくが落ちて、弾ける
    case witchInk
    // 機神だけが使える技
    /// 照準「コアアイ・ロックオン」: 照準が自機を追って固定され、極太ビームと追尾ミサイル
    case mechLockOn
    /// 弾幕「マイクロミサイル」: 小型ミサイルを上向きにばらまき、自機へ向かって加速する
    case mechMissiles
    /// 掃射「ガトリング・スイープ」: 両肩のキャノンが速い砲弾を連射しながら首を振る
    case mechGatling
    /// 放射「ヘキサ・レーザー」: コアアイから放射状のレーザーがゆっくり回る
    case mechGrid
    /// 制圧「オーバーロード」: 光子弾の輪が加速する
    case mechOverload
    // ぷにまるだけが使える技(通常は「ぷに弾」を落とすだけ。覚醒すると、同じ枠の技が別物になる)
    /// ぽよん(覚醒: 凝視)
    case puniPoyon
    /// ぷにぷにシャワー(覚醒: 螺旋の腕)
    case puniShower
    /// ころころ(覚醒: 歯の環)
    case puniKorokoro
    /// ぷるぷる(覚醒: 二色の眼光)
    case puniPurupuru
    /// おすそわけ(覚醒: 位相のずれ)
    case puniOsusowake
    // 金魚姫だけが使える技
    /// 金魚すくい(覚醒: 群れが増える)
    case hireSukui
    /// ヨーヨー釣り(覚醒: 自機を狙う泡)
    case hireYoyo
    /// 打ち上げ花火(覚醒: 玉が増える)
    case hireHanabi
    /// 波紋(覚醒: 2か所)
    case hireRipple
    /// ぐるぐる回遊(覚醒: 二重の輪)
    case hireKaiyu
    // 竜王(2026-11-17 に追加。DragonMove と同じ並び)
    case dragonBreath, dragonRaid, dragonGale, dragonInhale, dragonGlide, dragonRoar, dragonQuake, dragonTail, dragonRampage, dragonEnd
    // 竜王の、数・速さ・向きなどを自由に決められる技(1.4.0。DragonFreePatterns.swift)
    case dragonWings, dragonGeyser, dragonClaw, dragonTwister, dragonJaws
    // 弾幕パック3(課金。1.4.2 で追加。弾の出し方は Pack3Patterns.swift、サーバーは pack3.ts。並びは変えない)
    case radialLaser, lightning, carpetBomb, dashShot, implode, pincer, whirlwind, bounceBall, needle, trackLaser, blinkShot
    // ノエル(クリスマスの期間限定のボス)だけが使える技(1.5.0)。
    // **技は必ずいちばん後ろに足す**: 並び順の番号(index)がステージのシードの計算に入っているので、途中に足すと、後ろの技を使う既存のステージの弾の出方が変わってしまう(サーバーの PATTERNS と同じ並び)
    /// ひらけ、プレゼント(覚醒: 箱とキャンディが増え、星が残る)
    case santaGift
    /// ジングル・リング(覚醒: 輪が増えて速い)
    case santaBell
    /// キャンディケイン(覚醒: 左右同時)
    case santaCane
    /// ツリーの灯(覚醒: もう1本)
    case santaTree
    /// 真夜中の配達(覚醒: 箱とキャンディが増える)
    case santaDelivery
    // 弾幕パック4(課金。1.6.0 で追加。弾の出し方は Pack4Patterns.swift、サーバーは pack4.ts)。**必ずいちばん後ろに足す**(並びの番号が種に入る)
    /// 警報の豪雨: 自機のいる場所に縦の帯の予告が出て、その帯に弾が一気に降る
    case zoneRain
    /// 包囲網: 自機のまわりに円の予告が出て、円の上の弾が中心へ閉じてくる
    case encircle
    /// スライドレーザー: 縦の光線が、画面の端から横へ動いていく
    case slideLaser
    /// 突き上げ: 画面の下の端から、上へ弾が出てくる
    case uprising
    /// ピンボール: 上下左右の壁で、3回はね返る
    case pinball
    /// ループ弾: 左右の端を越えると、反対の端から出てくる
    case wrapShot
    /// 置き土産: 進んだ跡に、しばらく残る弾を置いていく
    case trailDrop
    /// ステップ弾: 進んでは止まる、をくり返す
    case stepShot
    /// 振り子: 下へ広がりながら、大きく左右に揺れる
    case pendulum
    /// 星座: 画面のあちこちに星が光って止まり、いっせいに飛んでくる
    case constellation
    /// 近接信管: 自機に近づくと、小さな弾の輪にはじける
    case proximity
    // ここから下は、弾幕パック5(1.7.0。課金)だけのパターン(弾の出し方は Pack5Patterns.swift)
    /// 針の輪: 細長い針が、輪になって広がる
    case needleRing
    /// 針の雨: 画面の上で針が並んで止まり、まっすぐ速く落ちてくる
    case needleRain
    /// 追い針: 針が少し進んで止まり、自機のほうへ向き直って飛ぶ
    case needleChase
    /// 針の渦: 逆まわりの2本の渦になって、針を撃ち続ける
    case needleSpiral
    /// 極太ビーム: 自機のほうへ、とても太い光線
    case wideBeam
    /// 並行ビーム: 自機のほうへ、並んだ光線
    case twinBeam
    /// 回転ビーム: 発射口から伸びた光線が、ゆっくり大きくまわる
    case spinBeam
    /// 扇ビーム: 扇の端から順に、光線を撃つ
    case fanBeam
    // ここから下は、羊王(1.8.0。2027 年のお正月の期間限定)だけの技。竜王の大技と同じく、弾を出すだけではない(Sheep.swift。サーバーは sheep.ts)。**必ずいちばん後ろに足す**
    /// 初夢「羊が一匹、羊が二匹」: 子羊の壁が横から走ってくる。柵の所だけ跳び越える
    case sheepCount
    /// 微睡「まどろみの刻」: 毛玉の弾は、自機が動いた分だけ進む。悪夢だけはいつも追ってくる
    case sheepDoze
    /// 夢現「正夢・逆夢」: 昼の弾と夜の弾。当たるのは、いまの時間の色だけ
    case sheepFlip
    /// 雲隠「もこもこ雲海」: ひつじ雲の下を通る弾が見えなくなる
    case sheepClouds
    /// 縁起「一富士二鷹三茄子」: 富士がせり上がり、鷹が急降下、茄子が斜面を転がる
    case sheepOmen
    /// 運試し「おみくじ」: 伏せて入れ替えたくじのうち、自機がいた列のくじで弾幕が決まる
    case sheepKuji
    /// 餅つき「のびる餅」: 2 つに分かれた餅のあいだに、のびた餅(線)が張る
    case sheepMochi
    /// 独楽「喧嘩独楽」: 大きな独楽が壁と独楽どうしではね返る
    case sheepKoma
    /// 毛玉「金羊毛の大玉」: 本体が丸まって、壁から壁へ転がる
    case sheepRoll
    /// 元旦「初日の出」: 羊王の影の中だけが安全
    case sheepDawn

    var index: Int32 { Int32(Pattern.allCases.firstIndex(of: self)!) }

    /// 買わないと、ステージ作りで選べないパターン(遊ぶのは誰でもできる)
    public var isPaid: Bool { Pattern.paid.contains(self) || Pattern.pack2.contains(self) || Pattern.pack3.contains(self) || Pattern.pack4.contains(self) || Pattern.pack5.contains(self) }
    public static let paid: [Pattern] = [.homing, .flower, .star, .heart, .beam, .cross, .accel, .bounce, .stopgo, .split, .timed]
    /// 弾幕パック2のパターンか(買わないと、ステージ作りで選べない)
    public var isPack2: Bool { Pattern.pack2.contains(self) }
    /// 弾幕パック3(1.4.2)のパターン(ショップに出す順)。買わないと、ステージ作りで選べない
    public static let pack3: [Pattern] = [.radialLaser, .lightning, .carpetBomb, .dashShot, .implode, .pincer, .whirlwind, .bounceBall, .needle, .trackLaser, .blinkShot]
    public var isPack3: Bool { Pattern.pack3.contains(self) }
    /// 弾幕パック4(1.6.0)のパターン(ショップに出す順)。買わないと、ステージ作りで選べない
    public static let pack4: [Pattern] = [.zoneRain, .encircle, .slideLaser, .uprising, .pinball, .wrapShot, .trailDrop, .stepShot, .pendulum, .constellation, .proximity]
    public var isPack4: Bool { Pattern.pack4.contains(self) }
    /// 弾幕パック5(1.7.0)のパターン(ショップに出す順)。パックだけで売る(1つずつは売らない)
    public static let pack5: [Pattern] = [.needleRing, .needleRain, .needleChase, .needleSpiral, .wideBeam, .twinBeam, .spinBeam, .fanBeam]
    public var isPack5: Bool { Pattern.pack5.contains(self) }

    /// 堕天使だけが使える技(並びは、出す順)
    public static let fallenAngel: [Pattern] = [.angelFeather, .angelHalo, .angelTwin, .angelCross, .angelParadise]
    /// ボスのキャラクターの専用の技か。その見た目のボスを選んでいるときだけ、ステージに置ける
    public var bossCharacter: BossCharacter? { BossCharacter.allCases.first { Pattern.moves(of: $0).contains(self) } }
    /// 雪の女王だけが使える技(並びは、出す順)
    public static let iceQueen: [Pattern] = [.iceCage, .iceIcicles, .iceBlizzard, .iceFreeze, .iceMirror]
    /// 死神だけが使える技(並びは、出す順)
    public static let reaper: [Pattern] = [.reaperScythe, .reaperSouls, .reaperChains, .reaperDeadline, .reaperRiver]
    /// 深海の魔女だけが使える技(並びは、出す順)
    public static let witch: [Pattern] = [.witchAbyss, .witchBubbles, .witchTentacles, .witchMaelstrom, .witchInk]
    /// 機神だけが使える技(並びは、出す順)
    public static let mech: [Pattern] = [.mechLockOn, .mechMissiles, .mechGatling, .mechGrid, .mechOverload]
    /// ぷにまるだけが使える技(並びは、出す順)
    public static let puni: [Pattern] = [.puniPoyon, .puniShower, .puniKorokoro, .puniPurupuru, .puniOsusowake]
    /// 金魚姫だけが使える技(並びは、出す順)
    public static let hire: [Pattern] = [.hireSukui, .hireYoyo, .hireHanabi, .hireRipple, .hireKaiyu]
    /// ノエルだけが使える技(並びは、出す順)
    public static let santa: [Pattern] = [.santaGift, .santaBell, .santaCane, .santaTree, .santaDelivery]
    /// そのボスの専用の技
    public static func moves(of c: BossCharacter) -> [Pattern] {
        switch c {
        case .fallenAngel: return fallenAngel
        case .kitsune: return kitsune
        case .iceQueen: return iceQueen
        case .reaper: return reaper
        case .witch: return witch
        case .mech: return mech
        case .puni: return puni
        case .hire: return hire
        case .dragon: return dragon + dragonFree
        case .santa: return santa
        case .sheep: return sheep
        }
    }
    /// 九尾の巫女だけが使える技(並びは、出す順)
    public static let kitsune: [Pattern] = [.kitsuneLanterns, .kitsuneBarrier, .kitsuneSunshower, .kitsuneTorii, .kitsuneDance]
}

public enum Mode: String, Codable, Sendable {
    case survive, boss
    /// ダメージ勝負: ボスの HP は無限。制限時間まで生き残り、与えたダメージの合計を競う
    case damage
    /// 連戦: いくつかの場面(ウェーブ)を、順番に進む(中ボス → 雑魚だけ → 大ボス、など)
    case sequence
}

/// ボスを倒したときの演出の種類(演出だけで、計算には関わらない)
public enum DefeatEffect: Int, CaseIterable, Codable, Sendable {
    /// 演出なし
    case none = 0
    /// 爆発: 火花と衝撃波
    case explosion = 1
    /// 花火: カラフルな弾が放射状に広がる
    case fireworks = 2
    /// ハート: ピンクのハートが舞い上がる
    case hearts = 3
    /// 星くず: 金色の星がきらめく
    case stardust = 4

    /// 指定がないときの演出
    public static let standard = DefeatEffect.explosion
}

/// 連戦の1つの場面の種類
public enum WaveKind: String, Codable, Sendable {
    /// ボスなし。決めた時間、生き残る
    case survive
    /// ボスを倒す(制限時間つき)
    case boss
}

/// 連戦の1つの場面。ライフ・HP は、場面をまたいで続く
public struct Wave: Codable, Equatable, Sendable {
    public var kind: WaveKind
    /// 生き残る時間、またはボスの制限時間(秒)
    public var durationSec: Int
    public var bossHp: Int?
    public var bossMove: Int?
    public var emitters: [Emitter]
    /// ボスの場面の開始前に、警告(赤い点滅とサイレン)を出す。演出だけで、計算には関わらない
    public var warning: Bool?
    /// ボスを倒したときの演出(DefeatEffect の番号)。nil は標準(爆発)
    public var defeat: Int?
    /// ボスの大きさ(0=小 1=中 2=大)。nil は中。当たる範囲も変わる
    public var bossSize: Int?
    /// 発射点に、小さな敵(雑魚)の姿を出す大きさ(0=小 1=中 2=大)。nil は出さない。見た目だけで、計算には関わらない
    public var mooks: Int?
    /// 雑魚を倒せるか(自機の弾が当たると体力が減り、倒すとその発射台は撃たなくなる)。雑魚を出すときだけ。nil は倒せない(これまで通り)
    public var mooksBreakable: Bool?
    /// 倒せる雑魚を倒すのに当てる回数(1〜50)。nil は標準(20)。倒せるときだけ
    public var mookHits: Int?
    /// 雑魚を全部倒したら次の場面へ(最後の場面ならクリア)。時間内に倒しきれないと失敗。耐える場面で、倒せる雑魚がいるときだけ
    public var mooksClear: Bool?
    /// ボス・雑魚の見た目(0〜4、nil は標準)。見た目だけ
    public var bossLook: Int?
    public var mookLook: Int?
    /// 覚醒する段階(2 か 3)。その段階になると、ボスが覚醒の演出とともに姿を変える。nil は覚醒しない。ボスの場面だけ
    public var awaken: Int?
    /// ボスの位置(動きの中心。画面の幅・高さに対する割合。x は 0.2〜0.8、y は 0.1〜0.3)。nil は標準(x=0.5, y=0.2)
    public var bossX: Double?
    public var bossY: Double?
    /// ボスの体に自機が触れると、弾に当たったのと同じくダメージを受ける(ライフ・HP が1減り、少しの間無敵)。nil は当たらない(これまで通り)。ボスの場面だけ。1.3.0 から
    public var bodyHit: Bool?
    /// ボスの段階の数(4 か 5)。nil は3段階(これまでと同じ)。ボスの場面だけ。1.3.0 から
    public var phases: Int?
    /// 段階ごとの名前と「必殺技」(見た目だけ。段階の始めに、名前を大きく出す)。nil は付けない。ボスの場面だけ。1.3.0 から
    public var phaseInfo: [PhaseInfo]?
    /// 竜王だけ: 段階ごとの姿(0 通常・1 蒼炎・2 紫電・3 白金。段階1から順に)。技の強さも姿で変わる。nil はすべて通常。1.4.0 から
    public var forms: [Int]?
    /// 竜王だけ: 姿が変わるときのカットイン(画面を横切る帯に、顔と姿の名前)を出さない(true だけ入れる)。nil は出す。見た目だけ。1.4.0 から
    public var noCutIn: Bool?
    /// このボスを倒したときの1UP(1 = 落ちてくるのを拾う、2 = 倒したら自動で)。nil は出さない。最後の場面には付けない。1.3.0 から
    public var oneUp: Int?
    /// 段階ごとのボスの動き(1.5.1。段階1から順に、動きの番号 0〜10。段階の数と同じ長さ)。nil は全部 bossMove。needs: 10
    public var pm: [Int]?
    /// 段階ごとのボスの位置(1.7.0。段階1から順に、x と y の割合。段階の数と同じ長さ。2つそろって)。nil は全部 bossX・bossY。needs: 16
    public var hx: [Double]?
    public var hy: [Double]?
    /// ボス・雑魚の絵だけの動き(1.7.0。EnemyMotion の番号)。当たり判定・撃つ場所は変わらない。nil は動かさない
    public var bmo: Int?
    public var mmo: Int?
    /// 耐久の段階(1.5.2。段階1から順に、耐える秒数。0 はふつうの段階。段階の数と同じ長さ)。nil は全部ふつう。
    /// 耐久の段階では、ボスに攻撃が効かず、決めた秒数がたつと次の段階へ進む(最後の段階なら倒したことになる)。needs: 11
    public var pd: [Int]?
    /// 段階が変わっても、画面の弾を消さない(1.6.0 から。true だけ入れる。ボスの場面だけ)。needs: 14
    public var kb: Bool?
    /// 会話(1.6.0 から。ボスの場面が始まる前に出す。見た目だけで、計算には関わらない)。nil はなし
    public var talk: [TalkLine]?
    /// やられる直前のせりふ(1.6.0 から。ボスの体力が0になったとき、撃破の演出の前に出す。見た目だけ)。nil はなし
    public var dtalk: [TalkLine]?

    /// ボスの段階の数(1〜5)
    public var phaseCount: Int { phases ?? 3 }

    /// 段階ごとの動きを整える。段階の数にそろえ(足りなければ最後の値で埋める)、範囲に収める。全部が標準の動き(base)と同じなら nil
    static func sanitizedPhaseMoves(_ v: [Int]?, phases: Int, base: Int) -> [Int]? {
        guard let v, !v.isEmpty, phases >= 2 else { return nil }
        let f = (0..<phases).map { i in min(max(i < v.count ? v[i] : v[v.count - 1], 0), Simulation.bossMoveCount - 1) }
        return f.allSatisfy { $0 == base } ? nil : f
    }

    /// 段階ごとのボスの位置を整える。段階の数にそろえ(足りなければ最後の値で埋める)、0.05 刻みにする。全部が標準の位置(base)と同じなら nil
    static func sanitizedPhaseHomes(_ xs: [Double]?, _ ys: [Double]?, phases: Int, baseX: Double?, baseY: Double?) -> (x: [Double], y: [Double])? {
        guard let xs, let ys, !xs.isEmpty, !ys.isEmpty, phases >= 2 else { return nil }
        func fix(_ v: [Double], _ lo: Double, _ hi: Double) -> [Double] {
            (0..<phases).map { i in
                let q = i < v.count ? v[i] : v[v.count - 1]
                return (min(hi, max(lo, q.isFinite ? q : lo)) * 20).rounded() / 20
            }
        }
        let fx = fix(xs, 0.2, 0.8), fy = fix(ys, 0.1, 0.3)
        let bx = baseX ?? 0.5, by = baseY ?? 0.2
        return zip(fx, fy).allSatisfy { abs($0 - bx) < 0.001 && abs($1 - by) < 0.001 } ? nil : (fx, fy)
    }

    /// 耐久の秒数の範囲(0 はふつうの段階)
    public static let holdRange = 3...60
    /// 耐久の段階を整える。段階の数にそろえ(足りなければ 0 で埋める)、範囲に収める。全部 0 なら nil。段階が2つ以上のボスだけ
    static func sanitizedPhaseHolds(_ v: [Int]?, phases: Int) -> [Int]? {
        guard let v, !v.isEmpty, phases >= 2 else { return nil }
        let f = (0..<phases).map { i -> Int in
            guard i < v.count, v[i] > 0 else { return 0 }
            return min(max(v[i], holdRange.lowerBound), holdRange.upperBound)
        }
        return f.allSatisfy { $0 == 0 } ? nil : f
    }

    public init(kind: WaveKind, durationSec: Int, bossHp: Int? = nil, bossMove: Int? = nil, emitters: [Emitter], warning: Bool? = nil, defeat: Int? = nil,
                bossSize: Int? = nil, mooks: Int? = nil, bossLook: Int? = nil, mookLook: Int? = nil, awaken: Int? = nil, bossX: Double? = nil, bossY: Double? = nil) {
        self.kind = kind; self.durationSec = durationSec
        self.bossHp = bossHp; self.bossMove = bossMove; self.emitters = emitters; self.warning = warning; self.defeat = defeat
        self.bossSize = bossSize; self.mooks = mooks; self.bossLook = bossLook; self.mookLook = mookLook; self.awaken = awaken
        self.bossX = bossX; self.bossY = bossY
    }

    /// 生き残りの発射台は、開始が制限時間より前で、終わりが開始より後でないと、サーバーが受け付けない。同じ決まりに揃える
    static func fixedTiming(_ list: [Emitter], limit: Int) -> [Emitter] {
        list.map { m in
            var f = m
            f.s = min(f.s, max(0, (Double(limit) - 0.5)))
            f.s = (f.s * 100).rounded() / 100
            f.e = max(f.e, f.s + 0.5)
            f.e = (min(f.e, 180) * 100).rounded() / 100
            if f.e <= f.s { f.s = max(0, f.e - 0.5) }
            return f
        }
    }

    /// 向きを回す角度は、-180〜180 度の整数
    /// キャラクターのボスの専用の技は、そのボスを選んでいるときだけ使える。そうでなければ、ふつうの輪にする
    static func allowedPattern(_ t: Pattern, look: Int?) -> Pattern {
        guard let owner = t.bossCharacter else { return t }
        return look == owner.rawValue ? t : .ring
    }

    static func sanitizedAngle(_ v: Int) -> Int { min(180, max(-180, v)) }

    /// 雑魚の見た目。標準(0)は保存しない。範囲外は標準に戻す
    static func sanitizedLook(_ v: Int?) -> Int? {
        guard let v, (1..<DanmakuConfig.mookLooks).contains(v) else { return nil }
        return v
    }

    /// ボスの見た目(キャラクターを含む)。標準(0)は保存しない。範囲外は標準に戻す
    static func sanitizedBossLook(_ v: Int?) -> Int? {
        guard let v, (1..<DanmakuConfig.bossLooks).contains(v) else { return nil }
        if v >= BossCharacter.firstCharacterLook && BossCharacter.of(look: v) == nil { return nil }
        return v
    }

    /// 覚醒する段階(2 か 3)。それ以外は覚醒しない
    /// ボスの位置の指定を、範囲内の 0.05 刻みに丸める。標準の位置と同じなら保存しない(nil)
    static func sanitizedHome(_ v: Double?, _ lo: Double, _ hi: Double, _ standard: Double) -> Double? {
        guard let v, v.isFinite else { return nil }
        let r = (min(hi, max(lo, v)) * 20).rounded() / 20
        return abs(r - standard) < 0.001 ? nil : r
    }

    /// 覚醒する段階(2〜段階の数)。それ以外は覚醒しない
    /// 竜王の段階ごとの姿。竜王でなければ nil。段階の数にそろえ(足りなければ最後の姿で埋める)、0〜3 に収める。全部 0(通常)なら nil
    static func sanitizedForms(_ v: [Int]?, phases: Int, look: Int?) -> [Int]? {
        guard BossCharacter.isGiant(look: look), let v, !v.isEmpty else { return nil }
        // 段階を増やして足りない分は、直前の段階の姿を引き継ぐ(エディタの表示と同じ)
        let f = (0..<phases).map { i in min(max(i < v.count ? v[i] : v[v.count - 1], 0), 3) }
        return f.allSatisfy { $0 == 0 } ? nil : f
    }

    /// 1(1.6.0 から)は、最初から覚醒している(needs: 14)。段階なし(1段階)のボスでも 1 は選べる
    static func sanitizedAwaken(_ v: Int?, phases: Int = 3) -> Int? {
        guard let v, (1...max(1, phases)).contains(v) else { return nil }
        return v
    }

    /// 段階の数(3〜5)。3(標準)と範囲外は保存しない(nil)
    static func sanitizedPhaseCount(_ v: Int?) -> Int? {
        guard let v, Emitter.phaseCountRange.contains(v), v != 3 else { return nil }
        return v
    }

    /// 前のボスを倒したときの1UP(1 = 落ちてくるのを拾う、2 = 倒したら自動で)。それ以外は出さない
    static func sanitizedOneUp(_ v: Int?) -> Int? { v == 1 || v == 2 ? v : nil }

    /// 中(標準)は保存しない。範囲外は標準に戻す
    static func sanitizedSize(_ v: Int?) -> Int? {
        guard let v else { return nil }
        // 10〜44 は半径(px)。小・中・大と同じ半径は 0・1・2 に戻す。中(標準)は保存しない
        if DanmakuConfig.bossRadiusRange.contains(v) { let s = DanmakuConfig.bossSize(forRadius: v); return s == 1 ? nil : s }
        guard (0...2).contains(v), v != 1 else { return nil }
        return v
    }
    /// キャラクターのボスは、大きさ・動きの設定を使わない(絵と判定が決まっている)ので、保存しない
    /// キャラクターのボスの大きさ(半径 px)。範囲外と標準(40)は保存しない
    static func sanitizedCharacterSize(_ v: Int?) -> Int? {
        guard let v, DanmakuConfig.characterRadiusRange.contains(v), Double(v) != DanmakuConfig.characterBaseRadius else { return nil }
        return v
    }
    static func isCharacter(_ look: Int?) -> Bool { look.flatMap(BossCharacter.of(look:)) != nil }
    static func sanitizedMooks(_ v: Int?) -> Int? {
        guard let v, (0...2).contains(v) else { return nil }
        return v
    }
    /// 「雑魚を全部倒したら次へ」を使えるか: 耐える場面で、倒せる雑魚が1体以上いる
    static func canClearByMooks(survive: Bool, breakable: Bool, emitters: [Emitter]) -> Bool {
        survive && breakable && emitters.contains { Simulation.hasMook($0, boss: false) }
    }
    /// 雑魚を倒すのに当てる回数。範囲に収め、標準(20)なら nil
    static func sanitizedMookHits(_ v: Int?) -> Int? {
        guard let v else { return nil }
        let r = DanmakuConfig.mookHitsRange
        let c = min(max(v, r.lowerBound), r.upperBound)
        return c == DanmakuConfig.mookHp ? nil : c
    }

    /// 実際に使う撃破の演出
    public var defeatEffect: DefeatEffect { defeat.flatMap(DefeatEffect.init(rawValue:)) ?? .standard }

    public static let surviveDurations = [10, 20, 30, 45, 60, 90, 120]
    public static let bossDurations = [30, 60, 90, 120, 180]
    public static let maxWaves = 6
    /// 場面と場面の間(画面の弾を消して、次の準備をする)の長さ(秒)
    public static let intermissionSeconds = 1.5
    /// 場面の切り替えにかかる時間を、制限時間の計算に入れるときの長さ(整数の秒)
    public static let intermissionBudget = 2

    /// 標準(爆発)と同じ指定は保存しない。範囲外は標準に戻す
    static func sanitizedDefeat(_ d: Int?) -> Int? {
        guard let d, let e = DefeatEffect(rawValue: d), e != .standard else { return nil }
        return d
    }

    func sanitized() -> Wave {
        func clamp(_ v: Double, _ lo: Double, _ hi: Double) -> Double { min(hi, max(lo, v.isFinite ? v : 0)) }
        func r2(_ v: Double) -> Double { (v * 100).rounded() / 100 }
        let isBoss = kind == .boss
        let allowed = isBoss ? Wave.bossDurations : Wave.surviveDurations
        let d = allowed.contains(durationSec) ? durationSec : (isBoss ? 60 : 20)
        let hp = isBoss ? Int((clamp(Double(bossHp ?? 400), 100, 1000) / Double(Stage.bossHpStep)).rounded()) * Stage.bossHpStep : nil
        let look = isBoss ? Wave.sanitizedBossLook(bossLook) : nil
        let mv = isBoss ? Int(clamp(Double(bossMove ?? 0), 0, Double(Simulation.bossMoveCount - 1)).rounded()) : nil
        let nPh = isBoss ? (Wave.sanitizedPhaseCount(phases) ?? 3) : 3
        var ems = emitters.prefix(DanmakuConfig.maxEmitters).map { m in
            Emitter(t: Wave.allowedPattern(m.t, look: look),
                    x: r2(clamp(m.x, 0, 1)), y: r2(clamp(m.y, 0, Emitter.maxY)),
                    s: r2(clamp(m.s, 0, 180)), e: r2(clamp(m.e, 0, 180)),
                    i: r2(clamp(m.i, 0.05, Emitter.maxInterval)), c: Int(clamp(Double(m.c), 1, Double(Emitter.maxCount))),
                    v: r2(clamp(m.v.isFinite ? m.v : 1, Emitter.speedRange.lowerBound, Emitter.speedRange.upperBound)), r: clamp(m.r, -90, 90).rounded(),
                    k: Int(clamp(Double(m.k), 0, Double(Emitter.lastColor))), ph: isBoss ? Emitter.sanitizedPhase(m.ph, count: nPh) : 0,
                    p: isBoss && m.p == 1 ? 1 : 0,
                    a: m.canRotate ? Wave.sanitizedAngle(m.a) : 0,
                    path: m.t == .custom ? PathData.sanitized(m.path) : nil,
                    sh: Emitter.sanitizedShape(m.sh), mir: m.mir == 1 ? 1 : nil, aim: Emitter.sanitizedAim(m.aim, pattern: Wave.allowedPattern(m.t, look: look)),
                    yr: Emitter.sanitizedHeightRange(m.yr, pattern: Wave.allowedPattern(m.t, look: look)),
                    sz: m.sz, om: m.om, jr: m.jr,
                    bc: Emitter.beamPatterns.contains(m.t) ? m.bc : nil, bf: Emitter.beamPatterns.contains(m.t) ? m.bf : nil,
                    rv: m.rv, mv: !isBoss || m.p == 1 ? m.mv : nil, mw: m.mw, mt: m.mt,
                    bn: m.bn, bo: m.bo, bb: m.bb, hl: Emitter.healPatternOK(m.t) ? m.hl : nil, gz: m.gz, gt: m.gt,
                    mr: m.mr, ma: m.ma, bk: m.bk, cv: m.cv, ow: m.ow, fo: m.fo,
                    bs: isBoss ? m.bs : nil, ub: m.ub, bw: m.bw, cr: m.cr, fx: m.fx)
        }
        ems = Emitter.fixedRiders(ems)
        var out = Wave(kind: kind, durationSec: d, bossHp: hp, bossMove: mv, emitters: isBoss ? Array(ems) : Wave.fixedTiming(Array(ems), limit: d), warning: (isBoss && warning == true) ? true : nil,
                    defeat: isBoss ? Wave.sanitizedDefeat(defeat) : nil,
                    bossSize: isBoss ? (Wave.isCharacter(look) ? Wave.sanitizedCharacterSize(bossSize) : Wave.sanitizedSize(bossSize)) : nil, mooks: Wave.sanitizedMooks(mooks),
                    bossLook: look, mookLook: mooks == nil ? nil : Wave.sanitizedLook(mookLook),
                    awaken: isBoss ? Wave.sanitizedAwaken(awaken, phases: nPh) : nil,
                    bossX: isBoss ? Wave.sanitizedHome(bossX, 0.2, 0.8, 0.5) : nil,
                    bossY: isBoss ? Wave.sanitizedHome(bossY, 0.1, 0.3, 0.2) : nil)
        out.mooksBreakable = (out.mooks != nil && mooksBreakable == true) ? true : nil
        out.mookHits = out.mooksBreakable == true ? Wave.sanitizedMookHits(mookHits) : nil
        out.mooksClear = (mooksClear == true && Wave.canClearByMooks(survive: kind == .survive, breakable: out.mooksBreakable == true, emitters: out.emitters)) ? true : nil
        out.bodyHit = (isBoss && bodyHit == true) ? true : nil
        out.phases = isBoss ? Wave.sanitizedPhaseCount(phases) : nil
        out.phaseInfo = isBoss ? PhaseInfo.sanitized(phaseInfo, count: nPh) : nil
        out.oneUp = isBoss ? Wave.sanitizedOneUp(oneUp) : nil
        out.forms = isBoss ? Wave.sanitizedForms(forms, phases: nPh, look: look) : nil
        out.pm = isBoss ? Wave.sanitizedPhaseMoves(pm, phases: nPh, base: mv ?? 0) : nil
        out.pd = isBoss ? Wave.sanitizedPhaseHolds(pd, phases: nPh) : nil
        if isBoss, let q = Wave.sanitizedPhaseHomes(hx, hy, phases: nPh, baseX: out.bossX, baseY: out.bossY) { out.hx = q.x; out.hy = q.y }
        out.bmo = isBoss ? EnemyMotion.sanitized(bmo) : nil
        out.mmo = out.mooks == nil ? nil : EnemyMotion.sanitized(mmo)
        out.noCutIn = (isBoss && BossCharacter.isGiant(look: look) && noCutIn == true) ? true : nil
        out.kb = isBoss && kb == true ? true : nil
        out.talk = isBoss ? TalkLine.sanitized(talk) : nil
        out.dtalk = isBoss ? TalkLine.sanitized(dtalk) : nil
        if out.forms != nil || BossCharacter.isGiant(look: look) { out.awaken = nil }
        return out
    }
}

/// 会話の1行(1.6.0)。ボスの場面が始まる前に、画面の下に順に出す。見た目だけで、計算・ランキングには関わらない
public struct TalkLine: Codable, Equatable, Sendable {
    /// 話す側: 0 = ボス(上に出す)、1 = 自機(下に出す)
    public var w: Int
    /// 話す人の名前(10文字まで)。nil は名前を出さない
    public var n: String?
    /// せりふ(1〜60文字。改行は1つまで)
    public var x: String
    public init(w: Int, n: String? = nil, x: String) { self.w = w; self.n = n; self.x = x }

    public static let maxLines = 12
    public static let maxName = 10
    public static let maxText = 60

    /// 長さはサーバーと同じく、文字の部品(Unicode のコードポイント)で数える
    static func cut(_ v: String, _ n: Int) -> String {
        var scalars = String.UnicodeScalarView()
        scalars.append(contentsOf: v.unicodeScalars.prefix(n))
        return String(scalars)
    }
    /// 名前: 改行は空白に、前後の空白を除き、10文字まで。空なら nil
    public static func sanitizedName(_ v: String?) -> String? {
        guard let v else { return nil }
        let one = v.replacingOccurrences(of: "\r", with: " ").replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
        let c = cut(one, maxName).trimmingCharacters(in: .whitespaces)
        return c.isEmpty ? nil : c
    }
    /// せりふ: \r は除き、改行は最初の1つだけ残す(2つめからは空白)。前後の空白・改行を除き、60文字まで。空なら nil
    public static func sanitizedText(_ v: String) -> String? {
        var t = v.replacingOccurrences(of: "\r", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        if let first = t.firstIndex(of: "\n") {
            let head = t[...first]
            let tail = t[t.index(after: first)...].replacingOccurrences(of: "\n", with: " ")
            t = String(head) + tail
        }
        let c = cut(t, maxText).trimmingCharacters(in: .whitespacesAndNewlines)
        return c.isEmpty ? nil : c
    }
    /// 空のせりふは捨て、12行まで。何も残らなければ nil
    public static func sanitized(_ list: [TalkLine]?) -> [TalkLine]? {
        guard let list else { return nil }
        let out = list.compactMap { l -> TalkLine? in
            guard let x = sanitizedText(l.x) else { return nil }
            return TalkLine(w: l.w == 1 ? 1 : 0, n: sanitizedName(l.n), x: x)
        }
        return out.isEmpty ? nil : Array(out.prefix(maxLines))
    }
}

/// ボスの段階ごとの名前と「必殺技」。見た目だけで、計算には関わらない(段階の始めに名前を大きく出す)
public struct PhaseInfo: Codable, Equatable, Sendable {
    /// 段階の名前(16文字まで)。nil は「第N段階」
    public var n: String?
    /// 必殺技か(名前を、必殺技の演出で出す)
    public var sp: Bool?
    /// 必殺技の演出の種類(1 = 一文字ずつ、2 = 魔法陣。nil は帯のカットイン)。必殺技のときだけ入れる。見た目だけ。1.4.0 から
    /// (古い版は、この項目を読み飛ばして、その版の演出で出す)
    public var fx: Int?
    /// 必殺技の効果音(1 一閃・2 轟・3 覚醒・4 和・5 禍・6 きらめき・7 爆発)。nil は鳴らさない。
    /// 必殺技のときだけ入れる。見た目(音)だけ。1.4.0 から
    public var se: Int?
    /// 名前を出さない(必殺技でない段階だけ。金色の帯を出さない)。見た目だけで、段階の変わり目の間は変わらない。1.4.0 から
    /// (古い版は、この項目を読み飛ばして、金色の帯で出す)
    public var h: Bool?
    public init(n: String? = nil, sp: Bool? = nil, fx: Int? = nil, se: Int? = nil, h: Bool? = nil) { self.n = n; self.sp = sp; self.fx = fx; self.se = se; self.h = h }

    public static let maxName = 16
    /// 選べる演出の番号(0 は帯のカットイン。保存するときは入れない)
    public static let fxRange = 0...2
    /// 選べる効果音の番号(0 は鳴らさない。保存するときは入れない)
    public static let seRange = 1...7

    /// 名前を整える: 改行は空白に、前後の空白を除き、16文字まで。空なら nil
    public static func sanitizedName(_ v: String?) -> String? {
        guard let v else { return nil }
        let one = v.replacingOccurrences(of: "\r", with: " ").replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
        // 長さはサーバーと同じく、文字の部品(Unicode のコードポイント)で数える
        var scalars = String.UnicodeScalarView()
        scalars.append(contentsOf: one.unicodeScalars.prefix(maxName))
        let cut = String(scalars).trimmingCharacters(in: .whitespaces)
        return cut.isEmpty ? nil : cut
    }

    /// 段階の数にそろえる(足りない分は空、多い分は捨てる)。何も付いていなければ nil
    public static func sanitized(_ list: [PhaseInfo]?, count: Int) -> [PhaseInfo]? {
        guard let list else { return nil }
        let out = (0..<count).map { i -> PhaseInfo in
            let raw = i < list.count ? list[i] : PhaseInfo()
            let sp = raw.sp == true
            let fx = raw.fx.flatMap { sp && $0 != 0 && fxRange.contains($0) ? $0 : nil }
            let se = raw.se.flatMap { sp && seRange.contains($0) ? $0 : nil }
            return PhaseInfo(n: sanitizedName(raw.n), sp: sp ? true : nil, fx: fx, se: se, h: !sp && raw.h == true ? true : nil)
        }
        return out.contains { $0.n != nil || $0.sp != nil || $0.h != nil } ? out : nil
    }
}

/// 自機の耐久の決め方
public enum LifeMode: String, Codable, CaseIterable, Sendable {
    /// ライフ制: 当たるとライフが1つ減り、少しの間無敵になる。0になったら失敗
    case lives
    /// HP 制: 弾に当たるたびに HP が1減り、当たった弾は消える(無敵時間なし)。0になったら失敗
    case hp
}

/// 発射台。キー名は SPEC 7章（試作のステージ形式）と同じ
public struct Emitter: Codable, Equatable, Sendable {

    public var t: Pattern
    public var x: Double
    public var y: Double
    public var s: Double
    public var e: Double
    public var i: Double
    public var c: Int
    public var v: Double
    public var r: Double
    public var k: Int
    public var ph: Int
    /// 出す場所(ボス戦・ダメージ勝負だけ): 0 = ボスの位置(これまでと同じ)、1 = x, y で決めた場所
    public var p: Int
    /// パターン全体の向きを、時計回りに回す角度(度)。0 は、これまでと同じ(データに入れない)。輪・自機狙い・形・十字などに効く
    public var a: Int
    /// 弾幕作成モードで描いた軌道(t == .custom のときだけ)。発射位置を原点にした (x, y) を、PathData.step 秒ごとに並べたもの [x0, y0, x1, y1, ...]
    public var path: [Double]?
    /// 弾の見た目(見た目だけ。当たる範囲や動きは変わらない): nil はパターンの標準、1 は「くの字」(ブーメランの形)、2 は丸
    public var sh: Int?
    /// 左右反転(線対称): 1 で、発射位置・弾の向き・回る向きを、画面の左右で反転して撃つ。nil は反転しない
    public var mir: Int?
    /// 狙い方(1.3.0 から): nil = 自機狙い(これまでと同じ)、1 = 固定(自機を見ずに、真下へ向けて撃つ。向きは a で回す)、
    /// 2 = ランダム(撃つたびに、ばらばらの場所を狙う。雨などの散らばりも変わる)。ランダムの並びは、同じ月のあいだは毎回同じで、月ごとに変わる
    public var aim: Int?
    /// 左から・右から(sideL / sideR)の、弾が出る高さの範囲(1.4.2 から): nil = 標準(画面の上から 78% まで)、1 = 画面全体、2 = 下半分。
    /// 1・2 のステージは needs: 7(古い版では標準の高さになってしまう)
    public var yr: Int?
    /// 弾の大きさ(%。1.5.1 から): nil = 100(これまでと同じ)。50〜300 の 10 刻み。当たる広さ・かする広さ・光線の太さも同じ倍率で変わる。needs: 10
    public var sz: Int?
    /// 画面の外へ出た弾を、すぐ消さない(1.5.1 から): 1 = 画面の端から Emitter.wideMargin px 離れるまで残す(曲がって戻ってくる弾のため)。needs: 10
    public var om: Int?
    /// 発射位置を、撃つたびにランダムにずらす半径(px。1.5.1 から): nil = ずらさない。10〜150 の 10 刻み。ボスの位置・決めた場所のまわりに散らす。needs: 10
    public var jr: Int?
    /// 光線(レーザー)の、予告線が出てから撃つまでの秒数(1.5.2 から): nil = 1 秒(これまでと同じ)。0.3〜3 の 0.1 刻み。needs: 11
    public var bc: Double?
    /// 光線を撃っている秒数(1.5.2 から): nil = パターンの標準。0.1〜3 の 0.1 刻み。needs: 11
    public var bf: Double?
    /// 発射台の名前(1.5.2。作る人のメモ。下書きにだけ残り、sanitized() で外れるので、遊ぶステージや投稿には入らない)
    public var nm: String?
    /// 逆再生(1.5.4 から): 1 = 弾が画面の端から、発射台へ向かって戻ってきて消える。needs: 12
    public var rv: Int?
    /// 発射台の動き(1.5.4 から。EmitterMove の番号): nil = 動かない。決めた場所から撃つ発射台だけ。needs: 12
    public var mv: Int?
    /// 動く幅(px。1.5.4 から): nil = Emitter.moveWidthDefault。10〜150 の 10 刻み
    public var mw: Int?
    /// 動きの1周の秒数(1.5.4 から): nil = Emitter.movePeriodDefault。1〜10 の 0.5 刻み
    public var mt: Double?
    /// 撃つ秒と止める秒(1.6.0 から。2つそろって使う): 開始(s)から数えて、bn 秒撃って bo 秒休む、をくり返す。0.5〜30 の 0.5 刻み。needs: 14
    public var bn: Double?
    public var bo: Double?
    /// はね返る弾が、画面の下の端でもはね返る(1.6.0 から。1 だけ)。はね返る回数は左右と同じ数を使う。needs: 14
    public var bb: Int?
    /// 回復の弾(1.6.0 から。1 だけ。有料): この発射台の弾は、自機が触れると消えて、ライフ・HP が1回復する(最初の数まで)。当たってもやられない。needs: 14
    public var hl: Int?
    /// だんだん大きく・小さく(1.6.0 から。膨らむ泡を持つ人の特典): 弾の大きさが、撃ってから gt 秒かけて gz % になる。
    /// 0〜300 の 10 刻み(0 は消えてなくなる)。gt は 0.5〜10 の 0.5 刻み(nil は 2 秒)。needs: 14
    public var gz: Int?
    public var gt: Double?
    /// 動きの向きを反対にする(1.6.3 から。1 だけ)。左右の往復は左から、上下は上から、円・8の字は反対まわり。needs: 15
    public var mr: Int?
    /// 動き始めの位置(度。1.6.3 から): 0〜345 の 15 刻み(0 は入れない)。1周のうちの、どこから動き始めるか(円なら周り始めの角度)。needs: 15
    public var ma: Int?
    /// はじける数(1.6.3 から): 分裂・地雷・近接信管などが、はじけて出す弾の数。2〜24(nil はパターンの標準)。needs: 15
    public var bk: Int?
    /// 曲がり具合(%。1.6.3 から): うずまき玉・三連輪・ブーメランの、曲がる強さ。0〜300 の 10 刻み(100 は入れない)。needs: 15
    public var cv: Int?
    /// 円の広さ(%。1.6.3 から): 衛星・つむじ風の、弾が作る円の半径。30〜300 の 10 刻み(100 は入れない)。needs: 15
    public var ow: Int?
    /// 衛星が、動く発射台・ボスについていく(1.6.3 から。1 だけ)。まわっている間だけついていき、飛び出したあとは離れる。needs: 15
    public var fo: Int?
    // 1.7.0
    /// ボス戦の撃ち始め(秒): 段階が始まって(名前の帯が消えて)から、撃ち始めるまで。0.5〜60 の 0.5 刻み(nil はすぐ撃つ)。ボスの場面だけ。needs: 16
    public var bs: Double?
    /// はね返る弾が、画面の上の端でもはね返る(1 だけ)。はね返る回数は左右と同じ数を使う。needs: 16
    public var ub: Int?
    /// 光線の太さ(%): 30〜400 の 10 刻み(100 は入れない)。光線を撃つパターンだけ。needs: 16
    public var bw: Int?
    /// 弾に載る発射台(有料): 同じ場面の、何番目(1 から)の発射台の弾に載るか。載った発射台は、その弾の一つひとつから、間隔ごとに撃つ。
    /// 載る先は、ほかの弾に載っていない発射台だけ(1段だけ)。needs: 16
    public var cr: Int?
    /// 弾の演出(有料。見た目だけ): BulletFx の組み合わせ。計算には関わらない
    public var fx: Int?
    /// 編集のロック(作る人のメモ。nm と同じく下書きにだけ残り、sanitized() で外れる): 動かさない項目の名前。"all" は発射台まるごと
    public var lk: [String]?

    public init(t: Pattern, x: Double = 0.5, y: Double = 0.2, s: Double = 0, e: Double = 30,
                i: Double = 1, c: Int = 16, v: Double = 2, r: Double = 0, k: Int = 0, ph: Int = 0, p: Int = 0, a: Int = 0, path: [Double]? = nil, sh: Int? = nil, mir: Int? = nil, aim: Int? = nil, yr: Int? = nil,
                sz: Int? = nil, om: Int? = nil, jr: Int? = nil, bc: Double? = nil, bf: Double? = nil,
                rv: Int? = nil, mv: Int? = nil, mw: Int? = nil, mt: Double? = nil,
                bn: Double? = nil, bo: Double? = nil, bb: Int? = nil, hl: Int? = nil, gz: Int? = nil, gt: Double? = nil,
                mr: Int? = nil, ma: Int? = nil, bk: Int? = nil, cv: Int? = nil, ow: Int? = nil, fo: Int? = nil,
                bs: Double? = nil, ub: Int? = nil, bw: Int? = nil, cr: Int? = nil, fx: Int? = nil) {
        self.t = t; self.x = x; self.y = y; self.s = s; self.e = e
        self.i = i; self.c = c; self.v = v; self.r = r; self.k = k; self.ph = ph; self.p = p; self.a = a
        self.path = path
        self.sh = sh
        self.mir = mir
        self.aim = aim
        self.yr = yr
        // 竜王の大技は、弾の設定を使わない。位置を使わないパターンは、ずらさない(どちらも、入れても効かないので入れない)
        let free = !t.isGiantMove
        self.sz = free ? Emitter.sanitizedSize(sz) : nil
        self.om = free && om == 1 ? 1 : nil
        self.jr = free && !Emitter.positionless.contains(t) ? Emitter.sanitizedJitter(jr) : nil
        self.bc = free ? Emitter.sanitizedBeamCharge(bc) : nil
        self.bf = free ? Emitter.sanitizedBeamFire(bf) : nil
        self.rv = free && rv == 1 ? 1 : nil
        let move = free && !Emitter.positionless.contains(t) ? EmitterMove.sanitized(mv) : nil
        self.mv = move
        self.mw = move == nil ? nil : Emitter.sanitizedMoveWidth(mw)
        self.mt = move == nil ? nil : Emitter.sanitizedMovePeriod(mt)
        let burst = free ? Emitter.sanitizedBurst(bn, bo) : nil
        self.bn = burst?.on; self.bo = burst?.off
        self.bb = free && bb == 1 ? 1 : nil
        self.hl = free && hl == 1 ? 1 : nil
        self.gz = free ? Emitter.sanitizedGrowSize(gz) : nil
        self.gt = self.gz == nil ? nil : Emitter.sanitizedGrowTime(gt)
        // 1.6.3: 動きの向き・動き始めの位置(動く発射台だけ。自機を追うには効かない)、はじける数・曲がり具合・円の広さ・衛星がついていく(効くパターンだけ)
        let kind = move.flatMap(EmitterMove.init(rawValue:))
        let turns = kind != nil && kind != .chase
        self.mr = turns && mr == 1 ? 1 : nil
        self.ma = turns ? Emitter.sanitizedMoveAngle(ma) : nil
        self.bk = free && Emitter.burstPatterns.contains(t) ? Emitter.sanitizedBurstCount(bk) : nil
        self.cv = free && Emitter.curvePatterns.contains(t) ? Emitter.sanitizedCurve(cv) : nil
        self.ow = free && Emitter.ringPatterns.contains(t) ? Emitter.sanitizedRingSize(ow) : nil
        self.fo = free && t == .orbit && fo == 1 ? 1 : nil
        // 1.7.0
        self.bs = Emitter.sanitizedBossStart(bs)
        self.ub = ub == 1 && free && Emitter.bouncePatterns.contains(t) ? 1 : nil   // 一覧は撃たせて調べるので、先に ub を見る(調べる途中でまた一覧を使わないように)
        self.bw = bw != nil && free && Emitter.beamPatterns.contains(t) ? Emitter.sanitizedBeamWidth(bw) : nil
        self.cr = Emitter.canRide(t) ? cr.flatMap { (1...DanmakuConfig.maxEmitters).contains($0) ? $0 : nil } : nil
        self.fx = free ? BulletFx.sanitized(fx) : nil
        // 載った発射台は、自分の場所を持たない
        if self.cr != nil { self.mv = nil; self.mw = nil; self.mt = nil; self.mr = nil; self.ma = nil; self.fo = nil }
    }

    // MARK: 1.7.0 の設定

    /// ボス戦の撃ち始め(秒)の範囲。0.5 刻み。0 はすぐ撃つ(保存しない)
    public static let bossStartRange = 0.0...60.0
    public static func sanitizedBossStart(_ v: Double?) -> Double? {
        guard let v, v.isFinite else { return nil }
        let r = (min(max(v, bossStartRange.lowerBound), bossStartRange.upperBound) * 2).rounded() / 2
        return r == 0 ? nil : r
    }
    /// 光線の太さ(%)の範囲。100 は標準(保存しない)
    public static let beamWidthRange = 30...400
    public static func sanitizedBeamWidth(_ v: Int?) -> Int? {
        guard let v else { return nil }
        let r = Int((Double(min(max(v, beamWidthRange.lowerBound), beamWidthRange.upperBound)) / 10).rounded()) * 10
        return r == 100 ? nil : r
    }
    /// 弾に載せられるパターンか(画面の端から出るもの・竜王の大技は、載せても場所が変わらないので除く)
    public static func canRide(_ t: Pattern) -> Bool { !t.isGiantMove && !positionless.contains(t) }
    /// ほかの発射台を載せられるパターンか(光線・爆風のように、飛んでいかないものは除く)
    public static func canCarry(_ t: Pattern) -> Bool { !t.isGiantMove && !beamPatterns.contains(t) && t.bossCharacter != .dragon && ![.meteor, .carpetBomb, .mine].contains(t) }
    /// 場面の発射台を並べて、弾に載る設定を整える: 範囲の外・自分自身・載せられない発射台・載っている発射台に載るもの・段階や場所を持つ設定は外す
    static func fixedRiders(_ list: [Emitter]) -> [Emitter] {
        list.enumerated().map { i, m in
            guard let cr = m.cr else { return m }
            var f = m
            if cr < 1 || cr > list.count || cr - 1 == i || list[cr - 1].cr != nil || !canCarry(list[cr - 1].t) || !canRide(m.t) { f.cr = nil }
            return f
        }
    }
    /// 発射台 index を消したあとに、弾に載る設定の番号を詰める(消した発射台に載っていたものは、外す)。list は消したあとの並び
    public static func ridersAfterRemoving(_ list: [Emitter], removed index: Int) -> [Emitter] {
        list.map { m in
            guard let cr = m.cr else { return m }
            var f = m
            if cr - 1 == index { f.cr = nil } else if cr - 1 > index { f.cr = cr - 1 }
            return f
        }
    }
    /// 1.7.0 の新しい設定を使っているか(使っていれば needs: 16。見た目だけの fx は数えない)
    public var uses170: Bool { bs != nil || ub != nil || bw != nil || cr != nil || t.isPack5 || (t == .sweep && a != 0) }

    // MARK: 1.6.3 の設定

    /// 発射台の縦の位置の上限(1.6.3 から画面の下の端まで。それまでは 0.6。0.6 より下は needs: 15)
    public static let maxY = 1.0
    public static let legacyMaxY = 0.6
    /// 1回に撃つ数の上限(1.6.3 から 72。それまでは 36。36 より多いものは needs: 15)
    public static let maxCount = 72
    public static let legacyMaxCount = 36
    /// 動き始めの位置(度)の刻み
    public static let moveAngleStep = 15
    public static func sanitizedMoveAngle(_ v: Int?) -> Int? {
        guard let v else { return nil }
        let r = ((Int((Double(v) / Double(moveAngleStep)).rounded()) * moveAngleStep) % 360 + 360) % 360
        return r == 0 ? nil : r
    }
    /// はじける数の範囲
    public static let burstCountRange = 2...24
    public static func sanitizedBurstCount(_ v: Int?) -> Int? {
        guard let v else { return nil }
        return min(max(v, burstCountRange.lowerBound), burstCountRange.upperBound)
    }
    /// 曲がり具合(%)の範囲。100 は標準(保存しない)
    public static let curveRange = 0...300
    public static func sanitizedCurve(_ v: Int?) -> Int? {
        guard let v else { return nil }
        let r = Int((Double(min(max(v, curveRange.lowerBound), curveRange.upperBound)) / 10).rounded()) * 10
        return r == 100 ? nil : r
    }
    /// 円の広さ(%)の範囲。100 は標準(保存しない)
    public static let ringSizeRange = 30...300
    public static func sanitizedRingSize(_ v: Int?) -> Int? {
        guard let v else { return nil }
        let r = Int((Double(min(max(v, ringSizeRange.lowerBound), ringSizeRange.upperBound)) / 10).rounded()) * 10
        return r == 100 ? nil : r
    }
    /// はじける数を決められるパターン(分裂・地雷・近接信管など。はじけて弾の輪を出すもの)。サーバーの BURST_PATTERNS と同じ
    public static let burstPatterns: Set<Pattern> = [.split, .shatterRing, .splitCurtain, .mine, .proximity]
    /// はじける数の標準(パターンごと。地雷は 8、近接信管・分裂は 6)
    public static func defaultBurstCount(_ t: Pattern) -> Int {
        switch t {
        case .mine: return DanmakuConfig.mineRing
        case .proximity: return Bullet.proximityCount
        default: return DanmakuConfig.splitCount
        }
    }
    /// 曲がり具合を決められるパターン(弾の出し方の表で、カーブするもの)。サーバーの CURVE_PATTERNS と同じ
    public static let curvePatterns: Set<Pattern> = [.tripleRing, .boomerang, .swirl]
    /// 円の広さを決められるパターン(衛星・つむじ風)
    public static let ringPatterns: Set<Pattern> = [.orbit, .whirlwind]
    /// 1.6.3 の新しい設定・広げた範囲を使っているか(使っていれば needs: 15)
    public var uses163: Bool {
        mr != nil || ma != nil || bk != nil || cv != nil || ow != nil || fo != nil || mv == EmitterMove.spiral.rawValue
            || y > Emitter.legacyMaxY + 1e-9 || c > Emitter.legacyMaxCount
    }

    /// 撃つ秒・止める秒の範囲(0.5 刻み)
    public static let burstRange = 0.5...30.0
    public static func sanitizedBurst(_ on: Double?, _ off: Double?) -> (on: Double, off: Double)? {
        guard let on, let off, on.isFinite, off.isFinite else { return nil }
        func c(_ v: Double) -> Double { (min(max(v, burstRange.lowerBound), burstRange.upperBound) * 2).rounded() / 2 }
        return (c(on), c(off))
    }
    /// 撃つ・止めるをくり返す発射台で、時刻 t(場面の経過秒)が止める時間にあたるなら、次に撃ち始める時刻。撃つ時間なら nil。
    /// 開始(s)から数える。ゲーム・見本・サーバー(fullsim.ts の burstResume)で同じ式
    public static func burstResume(_ m: Emitter, at t: Double) -> Double? {
        guard let on = m.bn, let off = m.bo else { return nil }
        let cyc = on + off
        let u = t - m.s
        if u < 0 { return nil }
        // 小数の誤差で、撃ち始めの時刻ちょうどが「前の周の止める時間」に見えないよう、わずかに足して周を数える
        let k = ((u + 1e-9) / cyc).rounded(.down)
        let f = u - k * cyc
        if f < on - 1e-9 { return nil }
        let r = m.s + (k + 1) * cyc
        return r > t ? r : nil   // 先へ進まない答えは返さない(同じ時刻をくり返して止まらなくなるのを防ぐ)
    }
    /// だんだん大きく・小さくの、最後の大きさ(%)と、かける秒数の範囲
    public static let growSizeRange = 0...300
    public static let growTimeRange = 0.5...10.0
    public static let growTimeDefault = 2.0
    public static func sanitizedGrowSize(_ v: Int?) -> Int? {
        guard let v else { return nil }
        let c = min(max(v, growSizeRange.lowerBound), growSizeRange.upperBound)
        return Int((Double(c) / 10).rounded()) * 10
    }
    public static func sanitizedGrowTime(_ v: Double?) -> Double? {
        guard let v, v.isFinite else { return nil }
        let c = (min(max(v, growTimeRange.lowerBound), growTimeRange.upperBound) * 2).rounded() / 2
        return c == growTimeDefault ? nil : c
    }
    public var growSeconds: Double { gt ?? Emitter.growTimeDefault }

    /// 弾の速さの範囲(1.5.4 から下限 0.1。1 より遅い弾は needs: 12)
    public static let speedRange = 0.1...5.0
    /// 動く幅(px)と1周の秒数の、標準・範囲
    public static let moveWidthDefault = 60
    public static let moveWidthRange = 10...150
    public static let movePeriodDefault = 4.0
    public static let movePeriodRange = 1.0...10.0
    public static func sanitizedMoveWidth(_ v: Int?) -> Int? {
        guard let v else { return nil }
        let c = Int((Double(min(max(v, moveWidthRange.lowerBound), moveWidthRange.upperBound)) / 10).rounded()) * 10
        return c == moveWidthDefault ? nil : c
    }
    public static func sanitizedMovePeriod(_ v: Double?) -> Double? {
        guard let v, v.isFinite else { return nil }
        let c = (min(max(v, movePeriodRange.lowerBound), movePeriodRange.upperBound) * 2).rounded() / 2
        return c == movePeriodDefault ? nil : c
    }
    /// 動く幅(px)と1周の秒数
    public var moveWidth: Double { Double(mw ?? Emitter.moveWidthDefault) }
    public var movePeriod: Double { mt ?? Emitter.movePeriodDefault }
    /// 動きの種類(nil は動かない)
    public var move: EmitterMove? { mv.flatMap(EmitterMove.init(rawValue:)) }

    /// 決めた動き(自機を追う以外)で、場面が始まって t 秒後の、決めた場所からのずれ(px)。
    /// ゲームの計算・エディタの見本・サーバーの検証が、同じ式を使う(サーバーの fullsim.ts の moveOffset と同じ)
    public static func moveOffset(_ m: Emitter, t rawT: Double) -> (dx: Double, dy: Double) {
        guard let mv = m.move, mv != .chase else { return (0, 0) }
        let t = max(0, rawT), w = m.moveWidth, T = m.movePeriod
        // 1.6.3: 向きを反対に(横のずれの符号を変える。上下の往復は縦)・動き始めの位置(1周の中の角度)。どちらも無ければ、これまでと同じ値
        let dir: Double = m.mr == 1 ? -1 : 1
        let a0 = Double(m.ma ?? 0)
        let ph = m.ma == nil ? 2 * Double.pi * t / T : 2 * Double.pi * t / T + a0 * Double.pi / 180
        switch mv {
        case .sway: return (dir * w * sin(ph), 0)
        case .bob: return (0, dir * w * sin(ph))
        case .circle: return (dir * w * sin(ph), w * (1 - cos(ph)))
        case .eight: return (dir * w * sin(ph), w * 0.5 * sin(2 * ph))
        case .zigzag:
            // 三角波(角で折り返す)。三角関数を使わず、端末とサーバーで同じ値にする
            func tri(_ u: Double) -> Double { let f = u + 0.25 - (u + 0.25).rounded(.down); return 1 - 4 * abs(f - 0.5) }
            let u = m.ma == nil ? t / T : t / T + a0 / 360
            return (dir * w * tri(u), w * 0.25 * tri(4 * u))
        case .spiral:
            // 螺旋(1.6.3): 決めた場所を中心にまわりながら、4周かけて幅まで広がって、また中心へ戻る
            let rad = w * (0.5 - 0.5 * cos(Double.pi * t / (2 * T)))
            return (dir * rad * sin(ph), -rad * cos(ph))
        case .chase: return (0, 0)
        }
    }
    /// 自機を追う速さ(px/秒)。左右の往復の平均の速さと同じ(1周で幅の4倍)
    public var chaseSpeed: Double { 4 * moveWidth / movePeriod }
    /// 決めた場所から t 秒後の位置(自機を追うときは、chaseDX = 計算が持っている横のずれ)。画面の中に収める
    public func movedPoint(t: Double, chaseDX: Double = 0) -> Point {
        let W = DanmakuConfig.width, H = DanmakuConfig.height
        let o = move == .chase ? (dx: chaseDX, dy: 0.0) : Emitter.moveOffset(self, t: t)
        return Point(x: min(W, max(0, x * W + o.dx)), y: min(H, max(0, y * H + o.dy)))
    }

    /// 光線の予告・照射の秒数の範囲。0.1 刻み。予告は 1 秒(標準)なら保存しない
    public static let beamChargeRange = 0.3...3.0
    public static let beamFireRange = 0.1...3.0
    public static func sanitizedBeamCharge(_ v: Double?) -> Double? {
        guard let v, v.isFinite else { return nil }
        let r = (min(max(v, beamChargeRange.lowerBound), beamChargeRange.upperBound) * 10).rounded() / 10
        return r == DanmakuConfig.beamCharge ? nil : r
    }
    public static func sanitizedBeamFire(_ v: Double?) -> Double? {
        guard let v, v.isFinite else { return nil }
        return (min(max(v, beamFireRange.lowerBound), beamFireRange.upperBound) * 10).rounded() / 10
    }
    /// 光線を撃つパターン(予告・照射の秒数を決められるもの)。一度だけ、実際に撃たせて調べる
    public static let beamPatterns: Set<Pattern> = {
        var found: Set<Pattern> = []
        for t in Pattern.allCases where !t.isGiantMove && t != .custom {
            let m = Emitter(t: t, c: 8)
            search: for awakened in [false, true] {
                for shot in 0..<8 {
                    var rng = Mulberry32(seed: 1), out: [Bullet] = []
                    Emit.emit(m, shot: shot, cx: 180, cy: 108, px: 180, py: 459, rng: &rng, into: &out, awakened: awakened, salt: 0)
                    if out.contains(where: { $0.isBeam }) { found.insert(t); break search }
                }
            }
        }
        return found
    }()
    /// 回復の弾にできるパターン(光線・爆風・地雷・閉じる輪・竜王の技など、ふつうの弾でないものを出すパターンは除く)。一度だけ、実際に撃たせて調べる
    public static let healPatterns: Set<Pattern> = {
        var found: Set<Pattern> = []
        for t in Pattern.allCases where !t.isGiantMove && t.bossCharacter == nil {
            if t == .custom { found.insert(t); continue }
            let m = Emitter(t: t, c: 8)
            var ok = true
            for awakened in [false, true] {
                for shot in 0..<8 {
                    var rng = Mulberry32(seed: 1), out: [Bullet] = []
                    Emit.emit(m, shot: shot, cx: 180, cy: 108, px: 180, py: 459, rng: &rng, into: &out, awakened: awakened, salt: 0)
                    if out.contains(where: { !$0.canHeal }) { ok = false }
                }
            }
            if ok { found.insert(t) }
        }
        return found
    }()
    public static func healPatternOK(_ t: Pattern) -> Bool { healPatterns.contains(t) }
    /// はね返る弾を出すパターン(下の端でもはね返る設定を出すもの)。一度だけ、実際に撃たせて調べる
    public static let bouncePatterns: Set<Pattern> = {
        var found: Set<Pattern> = []
        for t in Pattern.allCases where !t.isGiantMove && t != .custom {
            let m = Emitter(t: t, c: 8)
            search: for awakened in [false, true] {
                for shot in 0..<8 {
                    var rng = Mulberry32(seed: 1), out: [Bullet] = []
                    Emit.emit(m, shot: shot, cx: 180, cy: 108, px: 180, py: 459, rng: &rng, into: &out, awakened: awakened, salt: 0)
                    if out.contains(where: { $0.bounces > 0 && !$0.isBeam && !$0.isBlast }) { found.insert(t); break search }
                }
            }
        }
        return found
    }()
    /// 発射台の名前の長さ(文字)
    public static let maxMemo = 12

    /// 弾の大きさ(%)の範囲。100 は標準(保存しない)
    public static let sizeRange = 50...200
    public static let sizeStep = 10
    public static func sanitizedSize(_ v: Int?) -> Int? {
        guard let v else { return nil }
        let c = min(max(v, sizeRange.lowerBound), sizeRange.upperBound)
        let r = Int((Double(c) / Double(sizeStep)).rounded()) * sizeStep
        return r == 100 ? nil : r
    }
    /// 弾の大きさの倍率(1 は標準)
    public var bulletScale: Double { Double(sz ?? 100) / 100 }
    /// 画面の外でも消さない弾が、画面の端からどこまで離れたら消えるか(px)
    public static let wideMargin = 200.0
    /// 撃つたびの発射位置のずれ(-radius〜radius の四角の中)。発射台の中身と撃った回数だけで決まる(ゲーム・見本・サーバーで同じ)。
    /// 三角関数を使わないのは、端末とサーバーで最後の桁がずれないようにするため
    public static func jitterOffset(_ m: Emitter, shot: Int, radius: Double) -> (dx: Double, dy: Double) {
        var seed = UInt32(truncatingIfNeeded: shot) &* 0x9E37_79B1
        seed = seed &+ UInt32(truncatingIfNeeded: Int(m.t.index)) &* 0x85EB_CA77
        seed = seed &+ UInt32(truncatingIfNeeded: Int((m.x * 100).rounded())) &* 0xC2B2_AE3D
        seed = seed &+ UInt32(truncatingIfNeeded: Int((m.y * 100).rounded())) &* 0x27D4_EB2F
        var r = Mulberry32(seed: seed)
        let u = r.next(), v = r.next()
        return ((u * 2 - 1) * radius, (v * 2 - 1) * radius)
    }
    /// 発射位置のランダムなずれの半径(px)の範囲。0 はずらさない(保存しない)
    public static let jitterRange = 10...150
    public static func sanitizedJitter(_ v: Int?) -> Int? {
        guard let v, v > 0 else { return nil }
        let c = min(max(v, jitterRange.lowerBound), jitterRange.upperBound)
        return Int((Double(c) / 10).rounded()) * 10
    }

    /// 弾の形の値(1 = くの字、2 = 丸、3 = 棒(細長いカプセル。1.4.2 から。1.4.2 の審査版では「＝」という名前の離れた2本線だった))。
    /// ほかは標準(nil)。見た目だけ
    public static let shapeRange = 1...3
    public static func sanitizedShape(_ v: Int?) -> Int? { v.flatMap { shapeRange.contains($0) ? $0 : nil } }
    /// 高さの範囲の値を整える。左から・右からのパターンで、1 か 2 だけ残す
    public static func sanitizedHeightRange(_ v: Int?, pattern: Pattern) -> Int? {
        guard pattern == .sideL || pattern == .sideR, let v, v == 1 || v == 2 else { return nil }
        return v
    }
    /// 高さの範囲(画面の高さに対する割合の、下の端と幅)
    public var heightBand: (lo: Double, span: Double) {
        switch yr {
        case 1: return (0, 1)
        case 2: return (0.5, 0.5)
        default: return (0, 0.78)
        }
    }

    /// 狙い方の値を整える(1 か 2 だけ残す。ほかは自機狙い = nil)
    public static func sanitizedAim(_ v: Int?) -> Int? { v == 1 || v == 2 ? v : nil }
    /// パターンに効く狙い方だけを残す(効かない狙い方が残ると、見た目は同じなのに「新しいアプリが必要」なステージになってしまう)
    public static func sanitizedAim(_ v: Int?, pattern: Pattern) -> Int? {
        switch Emitter.aimSupport(of: pattern) {
        case .full: return sanitizedAim(v)
        case .randomOnly: return v == 2 ? 2 : nil
        case .none: return nil
        }
    }

    /// 発射の間隔(秒)の範囲。以前は 2 秒までだったが、ゆっくり撃つ弾幕のために 15 秒まで
    /// 弾の色の番号(1.4.3 から)。0〜4 はテーマの色、5 は黒っぽい暗い色。5 を使うステージは needs: 8
    /// (色の番号は乱数の種に入るので、古い版で 4 に丸められると、弾の動きが変わってしまう)
    public static let darkColor = 5
    /// 6 は真っ白(1.5.1 から。needs: 10)
    public static let whiteColor = 6
    /// 7・8 は、テーマの色の6色目・7色目(1.5.2 から。needs: 11)。8 が色の番号の最後
    public static let extraColors = [7, 8]
    public static let lastColor = 8
    /// 画面に並べる順(テーマの7色のあとに、暗い色と白)
    public static let colorOrder = [0, 1, 2, 3, 4, 7, 8, darkColor, whiteColor]
    public static let minInterval = 0.05
    public static let maxInterval = 15.0

    /// ボスの段階の数(3〜5)。nil・3 は、これまでと同じ3段階(1.3.0 から 4・5 も選べる)
    /// 1・2(1.4.2 から)は、段階なし(1回倒せば終わり)と2段階。1・2 のステージは needs: 7(古い版では3段階になってしまう)
    public static let phaseCountRange = 1...5
    /// 撃つ段階(ボスだけ)の値: 0 = 全部、1〜5 = その段階だけ、2つ以上は段階の番号を小さい順に並べた数(例: 23 は第2と第3、135 は第1・3・5)
    /// (3段階のときに作れる値は、これまでと同じ [0, 1, 2, 3, 12, 13, 23])
    public static let phaseCodes = [0, 1, 2, 3, 12, 13, 23]
    /// 値を、撃つ段階の集まりにする(0 や、形の正しくない値は空)
    public static func phases(of code: Int) -> Set<Int> {
        guard code > 0 else { return [] }
        var digits: [Int] = []
        var c = code
        while c > 0 { digits.insert(c % 10, at: 0); c /= 10 }
        guard digits.allSatisfy({ phaseCountRange.upperBound >= $0 && $0 >= 1 }),
              zip(digits, digits.dropFirst()).allSatisfy({ $0 < $1 }) else { return [] }
        return Set(digits)
    }
    /// 撃つ段階の集まりを、値にする(空・全部は 0)。count は、ボスの段階の数
    public static func phaseCode(_ set: Set<Int>, count: Int = 3) -> Int {
        let s = set.filter { (1...count).contains($0) }
        if s.isEmpty || s.count == count { return 0 }
        return s.sorted().reduce(0) { $0 * 10 + $1 }
    }
    /// 範囲外の値を直す。段階の数より後の段階は外し、残らなければ最後の段階にする。全部そろえば 0。
    /// 形の正しくない値は、これまでどおり 0〜段階の数 に収める(3段階のときの結果は、これまでと同じ)
    public static func sanitizedPhase(_ v: Int, count: Int = 3) -> Int {
        // 段階が1つ(段階なし。1.4.2)なら、いつも撃つので「全部」(0)。サーバーも 0 しか受け付けない
        if v <= 0 || count <= 1 { return 0 }
        let set = phases(of: v)
        if set.isEmpty { return min(count, v) }
        let kept = set.filter { $0 <= count }
        if kept.isEmpty { return count }
        if kept.count == count { return 0 }
        return kept.sorted().reduce(0) { $0 * 10 + $1 }
    }
    /// この段階で撃つか
    public func fires(inPhase phase: Int) -> Bool { ph == 0 || Emitter.phases(of: ph).contains(phase) }

    /// 向きを回せるパターンか(雨・横切り・隅・掃射は、向きが決まっているので回せない)
    public var canRotate: Bool { ![.rain, .needleRain, .sideL, .sideR, .corner, .lightning, .pincer, .zoneRain, .slideLaser, .uprising, .constellation].contains(t) }

    /// 発射台の位置を使わないパターン(画面の端・四隅・上から出る)。雑魚も出ない
    public static let positionless: Set<Pattern> = [.rain, .sideL, .sideR, .corner, .lightning, .pincer, .zoneRain, .encircle, .slideLaser, .uprising, .constellation, .needleRain]
    public var isPositionless: Bool { Emitter.positionless.contains(t) }

    /// ボス戦で、好きな場所から出すか
    public var firesFromPoint: Bool { p == 1 }

    private enum CodingKeys: String, CodingKey { case t, x, y, s, e, i, c, v, r, k, ph, p, a, path, sh, mir, aim, yr, sz, om, jr, bc, bf, nm, rv, mv, mw, mt, bn, bo, bb, hl, gz, gt, mr, ma, bk, cv, ow, fo, bs, ub, bw, cr, fx, lk }

    /// 出す場所が標準(ボス)のときは、データに入れない(これまでの投稿と同じ形のまま)
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(t, forKey: .t); try c.encode(x, forKey: .x); try c.encode(y, forKey: .y)
        try c.encode(s, forKey: .s); try c.encode(e, forKey: .e); try c.encode(i, forKey: .i)
        try c.encode(self.c, forKey: .c); try c.encode(v, forKey: .v); try c.encode(r, forKey: .r)
        try c.encode(k, forKey: .k); try c.encode(ph, forKey: .ph)
        if p != 0 { try c.encode(p, forKey: .p) }
        if a != 0 { try c.encode(a, forKey: .a) }
        if let path { try c.encode(path, forKey: .path) }
        if let sh = Emitter.sanitizedShape(sh) { try c.encode(sh, forKey: .sh) }
        if mir == 1 { try c.encode(1, forKey: .mir) }
        if let aim = Emitter.sanitizedAim(aim) { try c.encode(aim, forKey: .aim) }
        if let yr = Emitter.sanitizedHeightRange(yr, pattern: t) { try c.encode(yr, forKey: .yr) }
        if let sz = Emitter.sanitizedSize(sz) { try c.encode(sz, forKey: .sz) }
        if om == 1 { try c.encode(1, forKey: .om) }
        if let jr = Emitter.sanitizedJitter(jr) { try c.encode(jr, forKey: .jr) }
        if let bc = Emitter.sanitizedBeamCharge(bc) { try c.encode(bc, forKey: .bc) }
        if let bf = Emitter.sanitizedBeamFire(bf) { try c.encode(bf, forKey: .bf) }
        if let nm, !nm.isEmpty { try c.encode(nm, forKey: .nm) }
        if rv == 1 { try c.encode(1, forKey: .rv) }
        if let mv = EmitterMove.sanitized(mv) {
            try c.encode(mv, forKey: .mv)
            if let mw = Emitter.sanitizedMoveWidth(mw) { try c.encode(mw, forKey: .mw) }
            if let mt = Emitter.sanitizedMovePeriod(mt) { try c.encode(mt, forKey: .mt) }
        }
        if let b = Emitter.sanitizedBurst(bn, bo) { try c.encode(b.on, forKey: .bn); try c.encode(b.off, forKey: .bo) }
        if bb == 1 { try c.encode(1, forKey: .bb) }
        if hl == 1 { try c.encode(1, forKey: .hl) }
        if let gz = Emitter.sanitizedGrowSize(gz) {
            try c.encode(gz, forKey: .gz)
            if let gt = Emitter.sanitizedGrowTime(gt) { try c.encode(gt, forKey: .gt) }
        }
        // 1.6.3
        if let mv, mv != EmitterMove.chase.rawValue {
            if mr == 1 { try c.encode(1, forKey: .mr) }
            if let ma = Emitter.sanitizedMoveAngle(ma) { try c.encode(ma, forKey: .ma) }
        }
        if Emitter.burstPatterns.contains(t), let bk = Emitter.sanitizedBurstCount(bk) { try c.encode(bk, forKey: .bk) }
        if Emitter.curvePatterns.contains(t), let cv = Emitter.sanitizedCurve(cv) { try c.encode(cv, forKey: .cv) }
        if Emitter.ringPatterns.contains(t), let ow = Emitter.sanitizedRingSize(ow) { try c.encode(ow, forKey: .ow) }
        if t == .orbit && fo == 1 { try c.encode(1, forKey: .fo) }
        // 1.7.0
        if let bs = Emitter.sanitizedBossStart(bs) { try c.encode(bs, forKey: .bs) }
        if ub == 1, Emitter.bouncePatterns.contains(t) { try c.encode(1, forKey: .ub) }
        if Emitter.beamPatterns.contains(t), let bw = Emitter.sanitizedBeamWidth(bw) { try c.encode(bw, forKey: .bw) }
        if let cr { try c.encode(cr, forKey: .cr) }
        if let fx = BulletFx.sanitized(fx) { try c.encode(fx, forKey: .fx) }
        if let lk, !lk.isEmpty { try c.encode(lk, forKey: .lk) }
    }

    public init(from decoder: Decoder) throws {
        let d = try decoder.container(keyedBy: CodingKeys.self)
        t = try d.decode(Pattern.self, forKey: .t)
        x = try d.decode(Double.self, forKey: .x)
        y = try d.decode(Double.self, forKey: .y)
        s = try d.decode(Double.self, forKey: .s)
        e = try d.decode(Double.self, forKey: .e)
        i = try d.decode(Double.self, forKey: .i)
        c = try d.decode(Int.self, forKey: .c)
        v = try d.decode(Double.self, forKey: .v)
        r = try d.decode(Double.self, forKey: .r)
        k = try d.decode(Int.self, forKey: .k)
        ph = try d.decodeIfPresent(Int.self, forKey: .ph) ?? 0
        p = try d.decodeIfPresent(Int.self, forKey: .p) ?? 0
        a = try d.decodeIfPresent(Int.self, forKey: .a) ?? 0
        path = (try? d.decodeIfPresent([Double].self, forKey: .path)) ?? nil
        sh = Emitter.sanitizedShape((try? d.decodeIfPresent(Int.self, forKey: .sh)) ?? nil)
        mir = (try? d.decodeIfPresent(Int.self, forKey: .mir)).flatMap { $0 == 1 ? 1 : nil }
        aim = Emitter.sanitizedAim((try? d.decodeIfPresent(Int.self, forKey: .aim)) ?? nil)
        yr = Emitter.sanitizedHeightRange((try? d.decodeIfPresent(Int.self, forKey: .yr)) ?? nil, pattern: t)
        sz = Emitter.sanitizedSize((try? d.decodeIfPresent(Int.self, forKey: .sz)) ?? nil)
        om = (try? d.decodeIfPresent(Int.self, forKey: .om)).flatMap { $0 == 1 ? 1 : nil }
        jr = Emitter.positionless.contains(t) ? nil : Emitter.sanitizedJitter((try? d.decodeIfPresent(Int.self, forKey: .jr)) ?? nil)
        bc = Emitter.sanitizedBeamCharge((try? d.decodeIfPresent(Double.self, forKey: .bc)) ?? nil)
        bf = Emitter.sanitizedBeamFire((try? d.decodeIfPresent(Double.self, forKey: .bf)) ?? nil)
        nm = (try? d.decodeIfPresent(String.self, forKey: .nm)) ?? nil
        rv = (try? d.decodeIfPresent(Int.self, forKey: .rv)).flatMap { $0 == 1 ? 1 : nil }
        mv = Emitter.positionless.contains(t) ? nil : EmitterMove.sanitized((try? d.decodeIfPresent(Int.self, forKey: .mv)) ?? nil)
        mw = mv == nil ? nil : Emitter.sanitizedMoveWidth((try? d.decodeIfPresent(Int.self, forKey: .mw)) ?? nil)
        mt = mv == nil ? nil : Emitter.sanitizedMovePeriod((try? d.decodeIfPresent(Double.self, forKey: .mt)) ?? nil)
        let burst = Emitter.sanitizedBurst((try? d.decodeIfPresent(Double.self, forKey: .bn)) ?? nil, (try? d.decodeIfPresent(Double.self, forKey: .bo)) ?? nil)
        bn = burst?.on; bo = burst?.off
        bb = (try? d.decodeIfPresent(Int.self, forKey: .bb)).flatMap { $0 == 1 ? 1 : nil }
        hl = (try? d.decodeIfPresent(Int.self, forKey: .hl)).flatMap { $0 == 1 ? 1 : nil }
        gz = Emitter.sanitizedGrowSize((try? d.decodeIfPresent(Int.self, forKey: .gz)) ?? nil)
        gt = gz == nil ? nil : Emitter.sanitizedGrowTime((try? d.decodeIfPresent(Double.self, forKey: .gt)) ?? nil)
        // 1.6.3(効かない組み合わせは読み捨てる。サーバーの検証と同じ形)
        let turns = mv != nil && mv != EmitterMove.chase.rawValue
        mr = turns ? (try? d.decodeIfPresent(Int.self, forKey: .mr)).flatMap { $0 == 1 ? 1 : nil } : nil
        ma = turns ? Emitter.sanitizedMoveAngle((try? d.decodeIfPresent(Int.self, forKey: .ma)) ?? nil) : nil
        bk = Emitter.burstPatterns.contains(t) ? Emitter.sanitizedBurstCount((try? d.decodeIfPresent(Int.self, forKey: .bk)) ?? nil) : nil
        cv = Emitter.curvePatterns.contains(t) ? Emitter.sanitizedCurve((try? d.decodeIfPresent(Int.self, forKey: .cv)) ?? nil) : nil
        ow = Emitter.ringPatterns.contains(t) ? Emitter.sanitizedRingSize((try? d.decodeIfPresent(Int.self, forKey: .ow)) ?? nil) : nil
        fo = t == .orbit ? (try? d.decodeIfPresent(Int.self, forKey: .fo)).flatMap { $0 == 1 ? 1 : nil } : nil
        // 1.7.0
        bs = Emitter.sanitizedBossStart((try? d.decodeIfPresent(Double.self, forKey: .bs)) ?? nil)
        ub = Emitter.bouncePatterns.contains(t) ? (try? d.decodeIfPresent(Int.self, forKey: .ub)).flatMap { $0 == 1 ? 1 : nil } : nil
        bw = Emitter.beamPatterns.contains(t) ? Emitter.sanitizedBeamWidth((try? d.decodeIfPresent(Int.self, forKey: .bw)) ?? nil) : nil
        cr = Emitter.canRide(t) ? ((try? d.decodeIfPresent(Int.self, forKey: .cr)) ?? nil).flatMap { (1...DanmakuConfig.maxEmitters).contains($0) ? $0 : nil } : nil
        fx = BulletFx.sanitized((try? d.decodeIfPresent(Int.self, forKey: .fx)) ?? nil)
        lk = (try? d.decodeIfPresent([String].self, forKey: .lk)) ?? nil
    }
}

/// シミュレーション用の、1つの場面
struct WaveSpec {
    var boss: Bool
    var damage: Bool
    var limit: Double
    var hp: Int
    var move: Int
    var emitters: [Emitter]
    var warning = false
    var defeat = DefeatEffect.standard
    var size = 1
    /// 見た目だけ: ボスの見た目、雑魚の大きさ(nil は出さない)と見た目
    var look = 0
    var mooks: Int?
    var mookLook = 0
    /// 雑魚を倒せるか(雑魚を出すときだけ true になる)
    var mooksBreakable = false
    /// 倒せる雑魚を倒すのに当てる回数
    var mookHits = DanmakuConfig.mookHp
    /// 雑魚を全部倒したら次へ(時間切れは失敗)
    var mooksClear = false
    /// 覚醒する段階(nil は覚醒しない)
    var awaken: Int?
    /// 竜王の段階ごとの姿
    var forms: [Int]?
    /// ボスの位置のずらし量(px。標準の位置からの差)
    var homeDX = 0.0
    var homeDY = 0.0
    /// ボスの体に触れるとダメージ
    var bodyHit = false
    /// ボスの段階の数(3〜5)
    var phases = 3
    /// 倒したときの1UP(0 = なし、1 = 落ちてくるのを拾う、2 = 自動)
    var oneUp = 0
    /// 段階ごとのボスの動き(nil は全部 move)
    var moves: [Int]?
    /// 段階 phase(1〜)のボスの動き
    func move(inPhase phase: Int) -> Int {
        guard let ms = moves, !ms.isEmpty else { return move }
        return ms[min(max(phase, 1), ms.count) - 1]
    }
    /// 段階ごとのボスの位置のずらし量(px。1.7.0。nil は全部 homeDX・homeDY)
    var homes: [Point]?
    func home(inPhase phase: Int) -> Point {
        guard let hs = homes, !hs.isEmpty else { return Point(x: homeDX, y: homeDY) }
        return hs[min(max(phase, 1), hs.count) - 1]
    }
    static func homes(_ xs: [Double]?, _ ys: [Double]?) -> [Point]? {
        guard let xs, let ys, xs.count == ys.count, !xs.isEmpty else { return nil }
        return zip(xs, ys).map { Point(x: Stage.homeShift($0, 0.5, DanmakuConfig.width), y: Stage.homeShift($1, 0.2, DanmakuConfig.height)) }
    }
    /// 耐久の段階の秒数(nil は全部ふつうの段階。ダメージ勝負では使わない)
    var holds: [Int]?
    /// 段階が変わっても弾を消さない(1.6.0)
    var keepBullets = false
    /// 段階 phase(1〜)で耐える秒数(0 はふつうの段階)
    func hold(inPhase phase: Int) -> Int {
        guard !damage, let h = holds, phase >= 1, phase <= h.count else { return 0 }
        return h[phase - 1]
    }
    /// 段階 phase が始まるときのボスの HP(切り捨て)
    func hpAtStart(ofPhase phase: Int) -> Int { hp * (phases - phase + 1) / max(1, phases) }
    /// いまの段階より後ろで、いちばん近い耐久の段階が始まる HP(攻撃で飛ばせないよう、ここより下げない)。なければ 0
    func hpFloor(inPhase phase: Int) -> Int {
        guard phase < phases else { return 0 }
        for j in (phase + 1)...phases where hold(inPhase: j) > 0 { return hpAtStart(ofPhase: j) }
        return 0
    }
    /// 専用の絵・動き・当たり判定を持つボス(nil は図形のボス)
    var character: BossCharacter? { BossCharacter.of(look: look) }
    /// キャラクターのボスの大きさの倍率(当たり判定の半径 ÷ 40)。指定がなければ 1。図形のボスは 1
    var characterScale: Double {
        guard character != nil, DanmakuConfig.characterRadiusRange.contains(size) else { return 1 }
        return Double(size) / DanmakuConfig.characterBaseRadius
    }
}

public struct Stage: Codable, Equatable, Sendable {
    public var name: String
    public var mode: Mode
    public var durationSec: Int
    public var bossHp: Int?
    public var bossMove: Int?
    public var emitters: [Emitter]
    public var formatVersion: Int
    /// 自機の耐久。nil は「ライフ制・ライフ1」(これまでのステージと同じ。1回当たったら失敗)
    public var lifeMode: LifeMode?
    public var lifeCount: Int?
    /// 遊ぶときに流れる BGM の番号(0〜4)。nil は、モードごとの標準の曲(生き残り=0、ボス戦・ダメージ勝負=1)
    public var bgm: Int?

    /// 連戦(mode == .sequence)の場面。ほかのモードでは nil
    public var waves: [Wave]?
    /// ボス戦・ダメージ勝負の開始前に、警告(赤い点滅とサイレン)を出す。演出だけで、計算には関わらない
    public var bossWarning: Bool?
    /// ボス戦(ダメージ勝負以外)で、ボスを倒したときの演出(DefeatEffect の番号)。nil は標準(爆発)
    public var bossDefeat: Int?
    /// ボスの大きさ(0=小 1=中 2=大)。nil は中。当たる範囲も変わる
    public var bossSize: Int?
    /// ボスの位置(動きの中心。画面に対する割合。x は 0.2〜0.8、y は 0.1〜0.3)。nil は標準(x=0.5, y=0.2)
    public var bossX: Double?
    public var bossY: Double?
    /// 発射点に、小さな敵(雑魚)の姿を出す大きさ(0=小 1=中 2=大)。nil は出さない。見た目だけ
    public var mooks: Int?
    /// 雑魚を倒せるか(Wave.mooksBreakable と同じ。連戦以外のステージ全体の設定)
    public var mooksBreakable: Bool?
    /// 倒せる雑魚を倒すのに当てる回数(Wave.mookHits と同じ)
    public var mookHits: Int?
    /// 雑魚を全部倒したらクリア(Wave.mooksClear と同じ。耐久のステージだけ)
    public var mooksClear: Bool?
    public var bossLook: Int?
    public var mookLook: Int?
    /// 覚醒する段階(2 か 3)。nil は覚醒しない。ボス戦・ダメージ勝負だけ(連戦は場面ごとの Wave.awaken)
    public var awaken: Int?
    /// 自機の撃ち方(ステージごとに、作者が決める)。nil は標準。遊ぶ全員が、この撃ち方で遊ぶ
    public var shot: ShotType?
    public var shotType: ShotType { shot ?? .standard }
    /// 作者が付けた、毎日のごほうびの演出(Reward の番号。種類ごとに1つまで)。遊ぶ全員に、この演出が出る。見た目だけで、計算やランキングには関わらない。nil は付けない
    public var rewardFx: [Int]?
    public var bossDefeatEffect: DefeatEffect { bossDefeat.flatMap(DefeatEffect.init(rawValue:)) ?? .standard }

    /// 発射位置の予告(点線のひし形)を出さない。nil は、出す(これまでと同じ)。作者が決める
    public var hideMarkers: Bool?
    public var showsMarkers: Bool { hideMarkers != true }

    /// ステージの見た目(作者が決める。遊ぶ全員に、そう見える)。nil は標準
    public var themeBullets: Theme?
    public var themeBackground: Theme?
    public var themeShip: Theme?
    /// 作者が選んだドット絵の自機(招待のごほうびなど。ID)。遊ぶ全員に、その自機で見える。nil は自機の見た目(themeShip)、または遊ぶ人の自分の自機。
    /// 見た目だけで、計算(種・当たり判定)には関わらない。1.2.0 から
    public var shipSkin: String?
    /// ボスの体に自機が触れると、ダメージを受ける(Wave.bodyHit と同じ。ボス戦・ダメージ勝負だけ。連戦は場面ごと)。nil は当たらない。1.3.0 から
    public var bodyHit: Bool?
    /// ボスの段階の数・段階ごとの名前と必殺技(Wave.phases / phaseInfo と同じ。ボス戦・ダメージ勝負だけ。連戦は場面ごと)。1.3.0 から
    public var phases: Int?
    public var phaseInfo: [PhaseInfo]?
    /// 竜王だけ: 段階ごとの姿(0 通常・1 蒼炎・2 紫電・3 白金。段階1から順に)。技の強さも姿で変わる。nil はすべて通常。1.4.0 から
    public var forms: [Int]?
    /// 段階ごとのボスの動き(Wave.pm と同じ。ボス戦・ダメージ勝負だけ。連戦は場面ごと)。1.5.1 から(needs: 10)
    public var pm: [Int]?
    /// 段階ごとのボスの位置・絵だけの動き(Wave.hx / hy / bmo / mmo と同じ。連戦は場面ごと)。1.7.0 から
    public var hx: [Double]?
    public var hy: [Double]?
    public var bmo: Int?
    public var mmo: Int?
    /// 耐久の段階(Wave.pd と同じ。ボス戦だけ。ダメージ勝負は時間で段階が進むので付けない。連戦は場面ごと)。1.5.2 から(needs: 11)
    public var pd: [Int]?
    /// 竜王だけ: 姿が変わるときのカットインを出さない(Wave.noCutIn と同じ。ボス戦・ダメージ勝負だけ。連戦は場面ごと)。見た目だけ。1.4.0 から
    public var noCutIn: Bool?
    /// 段階が変わっても弾を消さない(Wave.kb と同じ。ボス戦・ダメージ勝負だけ。連戦は場面ごと)。1.6.0 から(needs: 14)
    public var kb: Bool?
    /// 会話(Wave.talk と同じ。ボス戦・ダメージ勝負だけ。連戦は場面ごと)。1.6.0 から。見た目だけ
    public var talk: [TalkLine]?
    /// やられる直前のせりふ(Wave.dtalk と同じ。ボス戦だけ。ダメージ勝負はボスを倒さないので付けない。連戦は場面ごと)。1.6.0 から。見た目だけ
    public var dtalk: [TalkLine]?

    public var lookBullets: Theme { themeBullets ?? .classic }
    public var lookBackground: Theme { themeBackground ?? .classic }
    public var lookShip: Theme { themeShip ?? .classic }

    /// 自機の絵の ID の形だけ確かめる(英小文字・数字・_ の 1〜40 文字)。持っているかは、投稿のときにサーバーが確かめる
    static func sanitizedSkin(_ v: String?) -> String? {
        guard let v, (1...40).contains(v.count), v.allSatisfy({ ($0.isASCII && $0.isLowercase) || $0.isNumber || $0 == "_" }) else { return nil }
        return v
    }

    /// 世界のステージ一覧の動くプレビューを始める秒(作者が決める。見た目だけで、計算やランキングには関わらない)。nil は0秒から
    public var previewStart: Int?
    /// 一覧でプレビューを見せない(ネタバレ防止)。nil は、見せる
    public var noPreview: Bool?
    /// プレビューの開始秒に選べる最大(ステージの長さの30%まで。切り捨て)
    public static func maxPreviewStart(durationSec: Int) -> Int { max(0, Int(Double(max(0, durationSec)) * 0.3)) }
    /// 保存する開始秒(範囲に丸める。0 は標準なので保存しない)
    static func sanitizedPreviewStart(_ v: Int?, durationSec: Int) -> Int? {
        guard let v else { return nil }
        let c = min(max(0, v), maxPreviewStart(durationSec: durationSec))
        return c == 0 ? nil : c
    }
    public var maxPreviewStart: Int { Stage.maxPreviewStart(durationSec: durationSec) }
    public var hidesPreview: Bool { noPreview == true }
    /// 実際に使うプレビューの開始秒
    public var effectivePreviewStart: Int { min(max(0, previewStart ?? 0), maxPreviewStart) }

    /// 選べる BGM の数(5・6 は竜王の曲。1.4.0 から。古い版は範囲外なので、いつもの曲で鳴る)
    public static let bgmCount = 8
    /// 竜王を持っている人だけが選べる BGM の番号(遊ぶ人は持っていなくても鳴る。サーバーの DRAGON_BGMS と同じ)
    public static let dragonBGMs: ClosedRange<Int> = 5...6
    /// ノエルを持っている人だけが選べる、クリスマスの BGM の番号(1.5.0。古い版は範囲外なので、いつもの曲で鳴る)
    public static let xmasBGM = 7
    /// その BGM を選ぶのに、持っている必要があるボス(nil は、誰でも選べる曲)。遊ぶ人は持っていなくても鳴る。サーバーの BGM_OWNER と同じ
    public static func bgmOwner(_ i: Int) -> BossCharacter? {
        if dragonBGMs.contains(i) { return .dragon }
        if i == xmasBGM { return .santa }
        return nil
    }

    /// 公開するのに持っている必要があるボス(使っているボスと、ボスの曲を選んでいれば、そのボス。竜王の曲 → 竜王、クリスマスの曲 → ノエル)
    public var bossesNeededToPublish: [BossCharacter] {
        var list = usedBosses
        if let b = bgm, let owner = Stage.bgmOwner(b), !list.contains(owner) { list.append(owner) }
        return list
    }

    /// このステージで使っている、買うセットの雑魚の見た目(連戦なら、場面ごとの全部)。公開には、持っている必要がある
    public var usedMookPacks: [MookPack] {
        var list: [MookPack] = []
        let looks = mode == .sequence ? (waves ?? []).filter { $0.mooks != nil }.map(\.mookLook) : (mooks != nil ? [mookLook] : [])
        for look in looks {
            if let p = MookPack.of(look: look ?? 0), !list.contains(p) { list.append(p) }
        }
        return list
    }

    /// 実際に流す BGM の番号
    public var effectiveBGM: Int {
        if let b = bgm, (0..<Stage.bgmCount).contains(b) { return b }
        return mode == .survive ? 0 : 1
    }

    public init(name: String, mode: Mode, durationSec: Int, bossHp: Int? = nil, bossMove: Int? = nil,
                emitters: [Emitter], formatVersion: Int = DanmakuConfig.formatVersion,
                lifeMode: LifeMode? = nil, lifeCount: Int? = nil, bgm: Int? = nil,
                themeBullets: Theme? = nil, themeBackground: Theme? = nil, themeShip: Theme? = nil,
                hideMarkers: Bool? = nil, waves: [Wave]? = nil, bossWarning: Bool? = nil, bossDefeat: Int? = nil,
                bossSize: Int? = nil, mooks: Int? = nil, bossLook: Int? = nil, mookLook: Int? = nil, shot: ShotType? = nil, rewardFx: [Int]? = nil, awaken: Int? = nil,
                previewStart: Int? = nil, noPreview: Bool? = nil, bossX: Double? = nil, bossY: Double? = nil) {
        self.name = name; self.mode = mode; self.durationSec = durationSec
        self.bossHp = bossHp; self.bossMove = bossMove
        self.emitters = emitters; self.formatVersion = formatVersion
        self.lifeMode = lifeMode; self.lifeCount = lifeCount; self.bgm = bgm
        self.themeBullets = themeBullets; self.themeBackground = themeBackground; self.themeShip = themeShip
        self.hideMarkers = hideMarkers
        self.waves = waves
        self.bossWarning = bossWarning
        self.bossDefeat = bossDefeat
        self.bossSize = bossSize; self.mooks = mooks; self.bossLook = bossLook; self.mookLook = mookLook; self.shot = shot
        self.rewardFx = rewardFx
        self.awaken = awaken
        self.previewStart = previewStart; self.noPreview = noPreview
        self.bossX = bossX; self.bossY = bossY
    }

    /// 保存する項目の名前(全部)。世界のステージを読むときは、これを使って受け取る(手で並べると、新しい項目を足し忘れる。1.6.0 で会話が消えた)
    public static var storedKeys: [String] { CodingKeys.allCases.map(\.rawValue) }

    private enum CodingKeys: String, CodingKey, CaseIterable {
        case name, mode, durationSec, bossHp, bossMove, emitters, formatVersion, lifeMode, lifeCount, bgm
        case themeBullets, themeBackground, themeShip, hideMarkers, waves, bossWarning, bossDefeat, bossSize, mooks, bossLook, mookLook, shot, rewardFx, awaken, previewStart, noPreview, bossX, bossY
        case mooksBreakable, mookHits, mooksClear, shipSkin, bodyHit, phases, phaseInfo, forms, noCutIn, pm, pd, kb, talk, dtalk, hx, hy, bmo, mmo
    }

    public static func homeShift(_ v: Double?, _ standard: Double, _ size: Double) -> Double { ((v ?? standard) - standard) * size }

    /// シミュレーションが使う場面の一覧。連戦以外は、これまでのステージ全体を「場面1つ」として扱う
    var waveSpecs: [WaveSpec] {
        if mode == .sequence, let ws = waves, !ws.isEmpty {
            return ws.map { w in
                WaveSpec(boss: w.kind == .boss, damage: false, limit: Double(w.durationSec), hp: w.bossHp ?? 0, move: w.bossMove ?? 0, emitters: w.emitters, warning: w.warning == true, defeat: w.defeatEffect, size: w.bossSize ?? 1, look: w.bossLook ?? 0, mooks: w.mooks, mookLook: w.mookLook ?? 0, mooksBreakable: w.mooks != nil && w.mooksBreakable == true, mookHits: Wave.sanitizedMookHits(w.mookHits) ?? DanmakuConfig.mookHp, mooksClear: w.kind == .survive && w.mooks != nil && w.mooksBreakable == true && w.mooksClear == true, awaken: w.awaken, forms: w.kind == .boss ? w.forms : nil, homeDX: Stage.homeShift(w.bossX, 0.5, DanmakuConfig.width), homeDY: Stage.homeShift(w.bossY, 0.2, DanmakuConfig.height), bodyHit: w.kind == .boss && w.bodyHit == true,
                         phases: w.kind == .boss ? w.phaseCount : 3, oneUp: w.kind == .boss ? (w.oneUp ?? 0) : 0, moves: w.kind == .boss ? w.pm : nil, homes: w.kind == .boss ? WaveSpec.homes(w.hx, w.hy) : nil, holds: w.kind == .boss ? w.pd : nil, keepBullets: w.kind == .boss && w.kb == true)
            }
        }
        return [WaveSpec(boss: mode != .survive, damage: mode == .damage, limit: Double(timeLimitSec), hp: bossHp ?? 0, move: bossMove ?? 0, emitters: emitters, warning: bossWarning == true, defeat: bossDefeatEffect, size: bossSize ?? 1, look: bossLook ?? 0, mooks: mooks, mookLook: mookLook ?? 0, mooksBreakable: mooks != nil && mooksBreakable == true, mookHits: Wave.sanitizedMookHits(mookHits) ?? DanmakuConfig.mookHp, mooksClear: mode == .survive && mooks != nil && mooksBreakable == true && mooksClear == true, awaken: awaken, forms: mode != .survive ? forms : nil, homeDX: Stage.homeShift(bossX, 0.5, DanmakuConfig.width), homeDY: Stage.homeShift(bossY, 0.2, DanmakuConfig.height), bodyHit: mode != .survive && bodyHit == true,
                         phases: mode != .survive ? (phases ?? 3) : 3, moves: mode != .survive ? pm : nil, homes: mode != .survive ? WaveSpec.homes(hx, hy) : nil, holds: mode == .boss ? pd : nil, keepBullets: mode != .survive && kb == true)]
    }

    /// 弾の演出(1.7.0)つきの発射台があるか
    public var usesBulletFx: Bool { (emitters + (waves ?? []).flatMap(\.emitters)).contains { $0.fx != nil } }

    /// 場面 i の、ボス・雑魚の絵だけの動き(1.7.0)
    public func motions(forWave i: Int) -> (boss: EnemyMotion?, mook: EnemyMotion?) {
        let raw: (Int?, Int?) = mode == .sequence ? (waves.flatMap { i < $0.count ? $0[i].bmo : nil }, waves.flatMap { i < $0.count ? $0[i].mmo : nil }) : (bmo, mmo)
        return (raw.0.flatMap(EnemyMotion.init(rawValue:)), raw.1.flatMap(EnemyMotion.init(rawValue:)))
    }

    /// 場面 i の竜王で、姿が変わるときのカットインを出さないか(見た目だけ)
    public func hidesDragonCutIn(forWave i: Int) -> Bool {
        if mode == .sequence { return waves.map { i < $0.count && $0[i].noCutIn == true } ?? false }
        return noCutIn == true
    }

    /// 場面 i のボスの、段階ごとの名前と必殺技(見た目だけ)。なければ nil
    public func phaseInfo(forWave i: Int) -> [PhaseInfo]? {
        if mode == .sequence { return waves.flatMap { i < $0.count ? $0[i].phaseInfo : nil } }
        return phaseInfo
    }

    /// 連戦のとき、最後まで通しての所要時間の上限(秒)。場面の合計と、切り替えの時間
    public static func sequenceTotalSeconds(_ waves: [Wave]) -> Int {
        waves.reduce(0) { $0 + $1.durationSec } + Wave.intermissionBudget * max(0, waves.count - 1)
    }

    /// ランキングに載るモードか(連戦もボス戦と同じ、クリアまでの時間で競う)
    public var ranksByTime: Bool { mode == .boss || mode == .sequence }
    public var hasRanking: Bool { mode != .survive }

    /// 時間無制限(durationSec が 0)のボス戦を、記録の大きさのために打ち切る長さ(秒)
    public static let unlimitedCapSec = 600
    /// 時間無制限か(ボス戦だけ)
    public var isUnlimitedTime: Bool { durationSec == 0 && mode == .boss }
    /// 実際に使う制限時間(秒)。無制限のときは打ち切りの長さ
    public var timeLimitSec: Int { isUnlimitedTime ? Stage.unlimitedCapSec : durationSec }

    /// ボスの HP の刻み(1.6.0 から 10。それまでは 50。50 で割り切れない HP は needs: 14)
    public static let bossHpStep = 10
    public static let legacyBossHpStep = 50
    /// 選べるライフの数と HP の範囲
    public static let livesRange = 1...5
    public static let hpRange = 3...20

    /// 実際に使う耐久の方式と数(未指定ならライフ1)
    public var effectiveLifeMode: LifeMode { lifeMode ?? .lives }
    public var effectiveLifeCount: Int {
        let range = effectiveLifeMode == .lives ? Stage.livesRange : Stage.hpRange
        return min(range.upperBound, max(range.lowerBound, lifeCount ?? 1))
    }

    public init(from decoder: Decoder) throws {
        let d = try decoder.container(keyedBy: CodingKeys.self)
        name = try d.decode(String.self, forKey: .name)
        mode = try d.decode(Mode.self, forKey: .mode)
        durationSec = try d.decode(Int.self, forKey: .durationSec)
        bossHp = try d.decodeIfPresent(Int.self, forKey: .bossHp)
        bossMove = try d.decodeIfPresent(Int.self, forKey: .bossMove)
        emitters = try d.decode([Emitter].self, forKey: .emitters)
        formatVersion = try d.decodeIfPresent(Int.self, forKey: .formatVersion) ?? DanmakuConfig.formatVersion
        lifeMode = try d.decodeIfPresent(LifeMode.self, forKey: .lifeMode)
        lifeCount = try d.decodeIfPresent(Int.self, forKey: .lifeCount)
        bgm = try d.decodeIfPresent(Int.self, forKey: .bgm)
        // 知らないテーマ名(新しい版で増えたもの)は、標準として読む
        themeBullets = (try? d.decodeIfPresent(Theme.self, forKey: .themeBullets)) ?? nil
        themeBackground = (try? d.decodeIfPresent(Theme.self, forKey: .themeBackground)) ?? nil
        themeShip = (try? d.decodeIfPresent(Theme.self, forKey: .themeShip)) ?? nil
        hideMarkers = try d.decodeIfPresent(Bool.self, forKey: .hideMarkers)
        waves = try d.decodeIfPresent([Wave].self, forKey: .waves)
        bossWarning = try d.decodeIfPresent(Bool.self, forKey: .bossWarning)
        bossDefeat = try d.decodeIfPresent(Int.self, forKey: .bossDefeat)
        bossSize = try d.decodeIfPresent(Int.self, forKey: .bossSize)
        mooks = try d.decodeIfPresent(Int.self, forKey: .mooks)
        bossLook = try d.decodeIfPresent(Int.self, forKey: .bossLook)
        mookLook = try d.decodeIfPresent(Int.self, forKey: .mookLook)
        shot = (try? d.decodeIfPresent(ShotType.self, forKey: .shot)) ?? nil
        rewardFx = (try? d.decodeIfPresent([Int].self, forKey: .rewardFx)) ?? nil
        awaken = try d.decodeIfPresent(Int.self, forKey: .awaken)
        forms = (try? d.decodeIfPresent([Int].self, forKey: .forms)) ?? nil
        pm = (try? d.decodeIfPresent([Int].self, forKey: .pm)) ?? nil
        pd = (try? d.decodeIfPresent([Int].self, forKey: .pd)) ?? nil
        hx = (try? d.decodeIfPresent([Double].self, forKey: .hx)) ?? nil
        hy = (try? d.decodeIfPresent([Double].self, forKey: .hy)) ?? nil
        bmo = (try? d.decodeIfPresent(Int.self, forKey: .bmo)) ?? nil
        mmo = (try? d.decodeIfPresent(Int.self, forKey: .mmo)) ?? nil
        noCutIn = (try? d.decodeIfPresent(Bool.self, forKey: .noCutIn)) ?? nil
        previewStart = try d.decodeIfPresent(Int.self, forKey: .previewStart)
        noPreview = try d.decodeIfPresent(Bool.self, forKey: .noPreview)
        bossX = try d.decodeIfPresent(Double.self, forKey: .bossX)
        bossY = try d.decodeIfPresent(Double.self, forKey: .bossY)
        mooksBreakable = try d.decodeIfPresent(Bool.self, forKey: .mooksBreakable)
        mookHits = try d.decodeIfPresent(Int.self, forKey: .mookHits)
        mooksClear = try d.decodeIfPresent(Bool.self, forKey: .mooksClear)
        shipSkin = try? d.decodeIfPresent(String.self, forKey: .shipSkin)
        bodyHit = try? d.decodeIfPresent(Bool.self, forKey: .bodyHit)
        phases = (try? d.decodeIfPresent(Int.self, forKey: .phases)) ?? nil
        phaseInfo = (try? d.decodeIfPresent([PhaseInfo].self, forKey: .phaseInfo)) ?? nil
        kb = (try? d.decodeIfPresent(Bool.self, forKey: .kb)) ?? nil
        talk = (try? d.decodeIfPresent([TalkLine].self, forKey: .talk)) ?? nil
        dtalk = (try? d.decodeIfPresent([TalkLine].self, forKey: .dtalk)) ?? nil
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(name, forKey: .name)
        try c.encode(mode, forKey: .mode)
        try c.encode(durationSec, forKey: .durationSec)
        try c.encodeIfPresent(bossHp, forKey: .bossHp)
        try c.encodeIfPresent(bossMove, forKey: .bossMove)
        try c.encodeIfPresent(bossX, forKey: .bossX)
        try c.encodeIfPresent(bossY, forKey: .bossY)
        try c.encodeIfPresent(mooksBreakable, forKey: .mooksBreakable)
        try c.encodeIfPresent(mookHits, forKey: .mookHits)
        try c.encodeIfPresent(mooksClear, forKey: .mooksClear)
        try c.encodeIfPresent(shipSkin, forKey: .shipSkin)
        try c.encodeIfPresent(bodyHit, forKey: .bodyHit)
        try c.encodeIfPresent(phases, forKey: .phases)
        try c.encodeIfPresent(phaseInfo, forKey: .phaseInfo)
        try c.encode(emitters, forKey: .emitters)
        try c.encode(formatVersion, forKey: .formatVersion)
        try c.encodeIfPresent(lifeMode, forKey: .lifeMode)
        try c.encodeIfPresent(lifeCount, forKey: .lifeCount)
        try c.encodeIfPresent(bgm, forKey: .bgm)
        try c.encodeIfPresent(themeBullets, forKey: .themeBullets)
        try c.encodeIfPresent(themeBackground, forKey: .themeBackground)
        try c.encodeIfPresent(themeShip, forKey: .themeShip)
        try c.encodeIfPresent(hideMarkers, forKey: .hideMarkers)
        try c.encodeIfPresent(waves, forKey: .waves)
        try c.encodeIfPresent(bossWarning, forKey: .bossWarning)
        try c.encodeIfPresent(bossDefeat, forKey: .bossDefeat)
        try c.encodeIfPresent(bossSize, forKey: .bossSize)
        try c.encodeIfPresent(mooks, forKey: .mooks)
        try c.encodeIfPresent(bossLook, forKey: .bossLook)
        try c.encodeIfPresent(mookLook, forKey: .mookLook)
        try c.encodeIfPresent(shot, forKey: .shot)
        try c.encodeIfPresent(rewardFx, forKey: .rewardFx)
        try c.encodeIfPresent(awaken, forKey: .awaken)
        try c.encodeIfPresent(forms, forKey: .forms)
        try c.encodeIfPresent(pm, forKey: .pm)
        try c.encodeIfPresent(pd, forKey: .pd)
        try c.encodeIfPresent(noCutIn, forKey: .noCutIn)
        try c.encodeIfPresent(previewStart, forKey: .previewStart)
        try c.encodeIfPresent(noPreview, forKey: .noPreview)
        try c.encodeIfPresent(kb, forKey: .kb)
        try c.encodeIfPresent(talk, forKey: .talk)
        try c.encodeIfPresent(dtalk, forKey: .dtalk)
        try c.encodeIfPresent(hx, forKey: .hx)
        try c.encodeIfPresent(hy, forKey: .hy)
        try c.encodeIfPresent(bmo, forKey: .bmo)
        try c.encodeIfPresent(mmo, forKey: .mmo)
    }

    public static let durations: [Mode: [Int]] = [
        .survive: [10, 20, 30, 45, 60, 90, 120],
        .boss: [0, 30, 60, 90, 120, 180],   // 0 は「時間無制限」(最長 unlimitedCapSec で打ち切る)
        .damage: [30, 60, 90, 120, 180],
        .sequence: [],   // 連戦の長さは、場面の合計(sanitized が計算する)
    ]

    /// 値の範囲を丸めた安全なステージを返す（試作の sanitize と同じ。HP は 50 刻み、小数は 2 桁、角度は整数に揃える）
    /// このステージで使っている、キャラクターのボス(連戦なら、場面ごとの全部)。公開には、持っている必要がある
    public var usedBosses: [BossCharacter] {
        var list: [BossCharacter] = []
        let looks = mode == .sequence ? (waves ?? []).filter { $0.kind == .boss }.map(\.bossLook) : (mode == .boss || mode == .damage ? [bossLook] : [])
        for look in looks {
            if let b = BossCharacter.of(look: look ?? 0), !list.contains(b) { list.append(b) }
        }
        return list
    }

    public func sanitized() -> Stage {
        func clamp(_ v: Double, _ lo: Double, _ hi: Double) -> Double {
            let f = v.isFinite ? v : 0
            return min(hi, max(lo, f))
        }
        func r2(_ v: Double) -> Double { (v * 100).rounded() / 100 }

        if mode == .sequence {
            var ws = (waves ?? []).prefix(Wave.maxWaves).map { $0.sanitized() }
            // 1UP は、次の場面があるボスだけ(最後のボスを倒したらクリアなので、付けない)
            if !ws.isEmpty { ws[ws.count - 1].oneUp = nil }
            let trimmed = name.isEmpty ? "名無しステージ" : String(name.prefix(20))
            let lm = effectiveLifeMode, lc = effectiveLifeCount
            let isDefaultLife = lm == .lives && lc == 1
            let seqDur = Stage.sequenceTotalSeconds(Array(ws))
            let pStart = Stage.sanitizedPreviewStart(previewStart, durationSec: seqDur)
            return Stage(name: trimmed, mode: .sequence, durationSec: seqDur, bossHp: nil, bossMove: nil,
                         emitters: [], formatVersion: DanmakuConfig.formatVersion,
                         lifeMode: isDefaultLife ? nil : lm, lifeCount: isDefaultLife ? nil : lc,
                         bgm: (bgm.map { (0..<Stage.bgmCount).contains($0) } ?? false) && bgm != 1 ? bgm : nil,
                         themeBullets: lookBullets == .classic ? nil : lookBullets,
                         themeBackground: lookBackground == .classic ? nil : lookBackground,
                         themeShip: lookShip == .classic ? nil : lookShip,
                         hideMarkers: hideMarkers == true ? true : nil, waves: Array(ws), bossWarning: nil, bossDefeat: nil,
                         bossSize: nil, mooks: nil, bossLook: nil, mookLook: nil, shot: shot == .standard ? nil : shot, rewardFx: Reward.sanitizedFx(rewardFx),
                         previewStart: pStart, noPreview: noPreview == true ? true : nil)
        }
        let allowed = Stage.durations[mode]!
        // 選択肢にない値は、標準の長さに丸める(生き残りは20秒、ボス戦とダメージ勝負は60秒)
        let d = allowed.contains(durationSec) ? durationSec : (mode == .survive ? 20 : 60)
        let isBoss = mode == .boss
        let hp = isBoss ? Int((clamp(Double(bossHp ?? 400), 100, 1000) / Double(Stage.bossHpStep)).rounded()) * Stage.bossHpStep : nil
        let isBossMode = mode == .boss || mode == .damage
        let look = isBossMode ? Wave.sanitizedBossLook(bossLook) : nil
        let mv = isBossMode ? Int(clamp(Double(bossMove ?? 0), 0, Double(Simulation.bossMoveCount - 1)).rounded()) : nil
        let trimmed = name.isEmpty ? "名無しステージ" : String(name.prefix(20))
        let pStart = Stage.sanitizedPreviewStart(previewStart, durationSec: d)
        let nPh = isBossMode ? (Wave.sanitizedPhaseCount(phases) ?? 3) : 3
        var ems = emitters.prefix(DanmakuConfig.maxEmitters).map { m in
            Emitter(t: Wave.allowedPattern(m.t, look: look),
                    x: r2(clamp(m.x, 0, 1)), y: r2(clamp(m.y, 0, Emitter.maxY)),
                    s: r2(clamp(m.s, 0, 180)), e: r2(clamp(m.e, 0, 180)),
                    i: r2(clamp(m.i, 0.05, Emitter.maxInterval)), c: Int(clamp(Double(m.c), 1, Double(Emitter.maxCount))),
                    v: r2(clamp(m.v.isFinite ? m.v : 1, Emitter.speedRange.lowerBound, Emitter.speedRange.upperBound)), r: clamp(m.r, -90, 90).rounded(),
                    // 生き残りでは段階を使わない(ボス戦で段階を選んでから生き残りに変えると、サーバーに断られて投稿できなかった)
                    k: Int(clamp(Double(m.k), 0, Double(Emitter.lastColor))), ph: mode == .survive ? 0 : Emitter.sanitizedPhase(m.ph, count: nPh),
                    p: mode == .survive ? 0 : (m.p == 1 ? 1 : 0),
                    a: m.canRotate ? Wave.sanitizedAngle(m.a) : 0,
                    path: m.t == .custom ? PathData.sanitized(m.path) : nil,
                    sh: Emitter.sanitizedShape(m.sh), mir: m.mir == 1 ? 1 : nil, aim: Emitter.sanitizedAim(m.aim, pattern: Wave.allowedPattern(m.t, look: look)),
                    yr: Emitter.sanitizedHeightRange(m.yr, pattern: Wave.allowedPattern(m.t, look: look)),
                    sz: m.sz, om: m.om, jr: m.jr,
                    bc: Emitter.beamPatterns.contains(m.t) ? m.bc : nil, bf: Emitter.beamPatterns.contains(m.t) ? m.bf : nil,
                    rv: m.rv, mv: mode == .survive || m.p == 1 ? m.mv : nil, mw: m.mw, mt: m.mt,
                    bn: m.bn, bo: m.bo, bb: m.bb, hl: Emitter.healPatternOK(m.t) ? m.hl : nil, gz: m.gz, gt: m.gt,
                    mr: m.mr, ma: m.ma, bk: m.bk, cv: m.cv, ow: m.ow, fo: m.fo,
                    bs: isBossMode ? m.bs : nil, ub: m.ub, bw: m.bw, cr: m.cr, fx: m.fx)
        }
        ems = Emitter.fixedRiders(ems)
        // 耐久: 標準(ライフ1)は未指定に揃える。サーバーの検証と同じ丸め方
        let lm = effectiveLifeMode, lc = effectiveLifeCount
        let isDefaultLife = lm == .lives && lc == 1
        var out = Stage(name: trimmed, mode: mode, durationSec: d, bossHp: hp, bossMove: mv,
                     emitters: mode == .survive ? Wave.fixedTiming(Array(ems), limit: d) : Array(ems), formatVersion: DanmakuConfig.formatVersion,
                     lifeMode: isDefaultLife ? nil : lm, lifeCount: isDefaultLife ? nil : lc,
                     // 標準の曲と同じ指定は保存しない(範囲外も標準に戻す)
                     bgm: (bgm.map { (0..<Stage.bgmCount).contains($0) } ?? false) && bgm != (mode == .survive ? 0 : 1) ? bgm : nil,
                     // 標準と同じ指定は保存しない
                     themeBullets: lookBullets == .classic ? nil : lookBullets,
                     themeBackground: lookBackground == .classic ? nil : lookBackground,
                     themeShip: lookShip == .classic ? nil : lookShip,
                     // 予告を出さないときだけ保存する(出す=標準は保存しない)。出さない設定は、生き残りのステージだけ(ボス戦には予告がない)
                     hideMarkers: (hideMarkers == true && mode == .survive) ? true : nil,
                     bossWarning: (bossWarning == true && (mode == .boss || mode == .damage)) ? true : nil,
                     bossDefeat: mode == .boss ? Wave.sanitizedDefeat(bossDefeat) : nil,
                     bossSize: isBossMode ? (Wave.isCharacter(look) ? Wave.sanitizedCharacterSize(bossSize) : Wave.sanitizedSize(bossSize)) : nil,
                     mooks: Wave.sanitizedMooks(mooks),
                     bossLook: look,
                     mookLook: mooks == nil ? nil : Wave.sanitizedLook(mookLook),
                     shot: shot == .standard ? nil : shot,
                     rewardFx: Reward.sanitizedFx(rewardFx),
                     awaken: isBossMode ? Wave.sanitizedAwaken(awaken, phases: nPh) : nil,
                     previewStart: pStart, noPreview: noPreview == true ? true : nil,
                     bossX: isBossMode ? Wave.sanitizedHome(bossX, 0.2, 0.8, 0.5) : nil,
                     bossY: isBossMode ? Wave.sanitizedHome(bossY, 0.1, 0.3, 0.2) : nil)
        out.mooksBreakable = (out.mooks != nil && mooksBreakable == true) ? true : nil
        out.mookHits = out.mooksBreakable == true ? Wave.sanitizedMookHits(mookHits) : nil
        out.mooksClear = (mooksClear == true && Wave.canClearByMooks(survive: mode == .survive, breakable: out.mooksBreakable == true, emitters: out.emitters)) ? true : nil
        out.shipSkin = Stage.sanitizedSkin(shipSkin)
        out.bodyHit = (isBossMode && bodyHit == true) ? true : nil
        out.phases = isBossMode ? Wave.sanitizedPhaseCount(phases) : nil
        out.phaseInfo = isBossMode ? PhaseInfo.sanitized(phaseInfo, count: nPh) : nil
        out.forms = isBossMode ? Wave.sanitizedForms(forms, phases: nPh, look: look) : nil
        out.pm = isBossMode ? Wave.sanitizedPhaseMoves(pm, phases: nPh, base: mv ?? 0) : nil
        out.pd = mode == .boss ? Wave.sanitizedPhaseHolds(pd, phases: nPh) : nil
        if isBossMode, let q = Wave.sanitizedPhaseHomes(hx, hy, phases: nPh, baseX: out.bossX, baseY: out.bossY) { out.hx = q.x; out.hy = q.y }
        out.bmo = isBossMode ? EnemyMotion.sanitized(bmo) : nil
        out.mmo = out.mooks == nil ? nil : EnemyMotion.sanitized(mmo)
        out.noCutIn = (isBossMode && BossCharacter.isGiant(look: look) && noCutIn == true) ? true : nil
        out.kb = isBossMode && kb == true ? true : nil
        out.talk = isBossMode ? TalkLine.sanitized(talk) : nil
        out.dtalk = mode == .boss ? TalkLine.sanitized(dtalk) : nil
        if out.forms != nil || BossCharacter.isGiant(look: look) { out.awaken = nil }
        return out
    }
}
