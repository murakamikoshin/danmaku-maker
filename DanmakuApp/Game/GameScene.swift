import SpriteKit
import DanmakuCore

/// 描画と入力だけを担当するシーン。計算は DanmakuCore.Simulation に任せ、固定ステップ(1/120秒)で進める
final class GameScene: SKScene {
    private static let W = CGFloat(DanmakuConfig.width)
    private static let H = CGFloat(DanmakuConfig.height)
    /// ドラッグ量に掛ける倍率
    private static let dragScale = 1.2

    private(set) var sim: Simulation
    var onTime: ((Double) -> Void)?
    /// ライフ(HP)の残り・最大・ボスに与えたダメージ。変わったときだけ呼ぶ
    var onStatus: ((Int, Int, Int) -> Void)?
    private var lastStatus = (-1, -1, -1)
    var onFinish: ((Simulation, [Move]) -> Void)?
    /// 1 ステップ進むごとに呼ぶ(弾幕バトルで、相手のボットを同じ歩調で進める・自分の位置を送るため)
    var onStep: ((Simulation) -> Void)?
    /// 弾幕バトルの相手の自機(薄く出す)。毎フレーム聞く。nil なら出さない。alive が false になると弾けて消える
    var ghostPosition: (() -> (x: Double, y: Double, alive: Bool)?)?
    private var ghostNode: SKSpriteNode?
    /// 弾幕バトルで乱入してくるボス(絵だけ。当たり判定はない。弾は、ステージの発射台が撃つ)
    var invasions: [RankedStage.Invasion] = []
    private var invasionWarned = Set<Int>()
    private var invasionNode: SKSpriteNode?
    private var invasionIndex: Int?
    private var invasionArt: BossSprites.Art?
    private let invasionLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    private var ghostGone = false

    private var moves: [Move] = []
    private var accumulator = 0.0
    private var lastTime: TimeInterval?
    private var pending = CGPoint.zero
    private var touchLast: CGPoint?
    private var finished = false
    /// 弾幕バトルの 3・2・1 の間は、時間を進めない(SpriteView が場面の一時停止を解くことがあるので、止めるのは自分で持つ)。
    /// 止めている間の指の動きも捨てる(始まった瞬間に、ためた分だけ飛ばないように)
    var holding = false
    /// ボスが出る前の会話(1.6.0)を出すか。対戦では出さない(相手を待たせないため)
    var talkEnabled = true
    /// いま出している会話(残りの行)。出している間は、ゲームの時間を止める(リプレイ・記録には影響しない)
    private var talkLines: [TalkLine] = []
    private var talkIndex = 0
    private let talkNode = SKNode()
    private let talkPanel = SKShapeNode()
    private let talkName = SKLabelNode()
    private let talkText = SKLabelNode()
    private let talkHint = SKLabelNode()
    private let talkSkip = SKLabelNode()
    private var talkActive: Bool { talkIndex < talkLines.count }
    private var pendingTalk: [TalkLine]?
    /// やられる直前のせりふ(1.6.0)を出し終えた場面の番号(1つの場面で1回だけ)
    private var lastWordsShown = Set<Int>()
    /// やられる直前のせりふを出すために止めた、ボスを倒す1歩の入力。せりふのあとで、同じ入力のまま進める(計算・リプレイは変わらない)
    private var heldMove: Move?
    /// 次のステップで終える(弾幕バトルで、相手が落ちて勝ちが決まったとき)。記録はそこまで
    private var stopRequested = false

    private let skin: Skin
    private let bulletTextures: [SKTexture]
    /// じぶんの画像の弾の大きさの倍率(色ごと。見た目だけ。標準の絵は nil = テクスチャの大きさのまま)
    private var customBulletScale: [CGFloat?] = []
    /// じぶんの弾の画像を、進む向きに回すか(色ごと。1.6.3)
    private var customBulletRotate: [Bool] = []
    /// 耐久の段階の残り秒数
    private let holdLabel: SKLabelNode = {
        let n = SKLabelNode(fontNamed: "DelaGothicOne-Regular")
        n.fontSize = 15; n.fontColor = Palette.gold; n.zPosition = 8; n.isHidden = true
        n.verticalAlignmentMode = .top
        n.position = CGPoint(x: GameScene.W / 2, y: GameScene.H - 12)
        return n
    }()
    /// ブーメランの弾の絵(🪃の形。弾の色ごと)
    private let boomerangTextures: [SKTexture]
    private let barTextures: [SKTexture]
    private let roundTextures: [SKTexture]
    private let shipNode: SKSpriteNode
    private let shipSkinFrames: [SKTexture]
    private let bossNode: SKSpriteNode
    /// ボスの動きの演出(見た目だけ): 前のフレームの位置と、残像を出す間引き用の数
    private var lastBossPoint: CGPoint?
    private var ghostTick = 0
    private var bossTexture: SKTexture
    private var bossFlashTexture: SKTexture
    private var customBossTextures: (SKTexture, SKTexture)?
    /// 専用の絵を持つボス(堕天使など)の待機アニメ。通常の姿と、覚醒した姿
    private var characterNormal: BossSprites.Art?
    private var characterAwakened: BossSprites.Art?
    /// 覚醒の演出: 覚醒した瞬間のステージ時刻(演出中だけ入っている)と、演出を出したか・衝撃波を出したか
    private var awakenStartT: Double?
    private var awakenShown = false
    private var awakenRingShown = false
    /// 覚醒した段階の名前・必殺技の名前を出し始める時刻と、その段階。覚醒の演出が、名前を出す間(banner 1.2秒)を
    /// まるごと使うので、演出が終わってから出す(1.7.2。それまでは、覚醒と同じ段階の名前が一度も出なかった)
    private var awakenTitle: (at: Double, phase: Int)?
    private let awakenOverlay = SKSpriteNode(color: .white, size: CGSize(width: 360, height: 540))
    /// 覚醒の演出の長さ(秒)と、姿が変わる時刻。ボスの段階が変わる間(Simulation の banner 1.2秒)に収める
    private static let awakenLength = 1.2
    private static let awakenSwap = 0.45
    private var mookNodes: [SKSpriteNode] = []
    /// 雑魚の絵が、どの発射台のものか(倒された雑魚を消すため)
    private var mookEmitterIndex: [Int] = []
    /// 倒されて、もう消した雑魚(発射台の番号)
    private var mookGone: Set<Int> = []
    /// 「雑魚を全部倒したら次へ」で場面を抜けた回数(画面に出したぶん)
    private var shownMookClears = 0
    private var bulletNodes: [SKSpriteNode] = []
    /// 弾の演出(1.7.0)。演出つきの弾があるステージで、遊ぶ人がオフにしていないときだけ作る
    private var bulletFxLayer: BulletFxLayer?
    /// じぶんの画像の動き(1.7.0): ボス・自機・雑魚の GIF と、攻撃・移動のときの別の画像。なければ空
    private var bossAnim = CustomAnimSet(), shipAnim = CustomAnimSet(), mookAnim = CustomAnimSet()
    private var useCustomMook = false
    /// 攻撃・移動の絵を選ぶための、前のコマの自機の位置と、最後に動いた時刻
    private var animLastShip: CGPoint?, shipMovedAt = -10.0, bossMovedAt = -10.0
    /// 横に動いたときの、ボスの傾き(絵だけの動きと足し合わせるので、別に持つ)
    private var bossTilt: CGFloat = 0
    /// 雑魚の、いまの本当の位置(絵だけの動きを足す前)
    private var mookBase: [CGPoint] = []
    /// 深海の魔女「深淵」の暗転(提灯と自機のまわりだけ見える)。見た目だけで、計算には関わらない
    private let darkNode = SKShapeNode()
    /// ぷにまるの瞬間移動の行き先に出す予告の印(見た目だけ)
    private var warpMarks: [SKShapeNode] = []
    /// チャージビームの光線(外側の光と、白い芯)。使い回す
    private var beamNodes: [(glow: SKShapeNode, core: SKShapeNode)] = []
    /// 爆風(隕石・地雷の爆発)の円。使い回す
    private var blastNodes: [SKShapeNode] = []
    /// 予告の印(弾幕パック4の警報の豪雨・包囲網)。当たらない。点線の帯・円で、だんだん濃く
    private var markNodes: [SKShapeNode] = []
    private var blastRadii: [CGFloat] = []
    private var shotNodes: [SKSpriteNode] = []
    private var markers: [SKShapeNode] = []
    private var starNodes: [(node: SKSpriteNode, y: Double, v: Double)] = []
    private let barFill = SKSpriteNode(color: Palette.gold, size: CGSize(width: 1, height: 5))
    private let centerLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    /// 必殺技の段階で、名前の上に出す小さな「必殺技」の文字
    private let specialLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    /// 段階の名前・必殺技の名前の演出(帯のカットインなど)。演出がオフのとき・エディタの見本では作らず、
    /// 真ん中の文字だけ(centerLabel と specialLabel)で出す
    private var phaseBanner: PhaseBanner?
    /// 必殺技の効果音を鳴らした見出し(場面と段階)。同じ見出しで二度鳴らさない
    private var soundedBanner = ""
    /// 落ちてくる1UP(連戦で、1UP を付けたボスを倒したとき)
    private let oneUpNode = SKNode()
    private var barSeparators: [SKSpriteNode] = []
    /// 演出(警告・撃破)を出すか。遊ぶ人の設定でオフにできる
    private let effectsOn: Bool
    /// 広告でもらった報酬の演出(自分の端末だけの見た目。計算には関わらない)
    private let fx: RewardFX
    /// 自機の弾の濃さ(設定の「自機の弾を薄く」で 0.35)
    private let shotAlpha: CGFloat
    private var fxFrame = 0
    private var fxLastLife = 0
    private var auraNode: SKNode?
    private var shownWave = -1
    private var shownDefeats = 0
    /// 最後のボスを倒したとき、爆発を見せてから結果を出すための待ち(秒)
    private var finishDelay = 0.0
    /// 120コマ/秒でも60コマ/秒と同じ見た目にするための時計: 前の描画からの秒数と、1/60 秒の区切りをまたいだか
    private var lastRenderTime: TimeInterval?
    private var renderDt = 1.0 / 60.0
    private var tick60 = false
    private var lastTick60 = -1
    private var warningLeft = 0.0
    /// 警告の音をまだ鳴らしていない(シーンが動き出した最初のコマで鳴らす)
    private var warningSoundPending = false
    private let warningOverlay = SKSpriteNode(color: UIColor(red: 1, green: 0.1, blue: 0.2, alpha: 1), size: CGSize(width: 360, height: 540))
    private let waveLabel = SKLabelNode(fontNamed: "AvenirNext-Heavy")
    /// 竜王の場面の演出(竜王が出るステージだけ)と、画面のゆれ・寄りに使うカメラ
    private var dragonLayer: DragonLayer?
    /// 羊王の場面の演出(羊王が出るステージだけ。1.8.0)。竜王と同じ仕組みで、場面ごとにどちらかを使う
    private var sheepLayer: SheepLayer?
    /// いまの場面で使う絵と演出(竜王か羊王か)
    private var giantWho: DragonArt.Who = .dragon
    private var giantLayer: GiantLayer? { giantWho == .sheep ? sheepLayer : dragonLayer }
    /// 竜王の姿のうち、このステージで使うもの(待機の絵を先に塗っておく)
    private var dragonForms: Set<Int> = []
    /// いま塗ってある技の絵の姿と、姿が変わったあと1コマに1つずつ塗る残りの動き
    private var dragonTexForm = -1
    private var dragonMoveAnims: [String] = []
    private var dragonPending: [String] = []
    private var dragonCamera: SKCameraNode?
    private var dragonActive = false

    /// エディタの見本(竜王の技)として、小さな枠の中で動かす。自機は当たらず、効果音を鳴らさず、指で動かさない。
    /// 本物のゲームが動いている間は止まる(重くしないため)
    let isPreview: Bool
    /// 本物のゲーム(弱い参照。数を数えると、片付け漏れや止めたままの対戦で見本が止まり続けたので、実際に動いているかで決める)
    private static let liveScenes = NSHashTable<GameScene>.weakObjects()
    /// 本物のゲームが画面に出て動いているか(見本は、動いていないときだけ進める)
    /// 動かす見本は1つだけ(いちばん最後に作り直したもの)。連戦で竜王の見本がいくつも並んでも、同時に動かして重くしない
    private static weak var activePreview: GameScene?
    static var liveGameRunning: Bool { liveScenes.allObjects.contains { $0.view != nil && !$0.isPaused && !$0.finished } }
    /// 竜王の絵を使っている場面の数(0 になったら、塗った絵を捨てる。見本と本物が同時にあるときに、相手の絵を消さない)
    private static var dragonScenes = 0

