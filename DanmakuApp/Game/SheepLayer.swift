import SpriteKit
import UIKit
import DanmakuCore

/// 竜王・羊王の場面の演出(GameScene は、場面ごとにどちらかを使う)
protocol GiantLayer: AnyObject {
    var root: SKNode { get }
    /// 姿が変わるカットインを出している間か
    var isCutInShowing: Bool { get }
    func resetScene()
    func advance(_ sim: Simulation)
    func render(_ sim: Simulation, boss: SKSpriteNode)
    func cameraOffset() -> (dx: CGFloat, dy: CGFloat, zoom: CGFloat)
}
extension DragonLayer: GiantLayer {}

/// 羊王(1.8.0。2027 年・未年のお正月の期間限定)の場面の演出(見た目だけで、計算には関わらない)。
/// 試射場(art/bosses/patterns/template.html の「羊王の演出」)の移植。作りは DragonLayer と同じ:
/// 論理px 1 = 1 ドットの絵に描いて、最近傍で拡大する。60Hz(シミュレーションの 2 ステップ)ごとに 1 コマ進める。
/// 背景(夜空とひつじ雲)・弾・予告(柵・おみくじ・大玉の進む先)・富士・初日の出・のびる餅・ひつじ雲・夢の時間と昼夜の知らせを描く
final class SheepLayer: GiantLayer {
    private static let W = Int(DanmakuConfig.width), H = Int(DanmakuConfig.height)
    private static let Wd = Double(W), Hd = Double(H)

    // MARK: 色(試射場と同じ)

    /// 姿ごと(通常の白雲・宵闇・悪夢・金羊毛): 濃い・中・明るい・白
    static let FXC: [[String]] = [["#aa6822", "#ecac3a", "#ffe282", "#fffaf0"], ["#28328c", "#5a8cf0", "#a4d2ff", "#f0fcff"],
                                  ["#700e48", "#d22c9a", "#ff82dc", "#ffe6fa"], ["#c88c28", "#ffc83c", "#fff0aa", "#ffffff"]]
    /// 背景: 空の上・下・足元の明かり・雲の色
    private static let BGC: [(String, String, String, [UInt8])] = [("#070a22", "#231a48", "#ff9a50", [90, 96, 170]), ("#03051a", "#101c4c", "#5aa0ff", [40, 60, 140]),
                                                                  ("#0c0214", "#30083a", "#ff50c8", [110, 30, 110]), ("#1e0c1a", "#5a2430", "#ffd070", [200, 120, 90])]
    /// 毛の色(白・影・ふち)
    private static let SW: [[String]] = [["#fffaf4", "#f0d6dc", "#cda4be"], ["#d6deff", "#9ea8ee", "#686ac4"], ["#c896ff", "#8246c8", "#ff5adc"], ["#fff6c4", "#ffd064", "#dc8e2a"]]
    /// 富士の色: 明るい斜面・暗い斜面・雪・ふち
    private static let FUJI: [[String]] = [["#5078dc", "#324ba8", "#fffaf4", "#aac8ff"], ["#3c50b4", "#1e2878", "#e6f0ff", "#8caaff"],
                                           ["#78288c", "#3c0f50", "#ffdcf5", "#ff78dc"], ["#dc5a50", "#96283c", "#fffae6", "#ffd28c"]]
    /// おみくじ(大吉・吉・凶・大凶)の、文字の色と紙の色。文字は、どの言語でも漢字のまま(お正月の絵として)
    private static let FORTUNE = ["大吉", "吉", "凶", "大凶"]
    private static let INK = ["#e8a020", "#e83840", "#5a4a78", "#1e1428"], PAPER = ["#fff6d0", "#fffaf4", "#e6e0f0", "#b8a8c8"]

    private static func col(_ hex: String) -> CGColor { DragonLayer.col(hex) }
    private static let white = col("#ffffff"), black = col("#000000")
    @inline(__always) private static func hs(_ i: Double, _ s: Double) -> Double { DragonLayer.hs(i, s) }

    // MARK: 状態(見た目だけ)

    private struct Spark { var x, y, vx, vy: Double; var t = 0.0; var life: Double; var s: Double; var g: Double; var k: Int }
    private struct Flash { var x, y, r: Double; var t = 0; var life: Int; var ring = false }
    private var fx: [Spark] = []
    private var flashes: [Flash] = []
    private var shake = 0.0
    private var punch = 0.0
    private var heat = 0
    private var seed: UInt32 = 0x2027_0101
    private func rand() -> Double {
        seed = seed &* 1_664_525 &+ 1_013_904_223
        return Double(seed >> 8) / Double(1 << 24)
    }
    /// 60Hz の時計と、背景の時計(夢の時間の間は、空もゆっくり流れる)
    private var T = 0
    private var bgT = 0.0
    private var lastTick = -1
    private var started: Set<Int> = []
    private var lastLife = -1
    private var lastForm = -1
    private var formCutT = -1
    var isCutInShowing: Bool { formCutT >= 0 }
    private var formCut = 0
    private var formPhase = 1
    /// 見た演出の合図の通し番号
    private var lastEvent = -1

    // MARK: 絵を置く部品

    let root = SKNode()
    private let bgNode = SKSpriteNode()
    private let backNode = SKSpriteNode()
    private let frontNode = SKSpriteNode()
    private let sparkNode = SKSpriteNode()
    private let overNode = SKSpriteNode()
    private let bgC: CGContext, backC: CGContext, frontC: CGContext, sparkC: CGContext, overC: CGContext
    private let NOISE: [UInt8]
    private var skyClouds: [Int: CGImage] = [:]
    private var glowImgs: [String: CGImage] = [:]
    private var sprites: [String: CGImage] = [:]
    private var cloudSprites: [String: CGImage] = [:]