    /// エディタの「段階からテスト」: ボスを第 n 段階から始める(始まる前に呼ぶ。1 は何もしない)
    func startAtPhase(_ n: Int) { sim.skipToPhase(n) }

    init(stage: Stage, loadout: Loadout = Loadout(), effects: Bool = true, rewardFX: RewardFX = .none, preview: Bool = false) {
        isPreview = preview
        effectsOn = effects
        // 設定で「自機のまわりの演出」を切っていれば、ごほうびの演出のうち自機まわりのもの(オーラ・軌跡・被弾の光)を出さない
        var f = rewardFX
        if !preview && !CosmeticsStore.shared.shipFxOn { f.aura = nil; f.trail = nil; f.hitSpark = nil }
        fx = f
        shotAlpha = !preview && CosmeticsStore.shared.dimShots ? 0.35 : 1
        // ランダムの狙い方は、遊んだ月(UTC)の並びで撃つ(同じ月のあいだは毎回同じ)
        sim = Simulation(stage: stage, shotType: loadout.shot, month: Simulation.month(of: Date()))
        // 弾・背景・自機は別々のテーマを選べる
        var skin = Skin.of(loadout.bullets)
        let bg = Skin.of(loadout.background)
        skin.background = bg.background; skin.star = bg.star
        let ship = Skin.of(loadout.ship)
        skin.shipColor = ship.shipColor; skin.shipShape = ship.shipShape
        self.skin = skin
        // 自分の画像(購入者のみ)。画像がなければ標準の絵に戻る
        // 弾は、色ごとに別の画像を選べる(1.5.2)。画像のない色は、標準の絵
        let standardBullets = SpriteFactory.bullets(loadout.bullets)
        if loadout.customBullet {
            let own = (0..<standardBullets.count).map { CustomImageStore.bullet(color: $0) }
            bulletTextures = own.enumerated().map { k, o in o.map { SpriteFactory.customBullet($0.image) } ?? standardBullets[k] }
            customBulletScale = own.map { $0.map(\.scale) }
            customBulletRotate = (0..<standardBullets.count).map { CustomImageStore.bulletRotates(color: $0) }
        } else {
            bulletTextures = standardBullets
        }
        boomerangTextures = SpriteFactory.boomerangs(loadout.bullets)
        barTextures = SpriteFactory.bars(loadout.bullets)
        roundTextures = SpriteFactory.rounds(loadout.bullets)
        // ドット絵の自機(招待のごほうび)。自分の画像を使うときは、そちらを優先する
        let skinFrames = (loadout.customShip && SpriteFactory.custom(.ship) != nil) ? [] : (loadout.shipSkin.map(ShipSkin.textures) ?? [])
        shipSkinFrames = skinFrames
        shipNode = SKSpriteNode(texture: skinFrames.first ?? (loadout.customShip ? SpriteFactory.custom(.ship) : nil) ?? SpriteFactory.ship(loadout.ship))
        if loadout.customBoss, let t = SpriteFactory.custom(.boss), let f = SpriteFactory.custom(.boss, flash: true) {
            bossTexture = t; bossFlashTexture = f
            customBossTextures = (t, f)
        } else {
            bossTexture = SpriteFactory.boss(flash: false); bossFlashTexture = SpriteFactory.boss(flash: true)
        }
        bossNode = SKSpriteNode(texture: bossTexture)
        if loadout.customBoss { bossAnim = CustomAnimSet(slot: .boss) }
        if loadout.customShip { shipAnim = CustomAnimSet(slot: .ship) }
        useCustomMook = loadout.customMook && CustomImageStore.exists(.mook)
        if useCustomMook { mookAnim = CustomAnimSet(slot: .mook) }
        if stage.usedBosses.contains(.sheep) { sheepLayer = SheepLayer() }
        if stage.usedBosses.contains(.dragon) { dragonLayer = DragonLayer() }
        if dragonLayer != nil || sheepLayer != nil {
            // 選ばれた姿(選んでいなければ、通常と覚醒の蒼炎)
            let picked = (stage.forms ?? []) + (stage.waves ?? []).flatMap { $0.forms ?? [] }
            // 見本は姿が変わらないので、通常だけ(使わない蒼炎の絵を塗らない)
            dragonForms = Set((picked.isEmpty ? (preview ? [0] : [0, 1]) : picked).map { min(max($0, 0), 3) })
        }
        #if DEBUG
        sim.invincible = ProcessInfo.processInfo.arguments.contains("-uitest-invincible")
        #endif
        if preview { sim.invincible = true }
        super.init(size: CGSize(width: GameScene.W, height: GameScene.H))
        isUserInteractionEnabled = !preview
        if !preview { GameScene.liveScenes.add(self) } else { GameScene.activePreview = self }
        if dragonLayer != nil || sheepLayer != nil { GameScene.dragonScenes += 1 }
        scaleMode = .aspectFit
        backgroundColor = skin.background
        buildNodes()
        if CosmeticsStore.shared.bulletFxOn, stage.usesBulletFx { bulletFxLayer = BulletFxLayer(parent: self) }
    }

    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) is not used") }

    deinit {
        if dragonLayer != nil || sheepLayer != nil {
            GameScene.dragonScenes -= 1
            // すぐ捨てると、エディタでスクロールして見本が出入りするたびに塗り直して重いので、少し待つ
            if GameScene.dragonScenes == 0 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 5) { if GameScene.dragonScenes == 0 { DragonArt.purge() } }
            }
        }
    }

    /// 効果音(見本では鳴らさない)
    private func se(_ e: AudioManager.Effect) { if !isPreview { AudioManager.shared.se(e) } }

    private func pos(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: GameScene.H - y) }

    /// 爆風: 予告の間は赤い円(だんだん濃く)、当たる間は明るいオレンジの円
    private func drawBlast(_ b: Bullet, slot: Int) {
        while blastNodes.count <= slot {
            let n = SKShapeNode()
            n.zPosition = 3.4
            addChild(n)
            blastNodes.append(n)
            blastRadii.append(-1)
        }
        let n = blastNodes[slot]
        let r = CGFloat(b.radius)
        if blastRadii[slot] != r {
            n.path = CGPath(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2), transform: nil)
            blastRadii[slot] = r
        }
        n.position = pos(b.x, b.y)
        n.isHidden = false
        if b.blastActive {
            let f = CGFloat(min(1, (b.age - b.fuse) / DanmakuConfig.blastActive))
            n.fillColor = UIColor.orange.withAlphaComponent(0.75 * (1 - f) + 0.2)
            n.strokeColor = UIColor.white.withAlphaComponent(0.9 * (1 - f))
            n.lineWidth = 3
        } else {
            let p = CGFloat(b.fuse > 0 ? min(1, b.age / b.fuse) : 1)
            n.fillColor = UIColor.red.withAlphaComponent(0.08 + 0.15 * p)
            n.strokeColor = UIColor.red.withAlphaComponent(0.5 + 0.4 * p)
            n.lineWidth = 2
        }
    }

    /// 予告の印(パック4): 縦の帯か円を、赤い点線で。消える直前ほど濃く(エディタの見本と同じ形)
    private func drawMark(_ b: Bullet, slot: Int) {
        while markNodes.count <= slot {
            let n = SKShapeNode()
            n.zPosition = 3.3
            addChild(n)
            markNodes.append(n)
        }
        let n = markNodes[slot]
        let r = CGFloat(b.u1)
        let rect = b.markIsCircle ? CGRect(x: -r, y: -r, width: r * 2, height: r * 2) : CGRect(x: -r, y: -GameScene.H / 2, width: r * 2, height: GameScene.H)
        let base = b.markIsCircle ? CGPath(ellipseIn: rect, transform: nil) : CGPath(rect: rect, transform: nil)
        n.path = base.copy(dashingWithPhase: 0, lengths: [6, 4])
        n.position = pos(b.x, b.y)
        n.isHidden = false
        let p = CGFloat(b.fuse > 0 ? min(1, b.age / b.fuse) : 1)
        n.fillColor = UIColor.red.withAlphaComponent(0.06 + 0.14 * p)
        n.strokeColor = UIColor.red.withAlphaComponent(0.45 + 0.45 * p)
        n.lineWidth = 2
    }

    /// チャージビーム: ためている間は細い予告線(だんだん濃く太く)、撃っている間は太い光線と白い芯
    private func drawBeam(_ b: Bullet, slot: Int) {
        while beamNodes.count <= slot {
            let glow = SKShapeNode(), core = SKShapeNode()
            glow.zPosition = 3.5; glow.lineCap = .round; glow.glowWidth = 0
            core.lineCap = .round; core.strokeColor = .white
            glow.addChild(core)
            addChild(glow)
            beamNodes.append((glow, core))
        }
        let (glow, core) = beamNodes[slot]
        let path = CGMutablePath()
        path.move(to: pos(b.x, b.y))
        path.addLine(to: pos(b.x + b.vx * b.beamLength, b.y + b.vy * b.beamLength))
        glow.path = path; core.path = path
        glow.isHidden = false
        let color = skin.bulletColors[min(max(b.color, 0), skin.bulletColors.count - 1)]
        let look = BeamLook(b)
        // 黒っぽい暗い色の予告線は、背景に溶けて見えないので、明るい灰色で出す
        glow.strokeColor = (look.firing || !Skin.isDark(color) ? color : UIColor(white: 0.8, alpha: 1)).withAlphaComponent(look.alpha)
        glow.lineWidth = look.width
        glow.glowWidth = look.firing ? 4 : 0
        core.isHidden = !look.firing
        core.lineWidth = look.coreWidth
        core.alpha = look.alpha
    }

    /// 暗転の印(死神ではなく魔女の「深淵」)があるあいだ、画面を暗くして、提灯と自機のまわりだけ見せる
    private func updateDarkness(_ bs: [Bullet]) {
        guard let mark = bs.first(where: { $0.script == Bullet.darkScript }) else {
            if !darkNode.isHidden { darkNode.isHidden = true }
            return
        }
        if darkNode.parent == nil {
            darkNode.zPosition = 4.5
            darkNode.strokeColor = .clear
            darkNode.fillColor = UIColor(red: 0.01, green: 0.02, blue: 0.08, alpha: 1)
            addChild(darkNode)
        }
        // 出てくるときと消えるときは、なめらかに
        let fade = max(0, min(1, min(mark.age / 0.4, (mark.fuse - mark.age) / 0.6)))
        let W = CGFloat(GameScene.W), H = CGFloat(GameScene.H)
        let path = CGMutablePath()
        path.addRect(CGRect(x: 0, y: 0, width: W, height: H))
        let lamp = pos(mark.x, mark.y), me = pos(sim.player.x, sim.player.y)
        path.addEllipse(in: CGRect(x: lamp.x - 46, y: lamp.y - 46, width: 92, height: 92))
        path.addEllipse(in: CGRect(x: me.x - 44, y: me.y - 44, width: 88, height: 88))
        darkNode.path = path
        darkNode.alpha = 0.93 * fade
        darkNode.isHidden = false
    }

    /// 弾の絵そのものに付ける演出(1.7.0)。演出のない弾に使い回すときは、元に戻す
    private func applyFx(_ fx: BulletFx, _ b: Bullet, _ n: SKSpriteNode, total: Int, index: Int, time: TimeInterval) {
        guard !fx.isEmpty else {
            if !b.heal { n.colorBlendFactor = 0 }
            n.userData = nil
            return
        }
        if n.userData == nil { n.userData = [:] }   // 演出を付けた印(使い回すときに戻すため)
        var color = skin.bulletColors[min(max(b.color, 0), skin.bulletColors.count - 1)]
        if fx.contains(.spin) { n.zRotation -= BulletFxArt.spin(b) }
        if fx.contains(.hue), !b.heal {
            color = BulletFxArt.hue(color, age: b.fxAge)
            n.color = color; n.colorBlendFactor = 0.75
        } else if !b.heal { n.colorBlendFactor = 0 }
        let full = min(n.size.width, n.size.height)
        // 大きさは、使い回すたびに弾の本来の大きさへ直されるので、ここで掛けるだけでよい(拡大率を使うと size の値まで変わってしまう)
        let k = CGFloat(fx.birthScale(age: b.fxAge))
        if k != 1 { n.size = CGSize(width: n.size.width * k, height: n.size.height * k) }
        bulletFxLayer?.draw(b, at: n.position, size: full, color: b.heal ? .green : color, total: total, time: time, index: index)
    }

    /// 瞬間移動する弾の行き先(移る 0.5 秒前から)に、点滅する輪を出す
    private func updateWarpMarks(_ bs: [Bullet]) {
        var used = 0
        for b in bs where b.script == Bullet.warpScript && b.homeLeft == 1 {
            while warpMarks.count <= used {
                let n = SKShapeNode(circleOfRadius: 12)
                n.strokeColor = UIColor(red: 1, green: 0.35, blue: 0.5, alpha: 1); n.fillColor = .clear; n.lineWidth = 2; n.zPosition = 4.6
                addChild(n); warpMarks.append(n)
            }
            let n = warpMarks[used]
            n.isHidden = false
            n.position = pos(b.u2, b.u3)
            let p = max(0, min(1, (b.fuse - b.age) / 0.5))
            n.setScale(0.5 + p)
            n.alpha = CGFloat(0.4 + 0.6 * (1 - p))
            used += 1
        }
        for i in used..<warpMarks.count where !warpMarks[i].isHidden { warpMarks[i].isHidden = true }
    }

    // MARK: ボスの構え・技中・硬直(見た目だけ。計算には関わらない)

    private var bossAction: BossSprites.Action?
    private var bossActionStart = 0.0

    /// 撃つ少し前に「構え」、撃っている間は「技中」(ループ)、撃ち終わると「硬直」、そのあと待機。絵がないボスは待機のまま
    private func updateBossAction(art: BossSprites.Art) {
        let now = sim.t, w = sim.waveT
        let windup = Double(art.actions[.windup]?.frames.count ?? 0) * art.actionFrameDuration
        let recover = Double(art.actions[.recover]?.frames.count ?? 0) * art.actionFrameDuration
        let shooting = sim.lastShotWaveT >= 0 && w - sim.lastShotWaveT < 0.3
        switch bossAction {
        case nil:
            if shooting, art.actions[.attack] != nil { bossAction = .attack; bossActionStart = now }
            else if let next = sim.untilNextShot, windup > 0, next <= windup { bossAction = .windup; bossActionStart = now - max(0, windup - next) }
        case .windup?:
            if shooting { bossAction = .attack; bossActionStart = now }
        case .attack?:
            if !shooting { bossAction = recover > 0 ? .recover : nil; bossActionStart = now }
        case .recover?:
            if shooting { bossAction = .attack; bossActionStart = now }
            else if now - bossActionStart >= recover { bossAction = nil }
        }
    }

    private func bossFrames(art: BossSprites.Art) -> ([SKTexture], [SKTexture]) {
        updateBossAction(art: art)
        if let a = bossAction, let set = art.actions[a] { return (set.frames, set.flash) }
        return (art.frames, art.flashFrames)
    }

    private func bossFrameIndex(count: Int, art: BossSprites.Art) -> Int {
        // 待機: コマ数と 1 コマの長さは、絵ごと(ふつうは 8 コマ・7/60 秒。ノエルは 16 コマ・0.08 秒)
        guard let a = bossAction else { return Int(max(0, sim.t) / art.frameDuration) % max(1, count) }
        let k = Int(max(0, sim.t - bossActionStart) / (a == .attack ? art.attackFrameDuration : art.actionFrameDuration))
        return a == .attack ? k % count : min(k, count - 1)
    }

    private func buildNodes() {
        let W = GameScene.W, H = GameScene.H
        var rng = Mulberry32(seed: 7)
        for _ in 0..<70 {
            let x = rng.next() * Double(W), y = rng.next() * Double(H)
            let s = rng.next() * 1.4 + 0.3, v = rng.next() * 30 + 10
            let n = SKSpriteNode(color: skin.star, size: CGSize(width: s, height: s))
            n.zPosition = 0
            n.position = pos(x, y)
            addChild(n)
            starNodes.append((n, y, v))
        }
        bossNode.zPosition = 2
        bossNode.isHidden = !sim.isBoss
        addChild(bossNode)
        if dragonLayer != nil || sheepLayer != nil {
            if let d = dragonLayer { d.root.isHidden = true; addChild(d.root) }
            if let d = sheepLayer { d.root.isHidden = true; addChild(d.root) }
            let cam = SKCameraNode()
            cam.position = CGPoint(x: W / 2, y: H / 2)
            addChild(cam)
            camera = cam
            dragonCamera = cam
        }
        shipNode.zPosition = 3
        addChild(shipNode)
        if shipSkinFrames.count > 1 {
            shipNode.run(.repeatForever(.animate(with: shipSkinFrames, timePerFrame: 0.12, resize: false, restore: false)))
        }
        // 設定「当たり判定の点」がオンなら、どの自機にも中心に白い点を重ねる(絵に点がないドット絵の自機でも、当たる場所が分かる)。
        // 自機の子にするので、位置・点滅(無敵中)は自機と一緒に動く。見本(エディタの小さな枠)には出さない
        if !isPreview && CosmeticsStore.shared.hitDotOn {
            let dot = SKShapeNode(circleOfRadius: 2.5)
            dot.fillColor = .white; dot.strokeColor = UIColor.black.withAlphaComponent(0.55); dot.lineWidth = 1.1
            dot.zPosition = 1
            shipNode.addChild(dot)
        }
        if effectsOn, let r = fx.aura { buildAura(r) }

        let back = SKSpriteNode(color: Palette.barBack, size: CGSize(width: W, height: 5))
        back.anchorPoint = CGPoint(x: 0, y: 1); back.position = CGPoint(x: 0, y: H); back.zPosition = 5
        addChild(back)
        barFill.anchorPoint = CGPoint(x: 0, y: 1); barFill.position = CGPoint(x: 0, y: H); barFill.zPosition = 6
        addChild(barFill)
        rebuildSeparators()
        waveLabel.fontSize = 14
        waveLabel.fontColor = Palette.text
        waveLabel.horizontalAlignmentMode = .right
        waveLabel.verticalAlignmentMode = .top
        waveLabel.position = CGPoint(x: W - 8, y: H - 10)
        waveLabel.zPosition = 8
        waveLabel.isHidden = true
        addChild(waveLabel)
        warningOverlay.position = CGPoint(x: W / 2, y: H / 2)
        warningOverlay.zPosition = 9
        warningOverlay.alpha = 0
        addChild(warningOverlay)
        awakenOverlay.position = CGPoint(x: W / 2, y: H / 2)
        awakenOverlay.zPosition = 9.5
        awakenOverlay.alpha = 0
        addChild(awakenOverlay)
        enterWave(sim.waveIndex)
        centerLabel.fontSize = 28
        centerLabel.fontColor = Palette.text
        centerLabel.verticalAlignmentMode = .center
        centerLabel.position = CGPoint(x: W / 2, y: H / 2)
        centerLabel.zPosition = 8
        addChild(centerLabel)
        specialLabel.fontSize = 15
        specialLabel.fontColor = UIColor(red: 1, green: 0.36, blue: 0.62, alpha: 1)
        specialLabel.verticalAlignmentMode = .center
        specialLabel.position = CGPoint(x: W / 2, y: H / 2 + 30)
        specialLabel.zPosition = 8
        specialLabel.isHidden = true
        addChild(specialLabel)
        if effectsOn && !isPreview {
            // 帯・魔法陣・顔は、弾(4)と自機(3)より下。名前の文字は、ほかの見出しと同じ高さ
            let b = PhaseBanner(width: W, height: H)
            b.back.zPosition = 2.6
            b.front.zPosition = 8
            addChild(b.back); addChild(b.front)
            phaseBanner = b
        }
        // 1UP: 緑の丸に「1UP」
        let orb = SKShapeNode(circleOfRadius: CGFloat(Simulation.oneUpPickRadius) * 0.8)
        orb.fillColor = UIColor(red: 0.2, green: 0.85, blue: 0.45, alpha: 0.9)
        orb.strokeColor = .white
        orb.lineWidth = 1.5
        oneUpNode.addChild(orb)
        let oneUpText = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        oneUpText.text = "1UP"
        oneUpText.fontSize = 10
        oneUpText.fontColor = .white
        oneUpText.verticalAlignmentMode = .center
        oneUpNode.addChild(oneUpText)
        oneUpNode.zPosition = 6
        oneUpNode.isHidden = true
        addChild(oneUpNode)
    }

    /// HP バーの区切り(段階の数で等分した位置)。場面ごとに段階の数が違うので、場面が変わるたびに作り直す
    private func rebuildSeparators() {
        for sep in barSeparators { sep.removeFromParent() }
        barSeparators.removeAll()
        let W = GameScene.W, H = GameScene.H
        let n = sim.phaseCount
        for j in 1..<n {
            let sep = SKSpriteNode(color: skin.background, size: CGSize(width: 2, height: 5))
            sep.anchorPoint = CGPoint(x: 0.5, y: 1); sep.position = CGPoint(x: W * CGFloat(j) / CGFloat(n), y: H); sep.zPosition = 7
            addChild(sep)
            barSeparators.append(sep)
        }
    }

    /// 段階 phase の見出し(作者が付けた名前、なければ「第N段階」)と、必殺技か、必殺技の演出の種類・効果音
    private func phaseTitle(_ phase: Int) -> (text: String, special: Bool, custom: Bool, fx: Int, se: Int, hidden: Bool) {
        let info = sim.stage.phaseInfo(forWave: sim.waveIndex)
        let item = info.flatMap { phase - 1 < $0.count ? $0[phase - 1] : nil }
        let name = item?.n ?? String(format: L("play.phase"), phase)
        let hidden = item?.sp != true && item?.h == true
        return (name, item?.sp == true, !hidden && (item?.n != nil || item?.sp == true), item?.fx ?? 0, item?.se ?? 0, hidden)
    }

    /// 段階の名前を出す。elapsed は、出し始めてからの秒(0〜1.2)。
    /// 演出がオフのとき・エディタの見本では、真ん中の文字だけ(動き・帯・顔なし)
    private func showPhaseTitle(_ title: (text: String, special: Bool, custom: Bool, fx: Int, se: Int, hidden: Bool), elapsed: Double) {
        // 必殺技の効果音。1つの見出しにつき1回だけ(演出がオフのとき・見本では鳴らさない)
        let sound = "\(sim.waveIndex)|\(sim.phase)"
        if soundedBanner != sound {
            soundedBanner = sound
            if effectsOn, title.special, let e = AudioManager.Effect.special(title.se) { se(e) }
        }
        guard let banner = phaseBanner else {
            showCenter(title.text, color: title.special ? UIColor(red: 1, green: 0.36, blue: 0.62, alpha: 1) : Palette.gold, special: title.special)
            return
        }
        centerLabel.isHidden = true
        // 竜王の場面では、竜王の炎・弾の絵(DragonLayer の 2.45〜)より下に置く
        banner.back.zPosition = dragonActive ? 2.2 : 2.6
        let style: PhaseBanner.Style = title.special ? (PhaseBanner.Style(rawValue: title.fx) ?? .band) : .band
        // 竜王の姿が変わるカットイン(まん中より少し下の帯)が出ている間は、重ならないよう上にずらす
        let raised = dragonActive && (giantLayer?.isCutInShowing ?? false)
        banner.show(title.text, special: title.special, style: style, tag: L("play.special"), elapsed: elapsed, raised: raised) { bannerFace() }
    }

    /// 必殺技の演出に出す、いまのボスの顔
    private func bannerFace() -> PhaseBanner.Face? {
        if let who = sim.bossCharacter?.giantArt, (who == .sheep ? sheepLayer != nil : dragonLayer != nil) {
            // 竜王・羊王: カットインと同じ、顔のアップ(いまの姿の色)
            guard let cg = DragonArt.face(form: sim.dragonForm, who: who) else { return nil }
            let t = SKTexture(cgImage: cg)
            t.filteringMode = .nearest
            return PhaseBanner.Face(texture: t, size: CGSize(width: CGFloat(cg.width) * 2, height: CGFloat(cg.height) * 2), focus: CGPoint(x: 0.5, y: 0.5))
        }
        if let art = (sim.isAwakened ? characterAwakened : nil) ?? characterNormal {
            return PhaseBanner.Face.pixelArt(art.still, texture: art.frames[0])
        }
        // 図形のボス・自分の画像のボス: 絵の全体を大きく出す
        let s = bossTexture.size()
        let k = 125 / max(1, max(s.width, s.height))
        return PhaseBanner.Face(texture: bossTexture, size: CGSize(width: s.width * k, height: s.height * k), focus: CGPoint(x: 0.5, y: 0.5))
    }

    /// 真ん中の大きな文字。長い名前は、画面の幅に収まるまで小さくする
    private func showCenter(_ text: String, color: UIColor, special: Bool = false) {
        centerLabel.text = text
        centerLabel.fontColor = color
        centerLabel.fontSize = 28
        let room = GameScene.W - 24
        if centerLabel.frame.width > room { centerLabel.fontSize = max(12, 28 * room / centerLabel.frame.width) }
        centerLabel.isHidden = false
        specialLabel.text = L("play.special")
        specialLabel.isHidden = !special
    }

    /// 場面ごとに決まっている、ボスの見た目と大きさ(当たる範囲と同じ比率)、発射点の雑魚の姿
    private func applyEnemyLooks() {
        let bossSize = CGSize(width: EnemyArt.bossPoints(size: sim.bossSizeIndex), height: EnemyArt.bossPoints(size: sim.bossSizeIndex))
        characterNormal = nil; characterAwakened = nil
        if let who = sim.bossCharacter?.giantArt, (who == .sheep ? sheepLayer != nil : dragonLayer != nil) {
            // 竜王・羊王の絵は DragonArt から毎コマ選ぶ(見本用の BossSprites の絵は作らない。メモリを食うので)
            if let t = DragonArt.textures("idle", form: sim.dragonForm, who: who).first { bossTexture = t; bossFlashTexture = t }
        } else if let c = sim.bossCharacter, let art = BossSprites.art(c, awakened: false) {
            // 専用の絵を持つボスは、自分の画像への差し替えより優先する(絵・位置・当たり判定が決まっているため)
            characterNormal = art
            characterAwakened = BossSprites.art(c, awakened: true)
            bossTexture = art.frames[0]; bossFlashTexture = art.flashFrames[0]
            bossNode.texture = bossTexture
            bossNode.size = CGSize(width: art.size.width * sim.bossScale, height: art.size.height * sim.bossScale)
        } else if let c = customBossTextures {
            bossTexture = c.0; bossFlashTexture = c.1
        } else {
            let look = sim.bossLookIndex
            bossTexture = SpriteFactory.bossTexture(look: look, size: sim.bossSizeIndex, flash: false)
            bossFlashTexture = SpriteFactory.bossTexture(look: look, size: sim.bossSizeIndex, flash: true)
        }
        if characterNormal == nil {
            bossNode.texture = bossTexture
            bossNode.size = bossSize
        }
        for n in mookNodes { n.removeFromParent() }
        mookNodes.removeAll(); mookEmitterIndex.removeAll(); mookGone.removeAll()
        guard let mookSize = sim.mookSizeIndex else { return }
        let W = GameScene.W, H = GameScene.H
        let own = useCustomMook ? SpriteFactory.custom(.mook) : nil
        let tex = own ?? SpriteFactory.mookTexture(look: sim.mookLookIndex, size: mookSize)
        mookBase.removeAll()
        let side = EnemyArt.mookPoints(size: mookSize)
        for (idx, m) in sim.currentEmitters.enumerated() where Simulation.hasMook(m, boss: sim.isBoss) {
            let n = SKSpriteNode(texture: tex, size: CGSize(width: side, height: side))
            let q = sim.emitterPoint(idx)
            n.position = pos(q.x, q.y)
            n.zPosition = 1.5
            addChild(n)
            mookNodes.append(n)
            mookBase.append(n.position)
            mookEmitterIndex.append(idx)
        }
    }

    /// 覚醒の演出(見た目だけ)。覚醒する段階に入った瞬間から1.2秒: 白くなって震え → 姿が変わって赤い衝撃波と「覚醒」
    /// ボスの動きの演出(見た目だけで、計算には関わらない): 横に動くと進む向きへ少し傾き、速く動くとき(ワープなど)は残像を残す
    private func animateBossMotion(to cur: CGPoint) {
        defer { lastBossPoint = cur }
        guard effectsOn, let last = lastBossPoint else { bossTilt = 0; bossNode.zRotation = 0; return }
        let vx = (cur.x - last.x) / renderDt, vy = (cur.y - last.y) / renderDt   // 論理px/秒(120コマ/秒でも同じ)
        let target = dragonActive ? 0 : max(-0.22, min(0.22, -vx * 0.0018))     // 竜王は傾けない(試射場と同じ)
        bossTilt += (target - bossTilt) * (1 - pow(0.8, renderDt * 60))
        bossNode.zRotation = bossTilt
        let speed = (vx * vx + vy * vy).squareRoot()
        guard tick60 else { return }
        ghostTick += 1
        guard speed > 150, ghostTick % 3 == 0 else { return }
        let ghost = SKSpriteNode(texture: bossNode.texture, size: bossNode.size)
        ghost.position = bossNode.position
        ghost.zRotation = bossNode.zRotation
        ghost.zPosition = bossNode.zPosition - 0.1
        ghost.alpha = 0.38
        ghost.colorBlendFactor = 0.5
        ghost.color = Palette.pink
        addChild(ghost)
        ghost.run(.sequence([.group([.fadeOut(withDuration: 0.3), .scale(to: 1.08, duration: 0.3)]), .removeFromParent()]))
    }

    /// じぶんの画像のボスの、いまのコマ(1.7.0)。撃っている間は攻撃、動いている間は移動の絵。被弾して光る間は、これまでの光る絵
    private func bossAnimTexture(_ bp: Point) -> SKTexture? {
        guard !bossAnim.isEmpty, sim.flash <= 0 else { return nil }
        let speed = abs(bossVelocity.dx) + abs(bossVelocity.dy)
        if speed > 25 { bossMovedAt = sim.t }
        let shooting = sim.lastShotWaveT >= 0 && sim.waveT - sim.lastShotWaveT < 0.3
        return bossAnim.texture(state: shooting ? .attack : sim.t - bossMovedAt < 0.15 ? .move : .idle, time: sim.t)
    }
    /// ボスの速さ(px/秒。見た目だけ)
    private var bossVelocity = CGVector.zero
    private var bossVelocityLast: CGPoint?
    private func trackBossVelocity(_ p: Point) {
        let c = CGPoint(x: p.x, y: p.y)
        if let l = bossVelocityLast { bossVelocity = CGVector(dx: (c.x - l.x) / renderDt, dy: (c.y - l.y) / renderDt) }
        bossVelocityLast = c
    }
    /// じぶんの画像の自機の、いまのコマ(1.7.0)
    private func renderShipAnim(now: Double) {
        guard !shipAnim.isEmpty else { return }
        let p = shipNode.position
        if let l = animLastShip, abs(p.x - l.x) + abs(p.y - l.y) > 0.4 { shipMovedAt = now }
        animLastShip = p
        if let t = shipAnim.texture(state: now - shipMovedAt < 0.15 ? .move : .idle, time: now) { shipNode.texture = t }
    }

    private func updateAwaken(at bp: Point) {
        if sim.isAwakened && !awakenShown {
            awakenShown = true
            if effectsOn { awakenStartT = sim.t; awakenTitle = (sim.t + GameScene.awakenLength, sim.phase) }
        } else if !sim.isAwakened {
            awakenShown = false; awakenStartT = nil; awakenRingShown = false; awakenTitle = nil
        }
        guard let st = awakenStartT else {
            if awakenOverlay.alpha != 0 { awakenOverlay.alpha = 0 }
            return
        }
        let e = sim.t - st
        if e >= GameScene.awakenLength {
            awakenStartT = nil
            awakenOverlay.alpha = 0
            return
        }
        if e < GameScene.awakenSwap {
            let k = e / GameScene.awakenSwap
            awakenOverlay.color = .white
            awakenOverlay.alpha = CGFloat(k * 0.85)
            // 震える
            bossNode.position.x += CGFloat(sin(e * 90) * 3 * k)
        } else {
            let k = (e - GameScene.awakenSwap) / (GameScene.awakenLength - GameScene.awakenSwap)
            awakenOverlay.color = UIColor(red: 1, green: 0.24, blue: 0.31, alpha: 1)
            awakenOverlay.alpha = CGFloat((1 - k) * 0.5)
            if !awakenRingShown {
                awakenRingShown = true
                let ring = SKShapeNode(circleOfRadius: 20)
                ring.strokeColor = UIColor(red: 1, green: 0.24, blue: 0.31, alpha: 1)
                ring.lineWidth = 4
                ring.fillColor = .clear
                ring.position = pos(bp.x, bp.y)
                ring.zPosition = 3
                addChild(ring)
                ring.run(.sequence([.group([.scale(to: 14, duration: 0.75), .fadeOut(withDuration: 0.75)]), .removeFromParent()]))
            }
        }
    }

    /// 竜王の場面か。竜王の場面では、背景・弾・範囲攻撃を竜王の演出で描き、星は隠す
    private func updateDragonActive() {
        let who = sim.bossCharacter?.giantArt
        let on = sim.isBoss && (who == .sheep ? sheepLayer != nil : who == .dragon ? dragonLayer != nil : false)
        dragonActive = on
        if on, let who { giantWho = who }
        if on { giantLayer?.resetScene() }
        dragonLayer?.root.isHidden = !(on && giantWho == .dragon)
        sheepLayer?.root.isHidden = !(on && giantWho == .sheep)
        for s in starNodes { s.node.isHidden = on }
        if !on {
            bossNode.shader = nil
            dragonCamera?.position = CGPoint(x: GameScene.W / 2, y: GameScene.H / 2); dragonCamera?.setScale(1)
            return
        }
        // 使う動きを先に塗っておく(技の途中で塗ると、一瞬止まるので)
        // 待機の絵は使う姿の全部、技の絵はいまの姿の分(姿が変わったら、1コマに1つずつ塗り直す)
        if giantWho == .sheep {
            dragonMoveAnims = sim.currentEmitters.compactMap { $0.t.sheepMove }.flatMap(DragonArt.sheepAnims(for:))
        } else {
            dragonMoveAnims = sim.currentEmitters.compactMap { $0.t.dragonMove }.flatMap(DragonArt.anims(for:))
        }
        for f in dragonForms.union([sim.dragonForm]) { DragonArt.preload(["idle"], form: f, who: giantWho) }
        dragonTexForm = sim.dragonForm
        DragonArt.keepMoves(of: dragonTexForm, who: giantWho)
        DragonArt.preload(dragonMoveAnims, form: dragonTexForm, who: giantWho)
        dragonPending = []
    }

    /// 場面が始まったときの表示のつくり直し: 発射位置の予告・ボスの出し入れ・帯の色・場面の数字・警告
    private func enterWave(_ index: Int) {
        lastBossPoint = nil
        shownWave = index
        awakenStartT = nil; awakenShown = false; awakenRingShown = false; awakenTitle = nil
        awakenOverlay.alpha = 0
        rebuildSeparators()
        for m in markers { m.removeFromParent() }
        markers.removeAll()
        if !sim.isBoss && sim.stage.showsMarkers {
            let W = GameScene.W, H = GameScene.H
            for m in sim.currentEmitters where !m.isPositionless && m.cr == nil {
                let p = CGMutablePath()
                p.move(to: CGPoint(x: 0, y: 7)); p.addLine(to: CGPoint(x: 7, y: 0))
                p.addLine(to: CGPoint(x: 0, y: -7)); p.addLine(to: CGPoint(x: -7, y: 0)); p.closeSubpath()
                let n = SKShapeNode(path: p)
                n.strokeColor = skin.bulletColors[min(max(m.k, 0), skin.bulletColors.count - 1)]
                n.lineWidth = 1
                n.position = pos(m.x * Double(W), m.y * Double(H))
                n.zPosition = 1
                n.isHidden = true
                addChild(n)
                markers.append(n)
            }
        }
        bossNode.isHidden = !sim.isBoss
        applyEnemyLooks()
        updateDragonActive()
        barFill.color = sim.isBoss ? Palette.pink : Palette.gold
        for sep in barSeparators { sep.isHidden = !sim.isBoss }
        waveLabel.isHidden = sim.waveCount <= 1
        waveLabel.text = "WAVE \(index + 1)/\(sim.waveCount)"
        // 警告: ボスの場面の開始前に、赤い点滅とサイレン(演出がオフなら、出さない)
        if sim.warningNow && effectsOn {
            warningLeft = index == 0 ? DanmakuConfig.readySeconds : Wave.intermissionSeconds
            // 音は画面に出て動き出してから鳴らす(作っただけで使われないシーンが鳴らして、2回聞こえることがあった)
            warningSoundPending = true
        }
        if index > 0 {
            centerLabel.text = "WAVE \(index + 1)"
            centerLabel.fontColor = Palette.gold
            centerLabel.isHidden = false
        }
        // ボスが出る前の会話(1.6.0): 会話がある場面に入ったら、時間を止めて出す
        if talkEnabled && !isPreview && sim.isBoss {
            let st = sim.stage
            let lines = st.mode == .sequence ? (st.waves?.indices.contains(index) == true ? st.waves?[index].talk : nil) : st.talk
            if let lines, !lines.isEmpty { pendingTalk = lines }   // 次の update で出す(対戦は、作ったあとで出さない設定にするため)
        }
    }

    // MARK: 会話(1.6.0)

    /// その場面の、やられる直前のせりふ(ボス戦はステージの、連戦は場面の)。なければ nil
    private func lastWordsLines(_ index: Int) -> [TalkLine]? {
        let st = sim.stage
        let lines = st.mode == .sequence ? (st.waves?.indices.contains(index) == true ? st.waves?[index].dtalk : nil) : (st.mode == .boss ? st.dtalk : nil)
        guard let lines, !lines.isEmpty else { return nil }
        return lines
    }

    private func setupTalk() {
        let W = GameScene.W
        talkNode.zPosition = 30
        talkNode.isHidden = true
        talkPanel.path = CGPath(roundedRect: CGRect(x: -(W - 24) / 2, y: -44, width: W - 24, height: 88), cornerWidth: 10, cornerHeight: 10, transform: nil)
        talkPanel.fillColor = UIColor(white: 0.04, alpha: 0.88)
        talkPanel.lineWidth = 2
        talkNode.addChild(talkPanel)
        for l in [talkName, talkText, talkHint] {
            l.horizontalAlignmentMode = .left
            talkPanel.addChild(l)
        }
        talkName.verticalAlignmentMode = .top
        talkName.position = CGPoint(x: -(W - 24) / 2 + 12, y: 38)
        talkText.verticalAlignmentMode = .top
        talkText.numberOfLines = 2
        talkText.preferredMaxLayoutWidth = W - 52
        talkText.position = CGPoint(x: -(W - 24) / 2 + 12, y: 18)
        talkHint.horizontalAlignmentMode = .right
        talkHint.verticalAlignmentMode = .bottom
        talkHint.position = CGPoint(x: (W - 24) / 2 - 10, y: -40)
        talkHint.attributedText = NSAttributedString(string: "▼", attributes: [.font: UIFont.systemFont(ofSize: 11, weight: .heavy), .foregroundColor: Palette.gold])
        talkSkip.attributedText = NSAttributedString(string: L("play.talk.skip") + " ▶▶", attributes: [.font: UIFont.systemFont(ofSize: 13, weight: .heavy), .foregroundColor: UIColor.white])
        talkSkip.horizontalAlignmentMode = .right
        talkSkip.verticalAlignmentMode = .center
        talkSkip.position = CGPoint(x: W - 14, y: GameScene.H - 70)
        talkNode.addChild(talkSkip)
        addChild(talkNode)
    }

    private func startTalk(_ lines: [TalkLine]) {
        if talkNode.parent == nil { setupTalk() }
        talkLines = lines
        talkIndex = 0
        showTalkLine()
    }

    private func showTalkLine() {
        guard talkActive else { talkNode.isHidden = true; lastTime = nil; accumulator = 0; pending = .zero; return }
        let line = talkLines[talkIndex]
        let boss = line.w == 0
        talkNode.isHidden = false
        // ボスは上、自機は下に出す
        talkPanel.position = CGPoint(x: GameScene.W / 2, y: boss ? GameScene.H - 150 : 120)
        let color = boss ? UIColor(red: 1, green: 0.36, blue: 0.62, alpha: 1) : UIColor(red: 0.45, green: 0.85, blue: 1, alpha: 1)
        talkPanel.strokeColor = color
        talkName.attributedText = NSAttributedString(string: line.n ?? "", attributes: [.font: UIFont.systemFont(ofSize: 13, weight: .heavy), .foregroundColor: color])
        talkText.attributedText = NSAttributedString(string: line.x, attributes: [.font: UIFont.systemFont(ofSize: 15, weight: .bold), .foregroundColor: UIColor.white])
        talkText.position.y = line.n == nil ? 34 : 18
    }

    /// 会話中のタップ: 右上の「スキップ」なら全部飛ばし、ほかは次の行へ
    private func tapTalk(at p: CGPoint) {
        let local = convert(p, from: camera ?? self)
        if local.x > GameScene.W - 120 && abs(local.y - talkSkip.position.y) < 28 { talkIndex = talkLines.count } else { talkIndex += 1 }
        showTalkLine()
    }

    /// 被弾した場所から復活する（広告を見たあと／広告削除の購入者）
    func revive() {
        sim.revive()
        finishDelay = 0
        finished = false
        lastTime = nil
        accumulator = 0
    }

    // MARK: 入力（画面のどこでもドラッグで相対移動）

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        if talkActive, let t = touches.first { tapTalk(at: t.location(in: camera ?? self)); return }
        if let t = touches.first { touchLast = t.location(in: camera ?? self) }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = touches.first, let last = touchLast else { return }
        let p = t.location(in: camera ?? self)   // カメラ(竜王のゆれ・寄り)の影響を受けない座標で読む
        pending.x += (p.x - last.x) * GameScene.dragScale
        pending.y -= (p.y - last.y) * GameScene.dragScale   // SpriteKit は上が +y
        touchLast = p
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { touchLast = nil }

    /// 広さを持つ弾(巨大弾・膨らむ泡など)を、ふつうの弾(直径 12px)の何倍で描くか。ふつうの弾は 1
    /// 発射台の「弾の大きさ」(1.5.1)の倍率も掛ける(当たる広さと同じ倍率)
    static func wideScale(_ b: Bullet) -> CGFloat {
        let base: CGFloat
        if b.isGiant { base = CGFloat(DanmakuConfig.giantDrawRadius * 2 / 12) }
        else if b.radius > 0 { base = CGFloat(max(12, (b.radius + 4) * 2) / 12) }
        else { base = 1 }
        return base * CGFloat(b.scale)
    }

    /// ゲーム画面の外(下の「どこでもドラッグで移動」の説明のあたり・上下の余白)のドラッグも、画面の中と同じように自機を動かす。
    /// 値はウィンドウの座標(点)。画面の中のタッチと同じ変換(カメラの座標)で、ドラッグ量に直す
    func externalDrag(to window: CGPoint?) {
        guard let window, let v = view else { externalLast = nil; return }
        let inView = v.convert(window, from: nil)
        let p0 = convertPoint(fromView: inView)
        let p = camera.map { convert(p0, to: $0) } ?? p0
        if let last = externalLast {
            pending.x += (p.x - last.x) * GameScene.dragScale
            pending.y -= (p.y - last.y) * GameScene.dragScale   // SpriteKit は上が +y
        }
        externalLast = p
    }
    private var externalLast: CGPoint?
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { touchLast = nil }

    /// たまったドラッグ量から、このステップの移動量(0.25px単位の整数)を取り出す
    private func takeMove() -> Move {
        func take(_ v: inout CGFloat) -> Int8 {
            let units = max(-127, min(127, Int((Double(v) / Move.unit).rounded(.towardZero))))
            v -= CGFloat(Double(units) * Move.unit)
            return Int8(units)
        }
        return Move(dx: take(&pending.x), dy: take(&pending.y))
    }

    // MARK: ループ

    override func update(_ currentTime: TimeInterval) {
        if isPreview && (GameScene.liveGameRunning || GameScene.activePreview !== self) { lastTime = nil; accumulator = 0; return }
        if let p = pendingTalk {
            pendingTalk = nil
            if talkEnabled { startTalk(p) }
        }
        if holding || talkActive {
            lastTime = nil; accumulator = 0; pending = .zero
            render(currentTime)
            return
        }
        if !finished {
            let dt = lastTime.map { min(0.05, currentTime - $0) } ?? 0
            lastTime = currentTime
            accumulator += dt
            while accumulator >= DanmakuConfig.step && sim.outcome == .playing && !stopRequested {
                accumulator -= DanmakuConfig.step
                // 羊王の技の見本: 自機が止まったままだと「まどろみの刻」の毛玉が動かないので、ゆっくり左右に動かす
                let m = heldMove ?? (isPreview && sim.bossCharacter == .sheep ? Move(dx: Int8((sin(Double(sim.tick) / 120 * 1.6) * 5).rounded()), dy: 0) : takeMove())
                heldMove = nil
                // やられる直前のせりふ(1.6.0): この1歩でボスを倒すなら、倒す前の画面で止めて、せりふを出す。
                // せりふのあとで、同じ入力のこの1歩を進める(倒れる・撃破の演出はそこから)。止めている間は時間が進まないので、記録・リプレイは同じ
                if talkEnabled && !isPreview && sim.isBoss && !lastWordsShown.contains(sim.waveIndex), let lines = lastWordsLines(sim.waveIndex) {
                    var probe = sim
                    probe.step(m)
                    if probe.defeats > sim.defeats {
                        lastWordsShown.insert(sim.waveIndex)
                        heldMove = m
                        startTalk(lines)
                        break
                    }
                    moves.append(m)
                    sim = probe
                    onStep?(sim)
                    continue
                }
                moves.append(m)
                sim.step(m)
                onStep?(sim)
            }
        }
        if dragonActive { giantLayer?.advance(sim) }
        render(currentTime)
        if stopRequested && !finished {
            finished = true
            onFinish?(sim, moves)
            return
        }
        if !finished && sim.outcome != .playing {
            // 最後のボスを倒したときは、爆発を少し見せてから結果を出す(演出がオフなら、すぐ)
            // 雑魚を全部倒してクリアしたときも、弾けるのを少し見せる
            if sim.outcome == .cleared && sim.clearsByMooks && effectsOn && finishDelay < 0.5 {
                finishDelay += renderDt
                return
            }
            if sim.outcome == .cleared && sim.defeats > 0 && effectsOn && sim.lastDefeatEffect != .none && finishDelay < 1.4 {
                finishDelay += renderDt
                return
            }
            finished = true
            onFinish?(sim, moves)
        }
    }

    private func render(_ now: TimeInterval) {
        let W = GameScene.W, H = GameScene.H
        renderDt = lastRenderTime.map { min(0.05, max(0.001, now - $0)) } ?? 1.0 / 60.0
        lastRenderTime = now
        let k60 = Int(now * 60)
        tick60 = k60 != lastTick60
        lastTick60 = k60
        for s in starNodes {
            s.node.position = pos(Double(s.node.position.x), (s.y + now * s.v).truncatingRemainder(dividingBy: Double(H)))
        }
        shipNode.position = pos(sim.player.x, sim.player.y)
        renderShipAnim(now: now)
        renderGhost()
        renderInvasion()
        renderMooks()
        if effectsOn { renderRewardFX() }
        shipNode.alpha = sim.isShielded ? (Int(now * 10) % 2 == 0 ? 0.35 : 1) : 1

        // 弾（スプライトを使い回す）
        let bs = sim.bullets
        while bulletNodes.count < bs.count {
            let n = SKSpriteNode(texture: bulletTextures[0])
            n.zPosition = 4
            addChild(n)
            bulletNodes.append(n)
        }
        bulletFxLayer?.begin()
        defer { bulletFxLayer?.end() }
        var beamCount = 0
        var blastCount = 0
        var markCount = 0
        for i in 0..<bulletNodes.count {
            let n = bulletNodes[i]
            if i < bs.count {
                let b = bs[i]
                if b.isBeam {
                    // チャージビームは、弾の絵ではなく光線で描く
                    n.isHidden = true
                    drawBeam(b, slot: beamCount)
                    beamCount += 1
                    continue
                }
                if b.isBlast {
                    // 爆風は、予告の円 → 明るい円で描く
                    n.isHidden = true
                    drawBlast(b, slot: blastCount)
                    blastCount += 1
                    continue
                }
                if b.isMark {
                    n.isHidden = true
                    drawMark(b, slot: markCount)
                    markCount += 1
                    continue
                }
                if dragonActive && (b.isDragon || b.isSheep) {
                    // 竜王・羊王の弾は、それぞれの演出の絵(DragonLayer・SheepLayer)に描く。本体の当たり判定は見えない
                    n.isHidden = true
                    continue
                }
                if (b.isDormant && !b.dormantGlow) || b.blinkHidden {
                    // 待機中の弾・暗転の印・瞬間移動弾が飛ぶ直前: 見えない
                    n.isHidden = true
                    continue
                }
                n.isHidden = false
                n.position = pos(b.x, b.y)
                // 弾の演出(1.7.0): 回転・色の変化・出現の大きさは弾の絵に、光・尾・輪は弾の下の層に描く
                let bfx = bulletFxLayer == nil ? BulletFx() : BulletFx(rawValue: Int(b.fx))
                defer { if !bfx.isEmpty || n.userData != nil { applyFx(bfx, b, n, total: bs.count, index: i, time: now) } }
                if let tex = BulletArt.texture(look: b.look) {
                    // ボス専用の弾: ドット絵を、進む向きへ回して描く(見た目だけ。当たる半径は BulletLook)
                    if n.texture !== tex { n.texture = tex }
                    let ds = BulletArt.drawSize(b)
                    let size = b.scale == 1 ? ds : CGSize(width: ds.width * CGFloat(b.scale), height: ds.height * CGFloat(b.scale))
                    if n.size != size { n.size = size }
                    n.zRotation = -BulletArt.rotation(b)
                    let alpha: CGFloat = b.dormantGlow ? 0.25 : 1   // 鎖が伸びる前の、薄い予告線
                    if n.alpha != alpha { n.alpha = alpha }
                    continue
                }
                // 巨大弾・膨らむ泡など、広さを持つ弾の見た目の倍率(ふつうの弾の 12px に対して)。
                // 棒・くの字でも、当たる広さに合わせて大きく描く(以前は形を変えると見た目だけ小さいままだった)
                let wide = GameScene.wideScale(b)
                if b.drawsAsBar {
                    // 「棒」(細長いカプセル): 進む向きに沿って描く(下へ落ちる弾は縦長。見た目だけ)
                    n.texture = barTextures[min(max(b.color, 0), barTextures.count - 1)]
                    let sz = CGSize(width: 17 * wide, height: 8 * wide)
                    if n.size != sz { n.size = sz }
                    let dir = b.heading
                    n.zRotation = -CGFloat(atan2(dir.y, dir.x))
                    if n.alpha != 1 { n.alpha = 1 }
                    continue
                }
                let boomerang = b.drawsAsBoomerang
                let ci = min(max(b.color, 0), bulletTextures.count - 1)
                // 「丸」(sh == 2): テーマの形やじぶんの画像を使わず、丸い玉で描く
                let round = b.drawsAsRound
                let own: CGFloat? = boomerang || round || customBulletScale.isEmpty ? nil : customBulletScale[ci]
                n.texture = boomerang ? boomerangTextures[min(max(b.color, 0), boomerangTextures.count - 1)]
                    : round ? roundTextures[min(ci, roundTextures.count - 1)] : bulletTextures[ci]
                // 巨大弾は、当たる範囲に合わせて大きく描く。ブーメランは🪃の形で、くるくる回す
                // 膨らむ泡など、広さを持つ弾は、当たる広さに合わせて描く
                let bw = wide / CGFloat(b.scale)   // 弾の大きさを除いた、広さの倍率
                let bd = (bw > 1 ? 12 * bw : 16) * CGFloat(b.scale)
                let size = boomerang ? CGSize(width: bd, height: bd)
                    : b.isGiant ? CGSize(width: DanmakuConfig.giantDrawRadius * 2 * b.scale, height: DanmakuConfig.giantDrawRadius * 2 * b.scale)
                    : b.radius > 0 ? CGSize(width: max(12, (b.radius + 4) * 2) * b.scale, height: max(12, (b.radius + 4) * 2) * b.scale)
                    : own != nil ? CGSize(width: 12 * b.scale, height: 12 * b.scale)
                    : b.scale == 1 ? bulletTextures[0].size() : CGSize(width: bulletTextures[0].size().width * b.scale, height: bulletTextures[0].size().height * b.scale)
                let shown = own.map { CGSize(width: size.width * $0, height: size.height * $0) } ?? size   // じぶんの画像の大きさ(見た目だけ)
                if n.size != shown { n.size = shown }
                // 回る向きに弾の並び順(i)を使わない: 被弾などで弾が1つ消えると、うしろの弾の向きが全部いっぺんにずれて見えた(要望 2026-12-17)
                n.zRotation = boomerang ? CGFloat(lastTime ?? 0) * 14
                    : (own != nil && ci < customBulletRotate.count && customBulletRotate[ci]) ? -CGFloat(CustomImageStore.travelAngle(b)) : 0
                // 回復の弾(1.6.0): 緑に光らせる(ゆっくり明滅)
                let healBlend: CGFloat = b.heal ? 0.9 : 0
                if n.colorBlendFactor != healBlend { n.colorBlendFactor = healBlend; n.color = .green }
                // 止まった地雷は点滅する(爆発が近いほど速く)
                if b.heal {
                    n.alpha = 0.75 + 0.25 * CGFloat(sin((lastTime ?? 0) * 6))
                } else if b.mineStopped {
                    let fast = b.fuse - b.age < 0.8
                    n.alpha = sin((lastTime ?? 0) * (fast ? 40 : 14)) > 0 ? 1 : 0.35
                } else if n.alpha != 1 { n.alpha = 1 }
            } else if !n.isHidden {
                n.isHidden = true
            }
        }

        for i in beamCount..<beamNodes.count where !beamNodes[i].glow.isHidden { beamNodes[i].glow.isHidden = true }
        for i in blastCount..<blastNodes.count where !blastNodes[i].isHidden { blastNodes[i].isHidden = true }
        for i in markCount..<markNodes.count where !markNodes[i].isHidden { markNodes[i].isHidden = true }

        updateDarkness(bs)
        updateWarpMarks(bs)

        if sim.waveIndex != shownWave { enterWave(sim.waveIndex) }
        if warningSoundPending { warningSoundPending = false; se(.warning) }
        if sim.defeats > shownDefeats {
            shownDefeats = sim.defeats
            if effectsOn { playDefeat(at: sim.lastDefeatPosition, effect: sim.lastDefeatEffect) }
        }
        if warningLeft > 0 {
            warningLeft -= renderDt
            let phase = sin(now * 14)
            warningOverlay.alpha = CGFloat(max(0, phase)) * 0.28
            centerLabel.text = "WARNING!"
            centerLabel.fontColor = UIColor(red: 1, green: 0.35, blue: 0.4, alpha: 1)
            centerLabel.isHidden = false
            if warningLeft <= 0 { warningOverlay.alpha = 0 }
        }
        // 自機の弾: ボスの場面と、雑魚を倒せる場面(耐えきる・連戦の雑魚の場面)で描く。
        // 撃たない場面(雑魚を倒せない耐えきる場面など)では、前の場面で描いた弾がその場に止まって残らないように隠す
        if sim.playerShoots {
            let ss = sim.shots
            while shotNodes.count < ss.count {
                let n = SKSpriteNode(color: Palette.gold, size: CGSize(width: 3, height: 10))
                n.name = "shot"
                n.zPosition = 2
                n.alpha = shotAlpha
                addChild(n)
                shotNodes.append(n)
            }
            for i in 0..<shotNodes.count {
                if i < ss.count {
                    shotNodes[i].isHidden = false
                    shotNodes[i].position = pos(ss[i].x, ss[i].y - 1)
                    shotNodes[i].size = ss[i].damage > 1 ? CGSize(width: 6, height: 14) : CGSize(width: 3, height: 10)
                    shotNodes[i].color = ss[i].damage > 1 ? skin.shipColor : Palette.gold
                }
                else { shotNodes[i].isHidden = true }
            }
        } else {
            for n in shotNodes where !n.isHidden { n.isHidden = true }
        }
        if sim.isBoss {
            let bp = sim.bossPosition
            bossNode.position = pos(bp.x, bp.y)
            updateAwaken(at: bp)
            trackBossVelocity(bp)
            animateBossMotion(to: CGPoint(x: bp.x, y: bp.y))
            if dragonActive, let d = giantLayer {
                // 竜王・羊王: 技ごとの動き(構え・技中・硬直・横向き)を、段階ごとの姿の色で
                let who = giantWho, wf = Int(max(0, sim.t) * 60)
                let fr = who == .sheep ? DragonArt.sheepFrame(for: sim.dragon, waveFrames: wf) : DragonArt.frame(for: sim.dragon, waveFrames: wf)
                if sim.dragonForm != dragonTexForm {
                    dragonTexForm = sim.dragonForm
                    DragonArt.keepMoves(of: dragonTexForm, who: who)
                    dragonPending = dragonMoveAnims.filter { !DragonArt.isLoaded($0, form: dragonTexForm, who: who) }
                }
                if let a = dragonPending.popLast() { _ = DragonArt.textures(a, form: dragonTexForm, who: who) }
                let tex = DragonArt.textures(fr.anim, form: sim.dragonForm, who: who)
                if !tex.isEmpty { bossNode.texture = tex[min(fr.index, tex.count - 1)] }
                let ds = DragonArt.drawSize
                // 羊王の大玉: 丸まって小さくなり、壁に当たるたびに大きくなる
                let ball = who == .sheep ? sim.dragon.sheep.bscale : 1
                bossNode.size = CGSize(width: ds.width * sim.bossScale * ball, height: ds.height * sim.bossScale * ball)
                bossNode.shader = sim.flash > 0 ? (who == .sheep ? DragonArt.softFlashShader : DragonArt.flashShader) : nil
                bossNode.zRotation = 0
                // 竜王の演出は毎回絵を作り直すので重い。120コマ/秒の画面でも、60コマ/秒ぶんだけ描き直す
                if tick60 { d.render(sim, boss: bossNode) }
                if let cam = dragonCamera {
                    let o = d.cameraOffset()
                    cam.position = CGPoint(x: W / 2 + o.dx, y: H / 2 - o.dy)
                    cam.setScale(1 / o.zoom)
                }
            } else if let normal = characterNormal {
                let swapped = awakenStartT.map { sim.t - $0 >= GameScene.awakenSwap } ?? true
                let art = (sim.isAwakened && swapped ? characterAwakened : nil) ?? normal
                // キャラクターのボスの大きさ(当たり判定と同じ倍率)
                bossNode.size = CGSize(width: art.size.width * sim.bossScale, height: art.size.height * sim.bossScale)
                let (frames, flashFrames) = bossFrames(art: art)
                let i = bossFrameIndex(count: frames.count, art: art)
                bossNode.texture = sim.flash > 0 ? flashFrames[i] : frames[i]
            } else {
                bossNode.texture = sim.flash > 0 ? bossFlashTexture : bossTexture
            }
            // 絵だけの動き(1.7.0): 位置・傾き・大きさを、絵にだけ足す(当たり判定・撃つ場所は sim のまま)
            if let m = sim.stage.motions(forWave: sim.waveIndex).boss, sim.waveT >= 0 {
                let q = m.pose(at: sim.waveT)
                bossNode.position = CGPoint(x: bossNode.position.x + q.dx, y: bossNode.position.y - q.dy)
                bossNode.zRotation -= q.angle
                // キャラクターのボス・竜王は、上で毎コマ大きさを入れ直している。図形のボスは、もとの大きさから掛ける
                let base = characterNormal != nil || dragonActive ? bossNode.size
                    : CGSize(width: EnemyArt.bossPoints(size: sim.bossSizeIndex), height: EnemyArt.bossPoints(size: sim.bossSizeIndex))
                bossNode.size = CGSize(width: base.width * q.scale, height: base.height * q.scale)
            }
            if characterNormal == nil, !dragonActive, let t = bossAnimTexture(bp) { bossNode.texture = t }
            barFill.size.width = max(0.001, W * CGFloat(sim.bossBarRatio))
            // 耐久の段階: 残り秒数を、HP バーのすぐ下に出す(攻撃が効かないことが分かるように)
            if let left = sim.holdLeft, sim.waveT >= 0 {
                if holdLabel.parent == nil { addChild(holdLabel) }
                holdLabel.isHidden = false
                holdLabel.text = String(format: L("play.hold"), Int(left.rounded(.up)))
            } else if !holdLabel.isHidden { holdLabel.isHidden = true }
        } else {
            if !holdLabel.isHidden { holdLabel.isHidden = true }
            // 発射台の印：撃ち始める0.6秒前から点滅し、撃ち終わったら消す
            var idx = 0
            for (ei, m) in sim.currentEmitters.enumerated() where !m.isPositionless && m.cr == nil {
                guard idx < markers.count else { break }
                let n = markers[idx]; idx += 1
                // 動く発射台(1.5.4)は、印も一緒に動かす
                if m.mv != nil { let q = sim.emitterPoint(ei); n.position = pos(q.x, q.y) }
                let lead = m.s - sim.waveT
                let end = min(m.e, sim.waveLimit)
                if sim.waveT >= end || lead > 0.6 { n.isHidden = true; continue }
                n.isHidden = false
                n.alpha = lead > 0 ? (Int(floor(lead * 10)) % 2 != 0 ? 0.15 : 0.7) : 0.35
            }
            let p = max(0, min(1, sim.waveT / max(1, sim.waveLimit)))
            barFill.size.width = max(0.001, W * CGFloat(p))
        }

        // 落ちてくる1UP
        if let item = sim.oneUpItem {
            oneUpNode.isHidden = false
            oneUpNode.position = pos(item.x, item.y)
            oneUpNode.setScale(1 + 0.08 * CGFloat(sin(now * 8)))
        } else if !oneUpNode.isHidden {
            oneUpNode.isHidden = true
        }

        specialLabel.isHidden = true
        // 段階の名前の演出を、このコマで出したか(出さなかったら、下で消す)
        var bannerOn = false
        // 長い段階名で小さくしたあとも、ほかの見出し(WAVE・WARNING・覚醒など)はいつもの大きさで出す
        if centerLabel.fontSize != 28 { centerLabel.fontSize = 28 }
        if warningLeft > 0 {
            // 警告の表示中は、上で文字を出している
        } else if sim.t < 0 {
            centerLabel.text = L("play.ready"); centerLabel.fontColor = Palette.text; centerLabel.isHidden = false
        } else if sim.isIntermission {
            centerLabel.text = "WAVE \(sim.waveIndex + 1)"; centerLabel.fontColor = Palette.gold; centerLabel.isHidden = false
        } else if sim.isBoss, let a = awakenTitle, a.phase == sim.phase, sim.t >= a.at, sim.t < a.at + PhaseBanner.length {
            // 覚醒の演出のすぐあと: 覚醒した段階に付けた名前・必殺技の名前(見た目だけ。撃つのは止めない)
            let title = phaseTitle(sim.phase)
            if title.custom {
                showPhaseTitle(title, elapsed: sim.t - a.at)
                bannerOn = true
            } else {
                centerLabel.isHidden = true
            }
        } else if sim.isBoss && sim.banner > 0 {
            if let st = awakenStartT {
                // 覚醒の演出中: 白くなっている間は文字を出さず、姿が変わったら「覚醒」を出す
                let e = sim.t - st
                centerLabel.text = L("play.awaken")
                centerLabel.fontColor = UIColor(red: 1, green: 0.24, blue: 0.31, alpha: 1)
                centerLabel.isHidden = e < GameScene.awakenSwap
            } else {
                // 段階が変わってからの秒(banner は 1.2 から 0 へ減る)。「出さない」にした段階は、何も出さない(間は同じ)
                let title = phaseTitle(sim.phase)
                if title.hidden {
                    centerLabel.isHidden = true
                } else {
                    showPhaseTitle(title, elapsed: PhaseBanner.length - sim.banner)
                    bannerOn = true
                }
            }
        } else if sim.isBoss && sim.phase == 1 && sim.waveT >= 0 && sim.waveT < 1.2 && phaseTitle(1).custom {
            // 第1段階に名前・必殺技を付けたときは、ボスが撃ち始めるところで名前を出す(見た目だけ。撃つのは止めない)
            showPhaseTitle(phaseTitle(1), elapsed: sim.waveT)
            bannerOn = true
        } else {
            centerLabel.isHidden = true
            centerLabel.fontColor = Palette.text
        }
        if !bannerOn { phaseBanner?.hide() }
        onTime?(sim.stage.isUnlimitedTime ? max(0, sim.t) : max(0, sim.waveLimit - max(0, sim.waveT)))
        let status = (sim.lifeLeft, sim.lifeMax, sim.damageDealt)
        if status != lastStatus {
            if lastStatus.0 > status.0 && lastStatus.0 >= 0 {
                UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
                if status.0 > 0 { se(.lifeLost) }
            } else if status.0 > lastStatus.0 && lastStatus.0 > 0 {
                // 1UP を取った
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                se(.get)
            }
            lastStatus = status
            onStatus?(status.0, status.1, status.2)
        }
        // 被弾したら、自機が赤くひらめく
        shipNode.color = .red
        shipNode.colorBlendFactor = sim.hitFlash > 0 ? 0.85 : 0
    }

    // MARK: 撃破の演出(見た目だけ。計算には関わらない)

    /// ボスを倒した場所に、選ばれた演出を出す
    private func playDefeat(at p: Point, effect: DefeatEffect) {
        guard effect != .none else { return }
        let center = pos(p.x, p.y)
        if let r = fx.burst { rewardBurst(r, at: center) }
        if !isPreview { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        switch effect {
        case .none: return
        case .explosion:
            se(.boom)
            flashScreen(UIColor.white, peak: 0.55, duration: 0.35)
            ring(at: center, color: UIColor(hex: 0xFFD166), maxRadius: 150, width: 6, duration: 0.55)
            ring(at: center, color: UIColor(hex: 0xFF6B9D), maxRadius: 100, width: 4, duration: 0.45)
            burst(at: center, count: 46, colors: [0xFFD166, 0xFF8A5C, 0xFF6B9D, 0xFFFFFF].map { UIColor(hex: $0) }, speed: 70...230, size: 3...7, life: 0.6...1.1, gravity: 60)
        case .fireworks:
            se(.sparkle)
            for (i, c) in [0xFF6B9D, 0x5CE1E6, 0xFFD166, 0xB28DFF, 0x7CF29C].enumerated() {
                let off = CGPoint(x: center.x + CGFloat(cos(Double(i) * 1.26) * 38), y: center.y + CGFloat(sin(Double(i) * 1.26) * 38))
                run(after: Double(i) * 0.12) { [weak self] in
                    self?.burst(at: off, count: 22, colors: [UIColor(hex: UInt32(c)), .white], speed: 60...170, size: 3...6, life: 0.7...1.2, gravity: 40)
                }
            }
            ring(at: center, color: .white, maxRadius: 120, width: 3, duration: 0.5)
        case .hearts:
            se(.sparkle)
            for i in 0..<16 {
                let n = SKLabelNode(text: "♥")
                n.fontName = "AvenirNext-Heavy"
                n.fontSize = CGFloat.random(in: 16...30)
                n.fontColor = [UIColor(hex: 0xFF6B9D), UIColor(hex: 0xFF8FB8), UIColor(hex: 0xFFB3D1)][i % 3]
                n.position = center
                n.zPosition = 7
                addChild(n)
                let dx = CGFloat.random(in: -90...90), dy = CGFloat.random(in: 60...190)
                let t = Double.random(in: 0.9...1.5)
                n.run(.sequence([.group([.moveBy(x: dx, y: dy, duration: t), .fadeOut(withDuration: t), .scale(to: 1.5, duration: t)]), .removeFromParent()]))
            }
            ring(at: center, color: UIColor(hex: 0xFF6B9D), maxRadius: 110, width: 4, duration: 0.5)
        case .stardust:
            se(.sparkle)
            for i in 0..<28 {
                let n = SKLabelNode(text: i % 3 == 0 ? "✦" : "★")
                n.fontName = "AvenirNext-Heavy"
                n.fontSize = CGFloat.random(in: 10...24)
                n.fontColor = [UIColor(hex: 0xFFD166), UIColor(hex: 0xFFF2B3), .white][i % 3]
                n.position = center
                n.zPosition = 7
                addChild(n)
                let a = Double.random(in: 0...(2 * .pi)), r = CGFloat.random(in: 40...170)
                let t = Double.random(in: 0.7...1.3)
                n.run(.sequence([.group([.moveBy(x: CGFloat(cos(a)) * r, y: CGFloat(sin(a)) * r, duration: t), .fadeOut(withDuration: t), .rotate(byAngle: CGFloat.random(in: -3...3), duration: t)]), .removeFromParent()]))
            }
            flashScreen(UIColor(hex: 0xFFD166), peak: 0.25, duration: 0.5)
        }
    }

    private func run(after delay: Double, _ block: @escaping () -> Void) {
        self.run(.sequence([.wait(forDuration: delay), .run(block)]))
    }

    private func flashScreen(_ color: UIColor, peak: CGFloat, duration: Double) {
        let n = SKSpriteNode(color: color, size: CGSize(width: GameScene.W, height: GameScene.H))
        n.position = CGPoint(x: GameScene.W / 2, y: GameScene.H / 2)
        n.zPosition = 9
        n.alpha = 0
        addChild(n)
        n.run(.sequence([.fadeAlpha(to: peak, duration: duration * 0.2), .fadeOut(withDuration: duration * 0.8), .removeFromParent()]))
    }

    fileprivate func ring(at p: CGPoint, color: UIColor, maxRadius: CGFloat, width: CGFloat, duration: Double) {
        let n = SKShapeNode(circleOfRadius: 4)
        n.strokeColor = color
        n.fillColor = .clear
        n.lineWidth = width
        n.position = p
        n.zPosition = 7
        addChild(n)
        n.run(.sequence([.group([.scale(to: maxRadius / 4, duration: duration), .fadeOut(withDuration: duration)]), .removeFromParent()]))
    }

    fileprivate func burst(at p: CGPoint, count: Int, colors: [UIColor], speed: ClosedRange<CGFloat>, size: ClosedRange<CGFloat>,
                       life: ClosedRange<Double>, gravity: CGFloat) {
        for i in 0..<count {
            let d = CGFloat.random(in: size)
            let n = SKSpriteNode(color: colors[i % colors.count], size: CGSize(width: d, height: d))
            n.position = p
            n.zPosition = 7
            addChild(n)
            let a = Double.random(in: 0...(2 * .pi)), v = CGFloat.random(in: speed), t = Double.random(in: life)
            let dx = CGFloat(cos(a)) * v * CGFloat(t), dy = CGFloat(sin(a)) * v * CGFloat(t) - gravity * CGFloat(t) * CGFloat(t)
            n.run(.sequence([.group([.moveBy(x: dx, y: dy, duration: t), .fadeOut(withDuration: t), .scale(to: 0.2, duration: t)]), .removeFromParent()]))
        }
    }
}

// MARK: 報酬の演出(軌跡・被弾の光・オーラ・撃破)。見た目だけで、ゲームの計算には関わらない

extension GameScene {
    fileprivate func buildAura(_ r: Reward) {
        let color = RewardArt.uiColor(r)
        let node = SKNode()
        node.zPosition = 2.5
        let n = RewardArt.particleCount(r)
        switch r.style {
        case .ring:
            let c = SKShapeNode(circleOfRadius: 16)
            c.strokeColor = color; c.fillColor = .clear; c.lineWidth = 1.5; c.alpha = 0.8
            node.addChild(c)
            node.run(.repeatForever(.sequence([.scale(to: 1.25, duration: 0.7), .scale(to: 1.0, duration: 0.7)])))
        case .dots, .star, .wave:
            for i in 0..<n {
                let a = CGFloat(i) / CGFloat(n) * 2 * .pi
                let d = SKSpriteNode(color: i % 2 == 0 ? color : RewardArt.accent(r), size: CGSize(width: r.style == .star ? 4 : 3, height: r.style == .star ? 4 : 3))
                if r.style == .star { d.zRotation = .pi / 4 }
                d.position = CGPoint(x: cos(a) * 17, y: sin(a) * 17)
                node.addChild(d)
            }
            node.run(.repeatForever(.rotate(byAngle: r.style == .wave ? -2 * .pi : 2 * .pi, duration: r.style == .wave ? 2.4 : 3.2)))
        }
        auraNode = node
        addChild(node)
    }