    init() {
        func ctx() -> CGContext {
            let c = CGContext(data: nil, width: SheepLayer.W, height: SheepLayer.H, bitsPerComponent: 8, bytesPerRow: SheepLayer.W * 4,
                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            // 試射場と同じ、左上が原点・下向きが +y
            c.translateBy(x: 0, y: CGFloat(SheepLayer.H)); c.scaleBy(x: 1, y: -1)
            return c
        }
        bgC = ctx(); backC = ctx(); frontC = ctx(); sparkC = ctx(); overC = ctx()
        var s: UInt32 = 20270101
        func r() -> Double { s = s &* 1_664_525 &+ 1_013_904_223; return Double(s >> 8) / Double(1 << 24) }
        // くり返せる雲の模様(128×128)
        let n = 128
        let oct: [(Int, Double, [Double])] = [(4, 0.42), (8, 0.3), (16, 0.18), (32, 0.1)].map { ($0.0, $0.1, (0..<($0.0 * $0.0)).map { _ in r() }) }
        var noise = [UInt8](repeating: 0, count: n * n)
        for y in 0..<n { for x in 0..<n {
            var v = 0.0
            for (sz, w, a) in oct {
                let u = Double(x) / Double(n) * Double(sz), t = Double(y) / Double(n) * Double(sz)
                let x0 = Int(u), y0 = Int(t), tx = u - Double(x0), ty = t - Double(y0)
                let sx = tx * tx * (3 - 2 * tx), sy = ty * ty * (3 - 2 * ty), x1 = (x0 + 1) % sz, y1 = (y0 + 1) % sz
                let top = a[y0 * sz + x0] * (1 - sx) + a[y0 * sz + x1] * sx
                let bottom = a[y1 * sz + x0] * (1 - sx) + a[y1 * sz + x1] * sx
                v += w * (top * (1 - sy) + bottom * sy)
            }
            noise[y * n + x] = UInt8(max(0, min(255, (v - 0.22) / 0.56 * 255)))
        } }
        NOISE = noise

        let size = CGSize(width: SheepLayer.W, height: SheepLayer.H), mid = CGPoint(x: SheepLayer.W / 2, y: SheepLayer.H / 2)
        for (node, z) in [(bgNode, -1.0), (backNode, 1.7), (frontNode, 2.5), (sparkNode, 2.55), (overNode, 6.0)] as [(SKSpriteNode, CGFloat)] {
            node.size = size; node.position = mid; node.zPosition = z
            root.addChild(node)
        }
        sparkNode.blendMode = .add
    }

    /// 羊王の場面に入ったとき、前の場面の演出(火花・ゆれ・カットイン)を持ち越さない
    func resetScene() {
        fx.removeAll(); flashes.removeAll(); started.removeAll()
        shake = 0; punch = 0; heat = 0
        lastTick = -1; lastLife = -1; lastForm = -1; formCutT = -1; lastEvent = -1
    }

    // MARK: 進める(60Hz)

    func advance(_ sim: Simulation) {
        let tick60 = sim.tick / 2
        if lastTick < 0 { lastTick = tick60 }
        let n = min(4, tick60 - lastTick)
        lastTick = tick60
        guard n > 0 else { return }
        for _ in 0..<n { step(sim) }
    }

    /// いまの夢の時間の速さ(0〜1。1 はふつうの速さ)
    private func dreamRate(_ sim: Simulation) -> Double {
        min(1, sim.dragon.sheep.dreamStep / DanmakuConfig.step)
    }

    private func step(_ sim: Simulation) {
        T += 1
        let d = sim.dragon, q = d.sheep, lv = sim.dragonForm
        let bp = sim.bossPosition
        bgT += q.dreaming ? 0.15 + 0.85 * dreamRate(sim) : 1
        // 姿が変わった(段階が変わった): カットインと、光の輪
        if lastForm < 0 { lastForm = lv }
        if lv != lastForm {
            lastForm = lv; formCut = lv; formPhase = sim.phase; formCutT = sim.stage.hidesDragonCutIn(forWave: sim.waveIndex) ? -1 : 0
            heat = max(heat, 18); addShake(12); punch = 1
            spark(bp.x, bp.y, 90, 9, life: 40, s: 3)
            flashes.append(Flash(x: bp.x, y: bp.y, r: 300, life: 36, ring: true))
        }
        if formCutT >= 0 { formCutT += 1; if formCutT >= 64 { formCutT = -1 } }
        // 被弾
        if lastLife < 0 { lastLife = sim.lifeLeft }
        if sim.lifeLeft < lastLife { spark(sim.player.x, sim.player.y, 20, 4, life: 20, s: 2); addShake(5) }
        lastLife = sim.lifeLeft
        // 計算からの合図(搗いた・切れた・ぶつかった・入れ替わった…)
        if lastEvent < 0 { lastEvent = q.events.last?.seq ?? 0 }
        for e in q.events where e.seq > lastEvent {
            lastEvent = e.seq
            switch e.kind {
            case .flip: heat = max(heat, 7); addShake(4)
            case .wake: addShake(3)
            case .stomp:
                addShake(9)
                for right in [false, true] { let h = sim.sheepHoof(right); spark(h.x, h.y + 6, 12, 4, a: -.pi / 2, spread: 2.4, life: 22, s: 2) }
            case .snap: spark(e.x, e.y, 10, 3, life: 18, s: 2)
            case .wall: spark(e.x, e.y, 6, 3, life: 14, s: 2)
            case .clash:
                addShake(4); spark(e.x, e.y, 14, 4, life: 18, s: 2)
                flashes.append(Flash(x: e.x, y: e.y, r: 26, life: 12, ring: true))
            case .bounce: addShake(10); spark(e.x, e.y, 24, 5, life: 22, s: 3)
            case .kuji: addShake(e.r >= 2 ? 8 : 3)
            case .burn: addShake(6); heat = max(heat, 10)
            case .puff, .stompStart, .hawk: break
            }
        }
        // 富士がせり上がる間は、足元から土けむり
        for m in d.marks where m.kind == .fuji && m.t > 4 && m.t <= m.wait {
            let k = pow(min(1, Double(m.t) / Double(max(1, m.wait))), 1.6)
            for _ in 0..<2 { spark(m.x + (rand() - 0.5) * m.r * k, SheepLayer.Hd - 4, 1, 3, a: -.pi / 2, spread: 1.4, life: 20, s: 2, k: 1) }
        }
        for z in d.zones where z.active && !started.contains(z.id) {
            started.insert(z.id)
            if z.style == .fuji { addShake(9) }
        }
        started = started.filter { id in d.zones.contains { $0.id == id } }
        for i in fx.indices {
            fx[i].t += 1; fx[i].x += fx[i].vx; fx[i].y += fx[i].vy; fx[i].vy += fx[i].g; fx[i].vx *= 0.95; fx[i].vy *= 0.95
        }
        fx.removeAll { $0.t >= $0.life }
        for i in flashes.indices { flashes[i].t += 1 }
        flashes.removeAll { $0.t >= $0.life }
        if shake > 0 { shake *= 0.86 }
        if punch > 0.02 { punch *= 0.78 } else { punch = 0 }
    }

    private func addShake(_ n: Double) { shake = max(shake, n) }

    private func spark(_ x: Double, _ y: Double, _ n: Int, _ sp: Double, a: Double? = nil, spread: Double = 0.6, life: Double = 24, s: Double = 2, k: Int = 0, g: Double = 0) {
        for _ in 0..<n where fx.count < 600 {
            let an = a.map { $0 + (rand() - 0.5) * spread } ?? rand() * 2 * .pi
            let v = sp * (0.3 + rand() * 0.9)
            fx.append(Spark(x: x, y: y, vx: cos(an) * v, vy: sin(an) * v, life: life * (0.6 + rand() * 0.8), s: s, g: g, k: k))
        }
    }

    // MARK: 描く(画面の書き換えごと)

    func render(_ sim: Simulation, boss: SKSpriteNode) {
        let lv = min(max(sim.dragonForm, 0), 3), C = SheepLayer.FXC[lv].map(SheepLayer.col)
        let B = sim.bossPosition
        drawBackground(sim, lv: lv, C: C)
        // うしろ: 富士・初日の出の太陽・ボスのうしろの光
        clear(backC)
        for m in sim.dragon.marks where m.kind == .fuji { drawFuji(backC, m, lv: lv) }
        for z in sim.dragon.zones where z.style == .dawn { drawSun(backC, sim, z, C: C) }
        drawAura(backC, B: B, lv: lv)
        backNode.texture = texture(backC)
        // 手前: 初日の出の光と影・予告の印・のびた餅・弾・光の輪・ひつじ雲
        clear(frontC)
        for z in sim.dragon.zones where z.style == .dawn { drawDawn(frontC, sim, z, C: C) }
        for m in sim.dragon.marks { drawMark(frontC, m, sim: sim, C: C) }
        if let k = sim.dragon.sheep.kuji { drawKuji(frontC, k, sim: sim, C: C) }
        for p in sim.dragon.sheep.pairs { drawMochi(frontC, p, lv: lv) }
        drawBullets(frontC, sim, lv: lv)
        drawFlashes(frontC, C: C)
        drawClouds(frontC, sim, lv: lv)
        frontNode.texture = texture(frontC)
        clear(sparkC)
        drawParticles(sparkC, C: C)
        sparkNode.texture = texture(sparkC)
        // いちばん上: 夢の時間・昼夜の知らせ・被弾で赤いふち・姿のカットイン・白い光
        clear(overC)
        drawHud(overC, sim, C: C)
        drawOverlay(overC, sim, C: C)
        overNode.texture = texture(overC)
    }

    private func clear(_ c: CGContext) {
        c.saveGState(); c.setBlendMode(.copy); c.setFillColor(CGColor(gray: 0, alpha: 0)); c.fill(CGRect(x: 0, y: 0, width: SheepLayer.W, height: SheepLayer.H)); c.restoreGState()
    }
    private func texture(_ c: CGContext) -> SKTexture? {
        guard let img = c.makeImage() else { return nil }
        let t = SKTexture(cgImage: img); t.filteringMode = .nearest
        return t
    }
    private func drawImage(_ c: CGContext, _ img: CGImage, _ r: CGRect) {
        // 上下を返した座標で、絵が逆さまにならないように描く
        c.saveGState(); c.translateBy(x: r.minX, y: r.maxY); c.scaleBy(x: 1, y: -1)
        c.draw(img, in: CGRect(x: 0, y: 0, width: r.width, height: r.height)); c.restoreGState()
    }
    private func disc(_ c: CGContext, _ x: Double, _ y: Double, _ r: Double, _ col: CGColor) {
        guard r > 0 else { return }
        c.setFillColor(col)
        c.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
    }
    private func poly(_ c: CGContext, _ p: [(Double, Double)]) {
        guard p.count >= 3 else { return }
        c.move(to: CGPoint(x: p[0].0, y: p[0].1)); for q in p.dropFirst() { c.addLine(to: CGPoint(x: q.0, y: q.1)) }; c.closePath(); c.fillPath()
    }
    private func line(_ c: CGContext, _ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) {
        c.move(to: CGPoint(x: x1, y: y1)); c.addLine(to: CGPoint(x: x2, y: y2)); c.strokePath()
    }
    private func text(_ c: CGContext, _ s: String, x: Double, y: Double, size: CGFloat, color: UIColor, center: Bool = false, stroke: UIColor? = nil, strokeWidth: CGFloat = 0) {
        let font = UIFont(name: "AvenirNext-Heavy", size: size) ?? .boldSystemFont(ofSize: size)
        var attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
        if let stroke { attrs[.strokeColor] = stroke; attrs[.strokeWidth] = -strokeWidth }
        let str = s as NSString
        let sz = str.size(withAttributes: attrs)
        UIGraphicsPushContext(c)
        str.draw(at: CGPoint(x: center ? x - Double(sz.width) / 2 : x, y: y - Double(sz.height) / 2), withAttributes: attrs)
        UIGraphicsPopContext()
    }
    private func textWidth(_ s: String, size: CGFloat) -> Double {
        let font = UIFont(name: "AvenirNext-Heavy", size: size) ?? .boldSystemFont(ofSize: size)
        return Double((s as NSString).size(withAttributes: [.font: font]).width)
    }

    // MARK: 背景

    private func skyCloud(_ lv: Int) -> CGImage? {
        if let c = skyClouds[lv] { return c }
        let col = SheepLayer.BGC[lv].3
        var buf = [UInt32](repeating: 0, count: 256 * 256)
        for y in 0..<256 { for i in 0..<256 {
            let n = Int(NOISE[(i >> 1) + ((y >> 1) << 7)]), a: UInt32 = n < 128 ? 0 : n < 152 ? 40 : n < 180 ? 70 : 105
            let r = UInt32(col[0]) * a / 255, g = UInt32(col[1]) * a / 255, b = UInt32(col[2]) * a / 255
            buf[y * 256 + i] = r | g << 8 | b << 16 | a << 24
        } }
        let data = buf.withUnsafeBufferPointer { Data(buffer: $0) }
        guard let prov = CGDataProvider(data: data as CFData) else { return nil }
        let img = CGImage(width: 256, height: 256, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: 1024, space: CGColorSpaceCreateDeviceRGB(),
                          bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: prov, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        skyClouds[lv] = img
        return img
    }
    /// まるい光(中心が濃く、ふちで消える)
    private func glowSpr(_ hex: String) -> CGImage? {
        if let g = glowImgs[hex] { return g }
        guard let c = CGContext(data: nil, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 256, space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let base = SheepLayer.col(hex)
        let cols = [base, base.copy(alpha: 0.6)!, base.copy(alpha: 0.2)!, base.copy(alpha: 0)!] as CFArray
        if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cols, locations: [0, 0.35, 0.7, 1]) {
            c.drawRadialGradient(g, startCenter: CGPoint(x: 32, y: 32), startRadius: 0, endCenter: CGPoint(x: 32, y: 32), endRadius: 32, options: [])
        }
        let img = c.makeImage()
        glowImgs[hex] = img
        return img
    }

    /// 背景: 姿ごとの夜空・またたく星・流れるひつじ雲・足元の明かり。夜(逆夢)は暗く、初日の出の前は暗くなる
    private func drawBackground(_ sim: Simulation, lv: Int, C: [CGColor]) {
        let c = bgC, B = SheepLayer.BGC[lv], W = SheepLayer.Wd, H = SheepLayer.Hd, t = bgT
        if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [SheepLayer.col(B.0), SheepLayer.col(B.1)] as CFArray, locations: [0, 1]) {
            c.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: H), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }
        let dim = SheepLayer.col("#6a64a0")
        for i in 0..<70 {
            let di = Double(i)
            let x = (SheepLayer.hs(di, 1) * W).rounded(.down)
            let y = ((SheepLayer.hs(di, 2) * H + t * (0.12 + SheepLayer.hs(di, 3) * 0.25)).truncatingRemainder(dividingBy: H)).rounded(.down)
            let tw = (T + i * 13) % 90 < 70
            if !tw && i % 3 != 0 { continue }
            c.setFillColor(i % 9 == 0 ? C[3] : i % 4 == 0 ? C[2] : dim)
            let s: Double = i % 11 == 0 ? 2 : 1
            c.fill(CGRect(x: x, y: y, width: s, height: s))
            if i % 23 == 0 && tw { c.fill(CGRect(x: x - 2, y: y, width: 5, height: 1)); c.fill(CGRect(x: x, y: y - 2, width: 1, height: 5)) }
        }
        if let ct = skyCloud(lv) {
            c.interpolationQuality = .none
            for (sc, sp, al, ox) in [(1.6, 0.22, 0.5, 30.0), (2.6, 0.5, 0.42, 150.0)] {
                c.setAlpha(al)
                let S = 256 * sc, off = (t * sp).truncatingRemainder(dividingBy: S), dx = sin(t * 0.003 + sc) * 40 + ox
                var y = off - S
                while y < H {
                    var x = -S + dx.truncatingRemainder(dividingBy: S)
                    while x < W { drawImage(c, ct, CGRect(x: x.rounded(), y: y.rounded(), width: S, height: S)); x += S }
                    y += S
                }
            }
            c.setAlpha(1)
        }
        let glow = SheepLayer.col(B.2)
        if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [glow.copy(alpha: 0)!, glow.copy(alpha: lv == 3 ? 0.345 : 0.22)!] as CFArray, locations: [0, 1]) {
            c.saveGState(); c.clip(to: CGRect(x: 0, y: H * 0.55, width: W, height: H * 0.45))
            c.drawLinearGradient(g, start: CGPoint(x: 0, y: H * 0.55), end: CGPoint(x: 0, y: H), options: [])
            c.restoreGState()
        }
        if sim.dragon.sheep.phase == 1 {       // 夜(逆夢)
            c.setFillColor(CGColor(srgbRed: 4 / 255, green: 6 / 255, blue: 40 / 255, alpha: 0.42)); c.fill(CGRect(x: 0, y: 0, width: W, height: H))
        }
        var dark = 0.0
        for z in sim.dragon.zones where z.style == .dawn && !z.active { dark = max(dark, 0.35 * Double(z.t) / Double(max(1, z.warn))) }
        if dark > 0 { c.setFillColor(CGColor(gray: 0, alpha: dark)); c.fill(CGRect(x: 0, y: 0, width: W, height: H)) }
        bgNode.texture = texture(c)
    }

    /// ボスのうしろの光
    private func drawAura(_ c: CGContext, B: Point, lv: Int) {
        guard let g = glowSpr(SheepLayer.FXC[lv][1]) else { return }
        let r = 190 + Double(lv) * 16 + 10 * sin(Double(T) * 0.07)
        c.saveGState(); c.setBlendMode(.plusLighter)
        c.setAlpha([0.12, 0.26, 0.32, 0.4][lv] + 0.05 * sin(Double(T) * 0.11))
        c.interpolationQuality = .medium
        drawImage(c, g, CGRect(x: B.x - r, y: B.y - r * 0.8 + 10, width: r * 2, height: r * 1.6))
        c.restoreGState()
    }

    // MARK: 富士・初日の出

    /// 富士: 予告のあいだに足元からせり上がり、消える前に沈む。山の中は当たる
    private func drawFuji(_ c: CGContext, _ m: DragonMark, lv: Int) {
        let H = SheepLayer.Hd, cx = m.x, hh = H - m.y, hw = m.r / 2
        let on = m.t > m.wait, left = m.life - m.t
        let k = on ? min(1, Double(left) / 26) : pow(min(1, Double(m.t) / Double(max(1, m.wait))), 1.6)
        let pal = SheepLayer.FUJI[lv].map(SheepLayer.col)
        let top = H - hh * k
        func px(_ y: Double) -> Double { hw * (y - top) / max(0.001, hh * k) }
        c.saveGState()
        if !on {
            // 予告: 山の形の点線と、うすい色
            c.setStrokeColor((m.t >> 2) % 2 == 1 ? SheepLayer.white : pal[3]); c.setLineWidth(2); c.setLineDash(phase: 0, lengths: [6, 5])
            c.move(to: CGPoint(x: cx - hw, y: H)); c.addLine(to: CGPoint(x: cx, y: H - hh)); c.addLine(to: CGPoint(x: cx + hw, y: H)); c.strokePath()
            c.setLineDash(phase: 0, lengths: [])
            c.setFillColor(pal[3]); c.setAlpha(0.12 + 0.1 * Double(m.t) / Double(max(1, m.wait)))
            poly(c, [(cx - hw, H), (cx, H - hh), (cx + hw, H)])
            c.setAlpha(0.8)
        }
        // 山(暗い斜面 → 左の明るい斜面 → 雪 → ふち)
        c.setFillColor(pal[1]); poly(c, [(cx - px(H), H), (cx - px(top), top), (cx + px(top), top), (cx + px(H), H)])
        c.setFillColor(pal[0]); poly(c, [(cx - px(H) + 5, H), (cx, top + 3), (cx + px(H) * 0.25, H)])
        let sy = top + hh * k * 0.3
        var snow: [(Double, Double)] = [(cx, top), (cx - px(sy), sy)]
        for i in 1...7 {
            let u = Double(i) / 7
            snow.append((cx - px(sy) + 2 * px(sy) * (u - 0.07), sy + (i % 2 == 1 ? 12 : 22) * k))
            snow.append((cx - px(sy) + 2 * px(sy) * u, sy))
        }
        c.setFillColor(pal[2]); poly(c, snow)
        c.setStrokeColor(pal[3]); c.setLineWidth(2)
        c.move(to: CGPoint(x: cx - px(H), y: H)); c.addLine(to: CGPoint(x: cx, y: top)); c.addLine(to: CGPoint(x: cx + px(H), y: H)); c.strokePath()
        c.restoreGState()
    }

    /// 初日の出の太陽(本体のうしろ)
    private func drawSun(_ c: CGContext, _ sim: Simulation, _ z: DragonZone, C: [CGColor]) {
        guard let s = sim.dragon.sheep.dawn else { return }
        let lv = min(max(sim.dragonForm, 0), 3)
        let on = z.active, zt = Double(z.t), warn = Double(max(1, z.warn))
        let k = on ? min(1, (zt - warn) / 10, Double(z.warn + z.dur - z.t) / 20) : min(1, zt / warn)
        let r = 54 + 4 * sin(zt * 0.1), x = s.sun.x, y = s.sun.y + (on ? 0 : 40 * (1 - k))
        if let g = glowSpr(SheepLayer.FXC[lv][1]) {
            c.saveGState(); c.setBlendMode(.plusLighter); c.setAlpha(0.5 + 0.4 * k); c.interpolationQuality = .medium
            drawImage(c, g, CGRect(x: x - r * 3, y: y - r * 3, width: r * 6, height: r * 6))
            c.restoreGState()
        }
        c.setFillColor(C[1]); c.setAlpha(0.5)
        for i in 0..<16 {
            let a = Double(i) * 2 * .pi / 16 + zt * 0.01, l = r * (i % 2 == 1 ? 2.4 : 3.2) * (0.6 + 0.4 * k)
            poly(c, [(x + cos(a - 0.05) * r, y + sin(a - 0.05) * r), (x + cos(a) * l, y + sin(a) * l), (x + cos(a + 0.05) * r, y + sin(a + 0.05) * r)])
        }
        c.setAlpha(1)
        for (q, col) in [(1.0, C[1]), (0.86, C[2]), (0.66, C[3]), (0.4, SheepLayer.white)] { disc(c, x.rounded(), y.rounded(), r * q, col) }
    }

    /// 初日の出: 画面じゅうの光。羊王の影(扇形)の中だけ暗い
    private func drawDawn(_ c: CGContext, _ sim: Simulation, _ z: DragonZone, C: [CGColor]) {
        guard let s = sim.dragon.sheep.dawn else { return }
        let W = SheepLayer.Wd, H = SheepLayer.Hd
        let on = z.active, zt = Double(z.t), warn = Double(max(1, z.warn))
        let k = on ? min(1, (zt - warn) / 10, Double(z.warn + z.dur - z.t) / 20) : min(1, zt / warn)
        let a0 = Double.pi / 2 - s.th - s.al, a1 = Double.pi / 2 - s.th + s.al
        func wedge() {
            c.move(to: CGPoint(x: s.piv.x, y: s.piv.y))
            c.addLine(to: CGPoint(x: s.piv.x + cos(a0) * 900, y: s.piv.y + sin(a0) * 900))
            c.addLine(to: CGPoint(x: s.piv.x + cos(a1) * 900, y: s.piv.y + sin(a1) * 900))
            c.closePath()
        }
        c.saveGState()
        c.beginTransparencyLayer(auxiliaryInfo: nil)
        c.setFillColor(C[2]); c.setAlpha(on ? 0.4 * k + 0.05 * sin(zt * 0.5) : 0.1 * k); c.fill(CGRect(x: 0, y: 0, width: W, height: H))
        if on {
            // 太陽から走る光の筋
            c.setStrokeColor(SheepLayer.white); c.setLineWidth(1); c.setAlpha(0.5 * k)
            for i in 0..<26 {
                let di = Double(i)
                let a = Double.pi / 2 - s.th + (SheepLayer.hs(di, 1) - 0.5) * 3 + sin(zt * 0.02 + di) * 0.05
                let d0 = 120 + (zt * 9 + SheepLayer.hs(di, 2) * 700).truncatingRemainder(dividingBy: 700)
                line(c, s.sun.x + cos(a) * d0, s.sun.y + sin(a) * d0, s.sun.x + cos(a) * (d0 + 40), s.sun.y + sin(a) * (d0 + 40))
            }
        }
        // 影の中は、光を抜く
        c.setAlpha(1); c.setBlendMode(.clear); c.setFillColor(SheepLayer.black); wedge(); c.fillPath(); c.setBlendMode(.normal)
        c.endTransparencyLayer()
        c.setFillColor(SheepLayer.col("#04020c")); c.setAlpha(on ? 0.5 : 0.3 * k); wedge(); c.fillPath()
        c.setAlpha(on ? 1 : 0.5 + 0.5 * Double((z.t >> 2) % 2)); c.setStrokeColor(on ? SheepLayer.white : C[3]); c.setLineWidth(2)
        if !on { c.setLineDash(phase: 0, lengths: [8, 6]) }
        wedge(); c.strokePath(); c.setLineDash(phase: 0, lengths: [])
        if !on { c.setFillColor(C[3]); c.setAlpha(1); c.fill(CGRect(x: s.piv.x - 60, y: 210, width: 120 * (1 - k), height: 3)) }
        c.restoreGState()
    }

    // MARK: 予告の印

    private func drawMark(_ c: CGContext, _ m: DragonMark, sim: Simulation, C: [CGColor]) {
        let H = SheepLayer.Hd, W = SheepLayer.Wd, blink = (m.t >> 2) % 2 == 1, mt = Double(m.t)
        switch m.kind {
        case .fence:
            // 柵: 木の柵と、跳び越えてもらえる安全な帯(画面の上から下まで)。上に「羊が n 匹」
            let dimmed = m.wait > 0 && m.t < m.wait, hw = m.r - 11
            let e = min(1, mt / 8, Double(m.life - m.t) / 8)
            c.saveGState()
            c.setAlpha((dimmed ? 0.3 : 0.75) * e); c.setFillColor(SheepLayer.black); c.fill(CGRect(x: m.x - hw, y: 0, width: hw * 2, height: H))
            c.setAlpha((dimmed ? 0.12 : 0.22 + (blink ? 0.08 : 0)) * e); c.setFillColor(C[2]); c.fill(CGRect(x: m.x - hw, y: 0, width: hw * 2, height: H))
            c.setAlpha((dimmed ? 0.4 : 1) * e); c.setFillColor(blink && !dimmed ? SheepLayer.white : C[2])
            c.fill(CGRect(x: m.x - hw - 1, y: 0, width: 2, height: H)); c.fill(CGRect(x: m.x + hw - 1, y: 0, width: 2, height: H))
            var y = 10.0
            while y < H {
                c.setFillColor(SheepLayer.col("#6e4628")); c.fill(CGRect(x: m.x - 4, y: y, width: 8, height: 3)); c.fill(CGRect(x: m.x - 4, y: y + 9, width: 8, height: 3))
                c.setFillColor(SheepLayer.col("#c8965a")); c.fill(CGRect(x: m.x - 2, y: y - 4, width: 4, height: 20))
                c.setFillColor(SheepLayer.col("#f0c88c")); c.fill(CGRect(x: m.x - 2, y: y - 4, width: 1, height: 20))
                y += 26
            }
            // 跳ぶ向きの弧
            let d = Double(m.dir)
            c.setStrokeColor(C[3]); c.setLineWidth(1)
            for i in 0..<3 {
                let yy = 240 + (mt * 2 + Double(i) * 120).truncatingRemainder(dividingBy: 280)
                c.move(to: CGPoint(x: m.x - d * hw * 0.7, y: yy + 6))
                c.addQuadCurve(to: CGPoint(x: m.x + d * hw * 0.7, y: yy + 6), control: CGPoint(x: m.x, y: yy - 14))
                c.addLine(to: CGPoint(x: m.x + d * hw * 0.7 - d * 5, y: yy))
                c.move(to: CGPoint(x: m.x + d * hw * 0.7, y: yy + 6)); c.addLine(to: CGPoint(x: m.x + d * hw * 0.7 - d, y: yy - 2))
                c.strokePath()
            }
            let label = String(format: L("sheep.count"), m.n)
            let tw: Double = textWidth(label, size: 13) + 12
            let tx: Double = max(tw / 2 + 2, min(W - tw / 2 - 2, m.x)), ty = 306.0
            c.setFillColor(CGColor(srgbRed: 10 / 255, green: 8 / 255, blue: 28 / 255, alpha: 0.9)); c.fill(CGRect(x: tx - tw / 2, y: ty - 10, width: tw, height: 20))
            c.setFillColor(C[2]); c.fill(CGRect(x: tx - tw / 2, y: ty - 10, width: tw, height: 1)); c.fill(CGRect(x: tx - tw / 2, y: ty + 9, width: tw, height: 1))
            text(c, label, x: tx, y: ty, size: 13, color: .white, center: true)
            c.restoreGState()
        case .line:
            // 鷹・独楽の飛んでくる向き: 点線
            c.saveGState()
            c.setStrokeColor(blink ? SheepLayer.white : C[2]); c.setLineWidth(1); c.setLineDash(phase: 0, lengths: [3, 3])
            line(c, m.x, m.y, m.x2 + (m.x2 - m.x) * 3, m.y2 + (m.y2 - m.y) * 3)
            c.restoreGState()
        case .path:
            // 大玉の進む先: 点線と、当たる壁の所の玉の影
            let dx = m.x2 - m.x, dy = m.y2 - m.y, l = max(1, (dx * dx + dy * dy).squareRoot()), ux = dx / l, uy = dy / l
            c.saveGState()
            c.setStrokeColor(blink ? SheepLayer.white : C[2]); c.setLineWidth(2); c.setLineDash(phase: CGFloat(-mt * 2), lengths: [8, 6])
            line(c, m.x, m.y, m.x2, m.y2)
            c.setLineDash(phase: 0, lengths: [])
            c.setLineWidth(1); c.setStrokeColor(C[1])
            for s in [-1.0, 1.0] { line(c, m.x - uy * s * m.r, m.y + ux * s * m.r, m.x2 - uy * s * m.r, m.y2 + ux * s * m.r) }
            c.setStrokeColor(blink ? SheepLayer.white : C[3]); c.setLineWidth(2)
            c.strokeEllipse(in: CGRect(x: m.x2 - m.r, y: m.y2 - m.r, width: m.r * 2, height: m.r * 2))
            c.setFillColor(C[1]); c.setAlpha(0.18); c.fillEllipse(in: CGRect(x: m.x2 - m.r, y: m.y2 - m.r, width: m.r * 2, height: m.r * 2))
            c.restoreGState()
        case .fuji, .target, .crack, .wind:
            break
        }
    }

    /// おみくじ: 4本のくじ。表 → 伏せて入れ替え → 列を選ぶ → 引いたくじが大きく出る
    private func drawKuji(_ c: CGContext, _ q: SheepState.Kuji, sim: Simulation, C: [CGColor]) {
        let W = SheepLayer.Wd, H = SheepLayer.Hd, lw = W / 4, y0 = 250.0, blink = (T >> 2) % 2 == 1
        c.saveGState()
        if q.pick {
            // 自機がいる列が光る。上の白い線が、決まるまでの残り
            let lane = min(3, max(0, Int(sim.player.x / lw)))
            for i in 0..<4 {
                c.setFillColor(i == lane ? C[2] : SheepLayer.black); c.setAlpha(i == lane ? 0.16 + (blink ? 0.06 : 0) : 0.2)
                c.fill(CGRect(x: Double(i) * lw, y: 284, width: lw, height: H - 284))
            }
            c.setAlpha(0.7); c.setFillColor(C[2])
            for i in 1..<4 { c.fill(CGRect(x: Double(i) * lw - 1, y: 284, width: 1, height: H - 284)) }
            c.setAlpha(1); c.setFillColor(SheepLayer.white); c.fill(CGRect(x: 0, y: 282, width: W * (1 - q.pt), height: 3))
            c.setFillColor(C[2]); c.fill(CGRect(x: 0, y: 285, width: W * (1 - q.pt), height: 1))
        }
        let red = SheepLayer.col("#e83840")
        for (i, slip) in q.slips.enumerated() {
            let got = q.got == i, dimmed = q.got >= 0 && !got
            let x = slip.x.rounded(), y = (y0 - slip.arc * 22).rounded(), w = 34.0, h = 54.0
            c.setAlpha(dimmed ? 0.35 : 1)
            c.setFillColor(SheepLayer.col("#3c1420")); c.fill(CGRect(x: x - w / 2 - 2, y: y - h / 2 - 2, width: w + 4, height: h + 4))
            c.setFillColor(SheepLayer.col(q.open ? SheepLayer.PAPER[slip.f] : "#fffaf4")); c.fill(CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h))
            c.setFillColor(red); c.fill(CGRect(x: x - w / 2, y: y - h / 2, width: w, height: 4)); c.fill(CGRect(x: x - w / 2, y: y + h / 2 - 4, width: w, height: 4))
            if q.open {
                let tx = SheepLayer.FORTUNE[slip.f], ink = UIColor(cgColor: SheepLayer.col(SheepLayer.INK[slip.f]))
                let chars = Array(tx)
                if chars.count == 1 { text(c, tx, x: x, y: y + 1, size: 17, color: ink, center: true) }
                else { text(c, String(chars[0]), x: x, y: y - 9, size: 17, color: ink, center: true); text(c, String(chars[1]), x: x, y: y + 11, size: 17, color: ink, center: true) }
            } else {
                text(c, "?", x: x, y: y + 1, size: 20, color: UIColor(cgColor: red), center: true)
            }
        }
        c.setAlpha(1)
        if q.got >= 0 && q.got < q.slips.count {
            // 引いたくじ(大きく。下に、その言語での意味)
            let f = q.slips[q.got].f, u = min(1, Double(q.t) / 10), a = max(0, 1 - max(0, Double(q.t) - 60) / 20), bad = f >= 2
            if a > 0 {
                c.setAlpha(a)
                let fill = UIColor(cgColor: SheepLayer.col(bad ? "#1e1428" : f == 1 ? "#e83840" : "#ffc83c"))
                let edge = UIColor(cgColor: SheepLayer.col(bad ? "#ffffff" : "#3c1420"))
                text(c, SheepLayer.FORTUNE[f], x: 180, y: 372, size: CGFloat((30 + 26 * u).rounded()), color: fill, center: true, stroke: edge, strokeWidth: 6)
                let sub = L("sheep.fortune.\(f)")
                if sub != SheepLayer.FORTUNE[f] { text(c, sub, x: 180, y: 410, size: 14, color: .white, center: true, stroke: .black, strokeWidth: 5) }
                c.setAlpha(1)
            }
        }
        c.restoreGState()
    }

    /// のびた餅: のびるほど細くなり、切れると両端へ縮む
    private func drawMochi(_ c: CGContext, _ p: SheepState.Pair, lv: Int) {
        guard p.stage >= 0, p.len >= 1 else { return }
        let pal = SheepLayer.SW[lv].map(SheepLayer.col)
        let stub = p.stage == 2, fly = p.stage == 0
        let th = stub ? 7 : max(5, 12 - 7 * p.thin)
        func strand(_ ox: Double, _ oy: Double, _ ang: Double) {
            let x2 = ox + cos(ang) * p.len, y2 = oy + sin(ang) * p.len
            // のびる前は、たるんでいる
            let sag = stub ? 0 : (10 - 10 * p.thin) * (fly ? 0.3 : 1)
            let mx = (ox + x2) / 2, my = (oy + y2) / 2 + sag
            for (w, col) in [(th + 3, pal[2]), (th, pal[1]), (th - 3, pal[0])] {
                c.setStrokeColor(col); c.setLineWidth(max(1, w))
                c.move(to: CGPoint(x: ox, y: oy)); c.addQuadCurve(to: CGPoint(x: x2, y: y2), control: CGPoint(x: mx, y: my)); c.strokePath()
            }
        }
        c.saveGState()
        c.setLineCap(.round); c.setAlpha(fly ? 0.5 : 1)
        strand(p.ax, p.ay, p.a)
        if stub { strand(p.bx, p.by, p.a + .pi) }
        if !stub && p.thin > 0.75 && (T >> 1) % 2 == 1 {
            // 切れる直前: 真ん中が光る
            c.setStrokeColor(SheepLayer.white); c.setLineWidth(2)
            let mx = (p.ax + p.bx) / 2, my = (p.ay + p.by) / 2
            c.strokeEllipse(in: CGRect(x: mx - 9, y: my - 9, width: 18, height: 18))
        }
        c.restoreGState()
    }

    // MARK: 弾

    /// 弾の色(BulletArtData の、姿ごとの色)
    private func pal(_ k: BulletLook.Kind, _ lv: Int) -> [Character: String] {
        let p = BulletArtData.palettes[k.rawValue]
        return p[min(lv, p.count - 1)]
    }

    /// ふちをぼかさない(ドット絵にそろえる)
    private func harden(_ x: CGContext, _ w: Int, _ h: Int) {
        guard let data = x.data?.assumingMemoryBound(to: UInt8.self) else { return }
        for i in 0..<(w * h) {
            let a = data[i * 4 + 3]
            if a >= 110 {
                if a < 255 { let f = 255.0 / Double(a); for k in 0..<3 { data[i * 4 + k] = UInt8(min(255, Double(data[i * 4 + k]) * f)) }; data[i * 4 + 3] = 255 }
            } else { data[i * 4] = 0; data[i * 4 + 1] = 0; data[i * 4 + 2] = 0; data[i * 4 + 3] = 0 }
        }
    }

    /// 大きさに合わせて、細かいドットで描いた羊王の弾(試射場の sspr)。v は、子羊の足の形・独楽の回っている向き
    private func sspr(_ type: BulletLook.Kind, _ lv: Int, _ r: Double, _ v: Int) -> CGImage? {
        let key = "\(type.rawValue):\(lv):\(r):\(v)"
        if let s = sprites[key] { return s }
        let P = pal(type, lv)
        func pc(_ ch: Character) -> CGColor { SheepLayer.col(P[ch] ?? "#ffffff") }
        let S = type == .lamb ? 40 : Int((r * (type == .taka ? 3.4 : 2.2)).rounded(.up)) * 2 + 6
        let m = Double(S) / 2
        guard let x = CGContext(data: nil, width: S, height: S, bitsPerComponent: 8, bytesPerRow: S * 4, space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        x.translateBy(x: 0, y: CGFloat(S)); x.scaleBy(x: 1, y: -1)
        func circ(_ cx: Double, _ cy: Double, _ rr: Double, _ col: CGColor) {
            let q = max(0.3, rr)
            x.setFillColor(col); x.fillEllipse(in: CGRect(x: cx - q, y: cy - q, width: q * 2, height: q * 2))
        }
        func ell(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, _ col: CGColor, _ rot: Double = 0) {
            x.saveGState(); x.translateBy(x: cx, y: cy); if rot != 0 { x.rotate(by: rot) }
            x.setFillColor(col); x.fillEllipse(in: CGRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2)); x.restoreGState()
        }
        func tri(_ pts: [(Double, Double)], _ col: CGColor) {
            x.setFillColor(col)
            x.addLines(between: pts.map { CGPoint(x: m + $0.0 * r, y: m + $0.1 * r) }); x.closePath(); x.fillPath()
        }
        func rect(_ rx: Double, _ ry: Double, _ rw: Double, _ rh: Double, _ col: CGColor) { x.setFillColor(col); x.fill(CGRect(x: rx, y: ry, width: rw, height: rh)) }
        /// もこもこ(毛玉・雲の粒・金の毛)
        func puff(_ R: Double, _ n: Int, _ w: CGColor, _ s: CGColor, _ o: CGColor) {
            var pts: [(Double, Double, Double)] = []
            for i in 0..<n { let a = Double(i) * 2 * .pi / Double(n) + 0.4; pts.append((m + cos(a) * R * 0.52, m + sin(a) * R * 0.46, R * 0.56)) }
            pts.append((m, m, R * 0.7))
            for q in pts { circ(q.0, q.1, q.2 + 1.2, o) }
            for q in pts { circ(q.0, q.1, q.2, s) }
            for q in pts { circ(q.0 - R * 0.12, q.1 - R * 0.16, q.2 * 0.8, w) }
        }
        switch type {
        case .wool: puff(r * 1.25, 6, pc("W"), pc("S"), pc("o"))
        case .fluff: puff(r * 1.25, 4, pc("W"), pc("S"), pc("o"))
        case .fleece: puff(r * 1.25, 6, pc("L"), pc("Y"), pc("o"))
        case .lamb:
            // 子羊(右向き)のドット絵。v: 0・1 = 走る足、2 = 跳ぶ。+4 で黒い羊(跳ばない)
            let blk = v >= 4, f = v & 3
            let cols: [Character: CGColor] = blk
                ? ["o": SheepLayer.col("#ff5078"), "W": SheepLayer.col("#4a3c64"), "S": SheepLayer.col("#2a2040"), "K": SheepLayer.col("#f4e6f0"), "Y": SheepLayer.col("#ff3246")]
                : ["o": pc("o"), "W": pc("W"), "S": pc("S"), "K": pc("k"), "Y": pc("Y")]
            let body = ["....ooooooo.....", "..ooWWWWWWWoo.K.", ".oWWWWWWWWWWWoKK", "oWWWWWWWWWWWWKKK", "oWWWWWWWWWWWKKYK", "oWWWWWWWWWWWWKKK", "oSWWWWWWWWWWSoKK", ".oSSWWWWWWSSo...", "..ooSSSSSSoo...."]
            let legs = [["..K..K...K..K...", ".K..K.....K..K.."], ["...K.K...K.K....", "....KK...KK....."], [".KK..........KK.", "K..............K"]][min(f, 2)]
            let ox = (m - 16).rounded(), oy = (m - 11).rounded()
            for (j, row) in (body + legs).enumerated() {
                for (i, ch) in row.enumerated() {
                    guard let col = cols[ch] else { continue }
                    rect(ox + Double(i) * 2, oy + Double(j) * 2, 2, 2, col)
                }
            }
        case .nmare:
            // 悪夢: おばけの形(上は丸く、下はぎざぎざ)に、光る目
            for (s, col) in [(1.3, pc("k")), (1.1, pc("P"))] {
                x.setFillColor(col)
                x.addArc(center: CGPoint(x: m, y: m - r * 0.2), radius: r * s, startAngle: .pi, endAngle: 0, clockwise: false)
                for i in 0...6 { x.addLine(to: CGPoint(x: m + r * s - Double(i) * r * s / 3, y: m + r * (i % 2 == 1 ? 0.7 : 1.3) * s)) }
                x.closePath(); x.fillPath()
            }
            rect((m - r * 0.55).rounded(), (m - r * 0.3).rounded(), 3, 2, pc("R")); rect((m + r * 0.25).rounded(), (m - r * 0.3).rounded(), 3, 2, pc("R"))
        case .day:
            // 日(昼の弾): とげのある丸
            x.setFillColor(pc("Y"))
            for i in 0..<8 {
                let a = Double(i) * .pi / 4, l = r * (i % 2 == 1 ? 1.5 : 1.9)
                x.addLines(between: [CGPoint(x: m + cos(a) * l, y: m + sin(a) * l), CGPoint(x: m + cos(a + 0.4) * r * 0.9, y: m + sin(a + 0.4) * r * 0.9), CGPoint(x: m + cos(a - 0.4) * r * 0.9, y: m + sin(a - 0.4) * r * 0.9)])
                x.closePath(); x.fillPath()
            }
            circ(m, m, r * 1.05, pc("Y")); circ(m, m, r * 0.72, pc("W"))
        case .night:
            // 月(夜の弾): 三日月
            circ(m, m, r * 1.35, pc("N")); circ(m, m, r * 1.1, pc("n"))
            x.setBlendMode(.clear); circ(m + r * 0.62, m - r * 0.3, r * 1.05, SheepLayer.black); x.setBlendMode(.normal)
            rect((m + r * 0.7).rounded(), (m - r * 0.2).rounded(), 2, 2, pc("n"))
        case .taka:
            // 鷹(上向き)。翼をたたんで急降下
            tri([(0, -2.6), (0.9, -0.6), (2.5, 1.6), (0.9, 0.9), (0.5, 2.6), (0, 1.6), (-0.5, 2.6), (-0.9, 0.9), (-2.5, 1.6), (-0.9, -0.6)], pc("k"))
            tri([(0, -2.2), (0.7, -0.5), (2.0, 1.2), (0.7, 0.6), (0, 1.2), (-0.7, 0.6), (-2.0, 1.2), (-0.7, -0.5)], pc("B"))
            tri([(0, -2.2), (0.5, -1.0), (0, -0.2), (-0.5, -1.0)], pc("W")); tri([(0, -2.6), (0.22, -2.0), (-0.22, -2.0)], pc("Y"))
            tri([(0.9, 0.2), (2.0, 1.2), (1.0, 0.7)], pc("W")); tri([(-0.9, 0.2), (-2.0, 1.2), (-1.0, 0.7)], pc("W"))
        case .nasu:
            ell(m + r * 0.1, m + r * 0.25, r * 1.0, r * 1.3, pc("P"), 0.5); ell(m - r * 0.1, m + r * 0.1, r * 0.3, r * 0.6, pc("p"), 0.5)
            ell(m - r * 0.55, m - r * 0.85, r * 0.6, r * 0.38, pc("G"), 0.5)
            rect((m - r * 1.0).rounded(), (m - r * 1.5).rounded(), 3, (r * 0.6).rounded(), pc("G"))
        case .kuji:
            rect(m - r * 1.0, m - r * 2.2, r * 2.0, r * 4.4, pc("o")); rect(m - r * 0.7, m - r * 1.9, r * 1.4, r * 3.8, pc("W"))
            rect(m - 1, m - r * 1.4, 2, r * 0.9, pc("R")); rect(m - 1, m - r * 0.1, 2, r * 0.6, pc("R")); rect(m - 1, m + r * 0.9, 2, r * 0.7, pc("R"))
        case .koban:
            ell(m, m, r * 0.95, r * 1.35, pc("k")); ell(m, m, r * 0.75, r * 1.15, pc("Y")); ell(m - r * 0.15, m - r * 0.2, r * 0.4, r * 0.75, pc("L"))
            for dy in [-0.5, 0.0, 0.5] { rect((m - r * 0.35).rounded(), (m + dy * r).rounded(), (r * 0.7).rounded(), 1, pc("k")) }
        case .mochi:
            ell(m, m, r * 1.2 + 1.2, r * 1.0 + 1.2, pc("o")); ell(m, m, r * 1.2, r * 1.0, pc("S")); ell(m - r * 0.12, m - r * 0.14, r * 1.0, r * 0.8, pc("W"))
        case .koma:
            // 独楽(真上から)。v = 回っている向き(0〜7)
            let turn = Double(v) * 2 * .pi / 24
            func wedge(_ rr: Double, _ a: Double, _ w: Double, _ col: CGColor) {
                x.setFillColor(col); x.move(to: CGPoint(x: m, y: m))
                x.addArc(center: CGPoint(x: m, y: m), radius: rr, startAngle: a, endAngle: a + w, clockwise: false)
                x.closePath(); x.fillPath()
            }
            circ(m, m, r * 1.12, pc("o")); circ(m, m, r, pc("R")); circ(m, m, r * 0.74, pc("W")); circ(m, m, r * 0.52, pc("B")); circ(m, m, r * 0.2, pc("Y"))
            for i in 0..<3 { wedge(r, Double(i) * 2 * .pi / 3 + turn, 0.5, pc("W")) }
            circ(m, m, r * 0.52, pc("B"))
            for i in 0..<3 { wedge(r * 0.52, Double(i) * 2 * .pi / 3 + turn + 1, 0.6, pc("Y")) }
            circ(m, m, r * 0.2, pc("Y")); circ(m - r * 0.05, m - r * 0.05, r * 0.09, SheepLayer.white)
        case .kospark:
            for (a, l) in [(0.0, 2.0), (Double.pi / 2, 2.0), (Double.pi / 4, 1.1), (3 * Double.pi / 4, 1.1)] {
                x.saveGState(); x.translateBy(x: m, y: m); x.rotate(by: a)
                x.setFillColor(pc("Y")); x.fill(CGRect(x: -r * l, y: -1, width: r * l * 2, height: 2)); x.restoreGState()
            }
            circ(m, m, r * 0.7, pc("W"))
        default: break
        }
        harden(x, S, S)
        let img = x.makeImage()
        sprites[key] = img
        return img
    }

    private func drawBullets(_ c: CGContext, _ sim: Simulation, lv: Int) {
        let q = sim.dragon.sheep, still = q.dreaming && dreamRate(sim) < 0.15
        c.interpolationQuality = .none
        for b in sim.bullets where (b.isDragon || b.isSheep) && !b.isHiddenBody {
            guard let k = BulletLook.kind(of: b.look), k.rawValue >= BulletLook.Kind.lamb.rawValue else { continue }
            let t = b.age * 60, ti = Int(t), r = (b.radius * 2).rounded() / 2
            var v = 0, yo = 0.0, sc = 1.0, al = 1.0, rot = 0.0, flipX = false
            switch k {
            case .lamb:
                let air = b.lambAir, black = b.u2 == 1
                v = (air > 0 ? 2 : (ti >> 3) & 1) + (black ? 4 : 0); yo = -air * 18; sc = 1 + air * 0.25; flipX = b.vx < 0
                if air > 0 {
                    c.setFillColor(CGColor(gray: 0, alpha: 0.4))
                    let rx = 12 * (1 - air * 0.4)
                    c.fillEllipse(in: CGRect(x: b.x - rx, y: b.y + 11 - 3.5, width: rx * 2, height: 7))
                }
            case .koma:
                v = (ti >> 1) % 8
                let ki = Int(b.u0)
                if ki >= 0 && ki < q.tops.count && q.tops[ki].life >= 0 {
                    // 回転が落ちて、倒れて消える
                    let u = Double(46 - q.tops[ki].life) / 46
                    al = 1 - u; rot = u * 1.2; sc = 1 - u * 0.3
                }
            case .nasu: rot = t * 0.12 * (b.vx < 0 ? -1 : 1)
            case .mochi: sc = 1 + 0.08 * sin(t * 0.3)
            case .nmare: yo = sin(t * 0.2) * 2
            case .day: rot = t * 0.03
            case .taka, .kuji:
                if b.vx != 0 || b.vy != 0 { rot = atan2(b.vy, b.vx) + .pi / 2 }
            default: break
            }
            if b.script == Bullet.sheepPolScript && Int(b.u0) != q.phase {
                // いま当たらない色は薄い。入れ替わる直前は点滅して知らせる
                al = q.flipIn > 0 && q.flipIn < 46 ? ((q.flipIn >> 2) % 2 == 1 ? 0.75 : 0.3) : 0.26
            }
            if b.script == Bullet.sheepDreamScript && still { al *= 0.82 }
            guard let s = sspr(k, lv, r, v) else { continue }
            let w = Double(s.width) * sc, h = Double(s.height) * sc
            c.saveGState(); c.setAlpha(al)
            c.translateBy(x: b.x.rounded(), y: (b.y + yo).rounded())
            if rot != 0 { c.rotate(by: rot) }
            if flipX { c.scaleBy(x: -1, y: 1) }
            drawImage(c, s, CGRect(x: -w / 2, y: -h / 2, width: w, height: h))
            c.restoreGState()
            if k == .lamb && b.u2 == 1 && (ti >> 3) % 2 == 1 {
                // 黒い羊は跳ばない(「!」の印)
                c.setFillColor(SheepLayer.col("#ff3246"))
                c.fill(CGRect(x: b.x.rounded() - 1, y: b.y.rounded() - 15, width: 3, height: 5)); c.fill(CGRect(x: b.x.rounded() - 1, y: b.y.rounded() - 8, width: 3, height: 2))
            }
        }
    }

    /// ひつじ雲(弾の上に描いて、弾をかくす。自機は雲の上に出る)
    private func drawClouds(_ c: CGContext, _ sim: Simulation, lv: Int) {
        let pal = SheepLayer.SW[lv].map(SheepLayer.col)
        for cl in sim.dragon.sheep.clouds {
            let key = "\(Int(cl.seed * 1000)):\(lv):\(Int(cl.w))"
            var img = cloudSprites[key]
            if img == nil {
                let cw = Int(cl.w) + 40, ch = Int(cl.h) + 40
                guard let x = CGContext(data: nil, width: cw, height: ch, bitsPerComponent: 8, bytesPerRow: cw * 4, space: CGColorSpaceCreateDeviceRGB(),
                                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { continue }
                x.translateBy(x: 0, y: CGFloat(ch)); x.scaleBy(x: 1, y: -1)
                var pts: [(Double, Double, Double)] = []
                let n = 11
                for i in 0..<n {
                    let u = Double(i) / Double(n - 1)
                    let px: Double = 20 + cl.w * (0.12 + 0.76 * u)
                    let py: Double = 20 + cl.h * (0.5 + 0.16 * sin(u * 9 + cl.seed))
                    let pr: Double = cl.h * (0.3 + 0.2 * sin(Double.pi * u) + 0.08 * SheepLayer.hs(Double(i), cl.seed))
                    pts.append((px, py, pr))
                }
                for i in 0..<6 {
                    let di = Double(i)
                    let pr: Double = cl.h * (0.2 + 0.1 * SheepLayer.hs(di, cl.seed + 3))
                    pts.append((20 + cl.w * (0.25 + 0.1 * di), 20 + cl.h * 0.28, pr))
                }
                func circ(_ q: (Double, Double, Double), _ dr: Double, _ dx: Double, _ dy: Double, _ col: CGColor) {
                    let rr = max(1, q.2 + dr)
                    x.setFillColor(col); x.fillEllipse(in: CGRect(x: q.0 + dx - rr, y: q.1 + dy - rr, width: rr * 2, height: rr * 2))
                }
                for q in pts { circ(q, 2, 0, 0, pal[2]) }
                for q in pts { circ(q, 0, 0, 0, pal[1]) }
                for q in pts { circ(q, -q.2 * 0.22, -3, -q.2 * 0.2, pal[0]) }
                harden(x, cw, ch)
                img = x.makeImage()
                cloudSprites[key] = img
            }
            guard let s = img else { continue }
            c.setAlpha(cl.a)
            let w = Double(s.width), h = Double(s.height)
            drawImage(c, s, CGRect(x: (cl.x - w / 2).rounded(), y: (cl.y - h / 2 + sin(Double(T) * 0.03 + cl.seed) * 3).rounded(), width: w, height: h))
        }
        c.setAlpha(1)
    }

    // MARK: 光の輪・火花

    private func drawFlashes(_ c: CGContext, C: [CGColor]) {
        for f in flashes {
            let u = Double(f.t) / Double(f.life)
            for k0 in [0.0, 0.2, 0.4] {
                let v = (u - k0) / (1 - k0)
                if v <= 0 { continue }
                c.setStrokeColor(k0 > 0 ? C[2] : SheepLayer.white); c.setLineWidth(6 * (1 - v) + 1); c.setAlpha(1 - v)
                let rr = f.r * (0.1 + 1.2 * (1 - (1 - v) * (1 - v)))
                c.strokeEllipse(in: CGRect(x: f.x - rr, y: f.y - rr, width: rr * 2, height: rr * 2))
            }
            c.setAlpha(1)
        }
    }

    private func drawParticles(_ c: CGContext, C: [CGColor]) {
        for q in fx {
            let u = q.t / q.life
            let col = q.k == 1 ? ((Int(q.t) >> 2) % 2 == 1 ? C[2] : C[1]) : (u < 0.25 ? SheepLayer.white : u < 0.5 ? C[3] : u < 0.75 ? C[2] : C[1])
            let s = max(1, (q.s * (1 - u * 0.6)).rounded())
            if q.k == 0 && s >= 2 {
                c.setStrokeColor(col); c.setLineWidth(max(1, s - 1))
                line(c, q.x, q.y, q.x - q.vx * 1.6, q.y - q.vy * 1.6)
            } else {
                c.setFillColor(col); c.fill(CGRect(x: (q.x - s / 2).rounded(), y: (q.y - s / 2).rounded(), width: s, height: s))
            }
        }
    }

    // MARK: いちばん上

    /// 夢の時間・昼夜の知らせ
    private func drawHud(_ c: CGContext, _ sim: Simulation, C: [CGColor]) {
        let W = SheepLayer.Wd, H = SheepLayer.Hd, q = sim.dragon.sheep
        let panel = CGColor(srgbRed: 10 / 255, green: 8 / 255, blue: 28 / 255, alpha: 0.85)
        if q.dreaming {
            let still = dreamRate(sim) < 0.15
            let edge = CGColor(srgbRed: 60 / 255, green: 40 / 255, blue: 140 / 255, alpha: still ? 0.6 : 0.3)
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [edge.copy(alpha: 0)!, edge] as CFArray, locations: [0, 1]) {
                c.drawRadialGradient(g, startCenter: CGPoint(x: W / 2, y: H / 2), startRadius: 170, endCenter: CGPoint(x: W / 2, y: H / 2), endRadius: 400, options: [.drawsAfterEndLocation])
            }
            let label = L(still ? "sheep.hud.dream.still" : "sheep.hud.dream.move")
            let tw = textWidth(label, size: 12) + 14
            c.setFillColor(panel); c.fill(CGRect(x: 8, y: 204, width: tw, height: 20))
            text(c, label, x: 15, y: 214, size: 12, color: still ? UIColor(cgColor: C[2]) : .white)
        }
        if q.flipIn > 0 {
            let warn = q.flipIn < 46, blink = (q.flipIn >> 2) % 2 == 1, day = q.phase == 0
            let sun = SheepLayer.col("#ffc83c"), moon = SheepLayer.col("#96aaff")
            let label = L(day ? "sheep.hud.day" : "sheep.hud.night")
            let tw = textWidth(label, size: 12) + 14
            c.setFillColor(panel); c.fill(CGRect(x: 8, y: 204, width: tw, height: 20))
            text(c, label, x: 15, y: 214, size: 12, color: UIColor(cgColor: day ? sun : moon))
            // 入れ替わるまでの残り
            c.setFillColor(SheepLayer.col("#2a2342")); c.fill(CGRect(x: 8, y: 227, width: 110, height: 5))
            c.setFillColor(warn && blink ? SheepLayer.white : day ? sun : moon); c.fill(CGRect(x: 8, y: 227, width: 110 * min(1, Double(q.flipIn) / 150), height: 5))
            if warn {
                // 入れ替わる直前: 次の時間の色で、画面のふちが点滅する
                c.setStrokeColor(day ? moon : sun); c.setLineWidth(4); c.setAlpha(blink ? 0.9 : 0.3)
                c.stroke(CGRect(x: 2, y: 2, width: W - 4, height: H - 4)); c.setAlpha(1)
            }
        }
    }

    private func drawOverlay(_ c: CGContext, _ sim: Simulation, C: [CGColor]) {
        let W = SheepLayer.Wd, H = SheepLayer.Hd
        // 被弾の瞬間は、画面のふちが赤く光る
        if sim.dragon.inv > 28 {
            let a = min(0.5, Double(sim.dragon.inv - 28) / 24)
            let red0 = CGColor(srgbRed: 1, green: 40 / 255, blue: 40 / 255, alpha: 0), red1 = CGColor(srgbRed: 1, green: 40 / 255, blue: 40 / 255, alpha: a)
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [red0, red1] as CFArray, locations: [0, 1]) {
                c.drawRadialGradient(g, startCenter: CGPoint(x: W / 2, y: H / 2), startRadius: 150, endCenter: CGPoint(x: W / 2, y: H / 2), endRadius: 380, options: [.drawsAfterEndLocation])
            }
        }
        if formCutT >= 0 { drawCutIn(c, Double(formCutT), 64, C: C) }
        if heat > 0 { heat -= 1; c.setFillColor(CGColor(gray: 1, alpha: Double(heat) / 40)); c.fill(CGRect(x: 0, y: 0, width: W, height: H)) }
    }

    /// カットイン: 画面を横切る帯に、羊王の顔のアップと姿の名前(姿が変わった瞬間だけ)
    private func drawCutIn(_ c: CGContext, _ t: Double, _ len: Double, C: [CGColor]) {
        let W = SheepLayer.Wd, e = min(1, t / 6, (len - t) / 8), h = 88 * e, cyM = 318.0, y0 = cyM - h / 2
        c.saveGState(); c.clip(to: CGRect(x: 0, y: y0, width: W, height: h))
        c.setFillColor(CGColor(srgbRed: 6 / 255, green: 3 / 255, blue: 10 / 255, alpha: 0.86)); c.fill(CGRect(x: 0, y: y0, width: W, height: h))
        c.setFillColor(C[0]); c.setAlpha(0.55); c.fill(CGRect(x: 0, y: y0, width: W, height: h)); c.setAlpha(1)
        for i in 0..<18 {
            let di = Double(i), yy = y0 + SheepLayer.hs(di, 1) * h, l = 40 + SheepLayer.hs(di, 2) * 120
            let x = W - (t * (14 + SheepLayer.hs(di, 3) * 16) + SheepLayer.hs(di, 4) * 500).truncatingRemainder(dividingBy: W + 200)
            c.setFillColor(i % 3 != 0 ? C[1] : C[3]); c.setAlpha(0.5); c.fill(CGRect(x: x, y: floor(yy), width: l, height: 1))
        }
        c.setAlpha(1)
        if let face = DragonArt.face(form: formCut, who: .sheep) {
            c.interpolationQuality = .none
            drawImage(c, face, CGRect(x: W - 186 + (1 - e) * 140 - t * 0.3, y: cyM - 44, width: 176, height: 88))
        }
        c.restoreGState()
        c.setFillColor(SheepLayer.white); c.fill(CGRect(x: 0, y: y0 - 2, width: W, height: 2)); c.fill(CGRect(x: 0, y: y0 + h, width: W, height: 2))
        c.setFillColor(C[2]); c.fill(CGRect(x: 0, y: y0 - 4, width: W, height: 1)); c.fill(CGRect(x: 0, y: y0 + h + 3, width: W, height: 1))
        guard e > 0.6 else { return }
        let small = formPhase > 1 ? String(format: L("dragon.cutin.awaken"), formPhase) : L("dragon.cutin.normal")
        let big = formCut > 0 ? L("sheep.form.\(formCut)") : L("enemy.boss.15")
        let x = 14 - (1 - e) * 80 + t * 0.25
        UIGraphicsPushContext(c)
        let sf = UIFont(name: "AvenirNext-Heavy", size: 13) ?? .boldSystemFont(ofSize: 13)
        (small as NSString).draw(at: CGPoint(x: x, y: cyM - 24 - 9), withAttributes: [.font: sf, .foregroundColor: UIColor(cgColor: C[2])])
        let bf = UIFont(name: "AvenirNext-Heavy", size: 26) ?? .boldSystemFont(ofSize: 26)
        (big as NSString).draw(at: CGPoint(x: x, y: cyM + 8 - 17), withAttributes: [.font: bf, .foregroundColor: UIColor.white, .strokeColor: UIColor.black, .strokeWidth: -6])
        UIGraphicsPopContext()
    }

    /// 画面のゆれ(大きな攻撃の瞬間)と、寄り(姿が変わる瞬間)。カメラに入れる
    func cameraOffset() -> (dx: CGFloat, dy: CGFloat, zoom: CGFloat) {
        let sk = shake > 0.6 ? shake : 0
        return (CGFloat(((rand() - 0.5) * sk).rounded()), CGFloat(((rand() - 0.5) * sk).rounded()), CGFloat(1 + punch * 0.04))
    }
}