    /// 倒せる雑魚: 弾が当たると白く光り、倒されると小さく弾けて消える(見た目だけ。計算は Simulation)
    private func renderMooks() {
        // 雑魚を全部倒して場面を抜けた: 最後の1体も、ほかと同じく弾けて消える(場面が切り替わる前に)
        if sim.mookClears > shownMookClears {
            shownMookClears = sim.mookClears
            for (k, n) in mookNodes.enumerated() where k < mookEmitterIndex.count && !mookGone.contains(mookEmitterIndex[k]) {
                mookGone.insert(mookEmitterIndex[k])
                burstMook(n)
            }
            return
        }
        let motion = sim.stage.motions(forWave: sim.waveIndex).mook
        for (k, n) in mookNodes.enumerated() where k < mookEmitterIndex.count {
            let idx = mookEmitterIndex[k]
            if sim.mookDestroyed(idx) {
                guard !mookGone.contains(idx) else { continue }
                mookGone.insert(idx)
                burstMook(n)
                continue
            }
            let lit = idx < sim.mookFlash.count && sim.mookFlash[idx] > 0
            // 動く発射台(1.5.4)の雑魚は、発射台と一緒に動く(当たり判定も同じ位置。Simulation.emitterPoint)
            if idx < sim.currentEmitters.count, sim.currentEmitters[idx].mv != nil { let q = sim.emitterPoint(idx); mookBase[k] = pos(q.x, q.y); n.position = mookBase[k] }
            // 絵だけの動き・じぶんの画像の動き(1.7.0)
            if let pose = motion.map({ $0.pose(at: max(0, sim.waveT) + Double(k) * 0.37) }) {
                n.position = CGPoint(x: mookBase[k].x + pose.dx, y: mookBase[k].y - pose.dy)
                n.zRotation = -CGFloat(pose.angle)
                let side = EnemyArt.mookPoints(size: sim.mookSizeIndex ?? 1) * CGFloat(pose.scale)
                n.size = CGSize(width: side, height: side)
            }
            if !mookAnim.isEmpty, idx < sim.currentEmitters.count {
                let m = sim.currentEmitters[idx]
                let phaseT = (max(0, sim.waveT) - m.s).truncatingRemainder(dividingBy: max(0.05, m.i))
                let attack = sim.waveT >= m.s && phaseT >= 0 && phaseT < 0.25
                if let t = mookAnim.texture(state: attack ? .attack : m.mv != nil ? .move : .idle, time: sim.t) { n.texture = t }
            }
            n.color = .white
            n.colorBlendFactor = lit ? 0.85 : 0
        }
    }

    /// 降参: その場で落ちたものとして終える(記録はここまで。サーバーも「記録が尽きたら、その場で落ちた」と計算する)
    func forfeit() {
        guard !finished else { return }
        finished = true
        onFinish?(sim, moves)
    }

    /// 勝ちが決まったので、ここで終える(弾幕バトル。いまのステップのあとで止める。記録はそこまで)
    func endAfterThisStep() { stopRequested = true }

    /// 弾幕バトルの相手の自機: 自分と同じ形を薄く出す。落ちたら弾けて消える(見た目だけで、当たり判定はない)
    private func renderGhost() {
        guard let provider = ghostPosition, !ghostGone else { return }
        guard let g = provider() else { ghostNode?.isHidden = true; return }
        let node: SKSpriteNode
        if let n = ghostNode { node = n } else {
            node = SKSpriteNode(texture: shipNode.texture, size: shipNode.size)
            node.alpha = 0.38
            node.colorBlendFactor = 0.55
            node.color = UIColor(red: 1, green: 0.42, blue: 0.62, alpha: 1)
            node.zPosition = 2.9
            addChild(node)
            ghostNode = node
        }
        // 設定で相手の自機を消しているときは、描かずに位置だけ追う(落ちたときの爆発は、その場所に出す)
        node.isHidden = !CosmeticsStore.shared.battleGhostOn
        node.position = pos(g.x, g.y)
        // 勝ちが決まって止めるときは、相手の「落ちた」がまだ届いていなくても、ここで爆発させる
        if !g.alive || stopRequested {
            ghostGone = true
            // 自分が先に落ちて待っている間(画面の裏)は、音も大きな爆発も出さない
            if !finished || stopRequested { opponentDownFX(at: node.position) }
            if effectsOn {
                let burst = SKSpriteNode(texture: node.texture, size: node.size)
                burst.position = node.position; burst.zPosition = 6
                burst.color = .white; burst.colorBlendFactor = 1; burst.alpha = 0.8
                addChild(burst)
                burst.run(.sequence([.group([.scale(to: 2.4, duration: 0.35), .fadeOut(withDuration: 0.35)]), .removeFromParent()]))
            }
            node.removeFromParent()
            ghostNode = nil
        }
    }

    /// 乱入してくるボス: 警告 → 上から現れて名前を出す → 専用の技 → 上へ去る。見た目だけで、計算には関わらない
    private func renderInvasion() {
        guard !invasions.isEmpty else { return }
        let t = sim.t
        for (k, v) in invasions.enumerated() where !invasionWarned.contains(k) && t >= v.start - 1.2 && t < v.start {
            invasionWarned.insert(k)
            if effectsOn { warningLeft = 1.2; warningSoundPending = true }
        }
        guard let k = invasions.firstIndex(where: { t >= $0.start && t < $0.leave + 0.6 }) else {
            if let n = invasionNode { n.removeFromParent(); invasionNode = nil; invasionIndex = nil; invasionArt = nil }
            if !invasionLabel.isHidden { invasionLabel.isHidden = true }
            return
        }
        let v = invasions[k]
        if invasionIndex != k {
            invasionNode?.removeFromParent()
            invasionNode = nil
            invasionIndex = k
            invasionArt = BossSprites.art(v.boss, awakened: false)
            if let art = invasionArt {
                let n = SKSpriteNode(texture: art.frames[0], size: art.size)
                n.zPosition = 1.6   // 弾より奥
                addChild(n)
                invasionNode = n
            }
            invasionLabel.text = L("enemy.boss.\(v.boss.rawValue)")
            invasionLabel.fontSize = 20
            invasionLabel.fontColor = Palette.gold
            invasionLabel.zPosition = 8
            if invasionLabel.parent == nil { addChild(invasionLabel) }
        }
        let homeY = RankedStage.invasionY * Double(GameScene.H)
        let off = -(Double(invasionArt?.size.height ?? 100) / 2 + 10)
        // 現れる(1.2秒で減速しながら)・去る(0.6秒で加速しながら)
        var y = homeY
        if t < v.start + 1.2 { let p = (t - v.start) / 1.2; y = off + (homeY - off) * (1 - (1 - p) * (1 - p)) }
        if t > v.leave { let p = min(1, (t - v.leave) / 0.6); y = homeY + (off - homeY) * p * p }
        if let n = invasionNode, let art = invasionArt {
            n.position = pos(RankedStage.invasionX * Double(GameScene.W), y)
            let action: BossSprites.Action?
            let from: Double
            if t >= v.shotStart && t < v.shotEnd { action = .attack; from = v.shotStart }
            else if t >= v.shotStart - 0.48 && t < v.shotStart { action = .windup; from = v.shotStart - 0.48 }
            else if t >= v.shotEnd && t < v.shotEnd + 0.24 { action = .recover; from = v.shotEnd }
            else { action = nil; from = 0 }
            if let a = action, let set = art.actions[a], !set.frames.isEmpty {
                let i = Int(max(0, t - from) / (a == .attack ? art.attackFrameDuration : art.actionFrameDuration))
                n.texture = set.frames[a == .attack ? i % set.frames.count : min(i, set.frames.count - 1)]
            } else {
                n.texture = art.frames[art.frameIndex(at: max(0, t))]
            }
        }
        invasionLabel.position = pos(Double(GameScene.W) / 2, homeY + 90)
        invasionLabel.isHidden = t > v.start + 2.2
    }

    /// 弾幕バトルで相手が落ちたときの爆発(見た目と音だけ。計算には関わらない)。演出がオフなら、音と振動だけ
    private func opponentDownFX(at p: CGPoint) {
        se(.boom)
        if !isPreview { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        guard effectsOn else { return }
        let pink = UIColor(hex: 0xFF6B9D)
        flashScreen(.white, peak: 0.35, duration: 0.3)
        ring(at: p, color: .white, maxRadius: 60, width: 5, duration: 0.35)
        ring(at: p, color: pink, maxRadius: 120, width: 5, duration: 0.6)
        burst(at: p, count: 40, colors: [pink, UIColor(hex: 0xFFB3D1), UIColor(hex: 0xFFD166), .white], speed: 60...210, size: 3...7, life: 0.5...1.0, gravity: 50)
        run(after: 0.18) { [weak self] in
            self?.ring(at: p, color: UIColor(hex: 0xFFD166), maxRadius: 90, width: 3, duration: 0.5)
            self?.burst(at: p, count: 18, colors: [pink, .white], speed: 40...130, size: 2...5, life: 0.5...0.9, gravity: 40)
        }
    }

    /// 倒した雑魚を、白く光って広がりながら消す
    private func burstMook(_ n: SKSpriteNode) {
        if effectsOn {
            let burst = SKSpriteNode(texture: n.texture, size: n.size)
            burst.position = n.position; burst.zPosition = 6
            burst.color = .white; burst.colorBlendFactor = 1
            addChild(burst)
            burst.run(.sequence([.group([.scale(to: 1.8, duration: 0.25), .fadeOut(withDuration: 0.25)]), .removeFromParent()]))
        }
        n.isHidden = true
        se(.boom)
    }

    fileprivate func renderRewardFX() {
        auraNode?.position = shipNode.position
        guard tick60 else { return }   // 粒を出す間隔は、60コマ/秒のときと同じにする
        fxFrame += 1
        // 軌跡: 3フレームごとに、自機の後ろに小さな粒を残す
        if let r = fx.trail, fxFrame % 3 == 0 {
            let color = RewardArt.uiColor(r)
            let size: CGFloat = r.style == .star ? 5 : 4
            let n = SKSpriteNode(color: fxFrame % 6 == 0 ? color : RewardArt.accent(r), size: CGSize(width: size, height: size))
            if r.style == .star { n.zRotation = .pi / 4 }
            let wobble: CGFloat = r.style == .wave ? CGFloat(sin(Double(fxFrame) * 0.4)) * 6 : 0
            n.position = CGPoint(x: shipNode.position.x + wobble, y: shipNode.position.y - 10)
            n.zPosition = 2.8
            addChild(n)
            if r.style == .ring {
                n.removeFromParent()
                ring(at: CGPoint(x: shipNode.position.x, y: shipNode.position.y - 8), color: color, maxRadius: 14, width: 1.2, duration: 0.35)
            } else {
                n.run(.sequence([.group([.moveBy(x: 0, y: -18, duration: 0.4), .fadeOut(withDuration: 0.4), .scale(to: 0.2, duration: 0.4)]), .removeFromParent()]))
            }
        }
        // 被弾の光: 自機のライフ(HP 制なら自機の HP)が減ったときだけ、自機の位置に散らす。
        // sim.hp はボスの HP なので見ない(以前はボスに弾が当たるたびに自機のまわりが光り、敵の弾が見づらかった)
        let life = sim.lifeLeft
        if life < fxLastLife, let r = fx.hitSpark {
            let colors = [RewardArt.uiColor(r), RewardArt.accent(r), .white]
            burst(at: shipNode.position, count: RewardArt.particleCount(r) * 3, colors: colors, speed: 50...160, size: 2...5, life: 0.4...0.8, gravity: 0)
            if r.style == .ring { ring(at: shipNode.position, color: RewardArt.uiColor(r), maxRadius: 60, width: 3, duration: 0.45) }
        }
        fxLastLife = life
    }

    fileprivate func rewardBurst(_ r: Reward, at center: CGPoint) {
        let colors = [RewardArt.uiColor(r), RewardArt.accent(r), .white]
        burst(at: center, count: RewardArt.particleCount(r) * 6, colors: colors, speed: 60...220, size: 3...7, life: 0.7...1.3, gravity: r.style == .star ? 60 : 0)
        ring(at: center, color: RewardArt.uiColor(r), maxRadius: 130, width: 4, duration: 0.6)
    }
}
