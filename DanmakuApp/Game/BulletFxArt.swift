import DanmakuCore
import SpriteKit
import SwiftUI

/// 弾の演出(1.7.0。DanmakuCore の BulletFx)の絵。当たり判定には関わらない。弾の本体がいちばん目立つよう、光と尾は弾の下に、薄く描く
@MainActor enum BulletFxArt {
    /// やわらかい光の玉(白。色は塗り替えて使う)
    static let glowImage: UIImage = image(CGSize(width: 48, height: 48)) { c, r in
        let colors = [UIColor.white.withAlphaComponent(0.95).cgColor, UIColor.white.withAlphaComponent(0.35).cgColor, UIColor.white.withAlphaComponent(0).cgColor] as CFArray
        guard let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.4, 1]) else { return }
        c.drawRadialGradient(g, startCenter: CGPoint(x: r.midX, y: r.midY), startRadius: 0, endCenter: CGPoint(x: r.midX, y: r.midY), endRadius: r.width / 2, options: [])
    }
    /// 尾(右の端が弾。左へ細く薄くなる)
    static let tailImage: UIImage = image(CGSize(width: 64, height: 16)) { c, r in
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0, y: r.midY)); p.addLine(to: CGPoint(x: r.maxX - 8, y: 1))
        p.addArc(center: CGPoint(x: r.maxX - 8, y: r.midY), radius: 7, startAngle: -.pi / 2, endAngle: .pi / 2, clockwise: false)
        p.closeSubpath()
        c.addPath(p); c.clip()
        let colors = [UIColor.white.withAlphaComponent(0).cgColor, UIColor.white.withAlphaComponent(0.85).cgColor] as CFArray
        guard let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) else { return }
        c.drawLinearGradient(g, start: .zero, end: CGPoint(x: r.maxX, y: 0), options: [])
    }
    /// 出現の輪
    static let ringImage: UIImage = image(CGSize(width: 48, height: 48)) { c, r in
        c.setStrokeColor(UIColor.white.cgColor); c.setLineWidth(3); c.strokeEllipse(in: r.insetBy(dx: 3, dy: 3))
    }
    static let glow = SKTexture(image: glowImage)
    static let tail = SKTexture(image: tailImage)
    static let ring = SKTexture(image: ringImage)

    private static func image(_ size: CGSize, _ draw: (CGContext, CGRect) -> Void) -> UIImage {
        let f = UIGraphicsImageRendererFormat(); f.scale = 2; f.opaque = false
        return UIGraphicsImageRenderer(size: size, format: f).image { draw($0.cgContext, CGRect(origin: .zero, size: size)) }
    }

    /// 色の変化: もとの色から、色相を2.4秒で1周させる。白・黒っぽい色は、あざやかな色から始める
    static func hue(_ base: UIColor, age: Double) -> UIColor {
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        base.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        let k = (Double(h) + age / 2.4).truncatingRemainder(dividingBy: 1)
        return UIColor(hue: CGFloat(k), saturation: max(0.55, s), brightness: max(0.9, b), alpha: 1)
    }
    /// 回る角度(ラジアン)。1.1秒で1回転。左へ飛ぶ弾は反対まわり
    static func spin(_ b: Bullet) -> CGFloat {
        CGFloat(b.fxAge * 2 * Double.pi / 1.1) * (b.fxVX < 0 ? -1 : 1)
    }
}

/// ゲーム画面の、弾の演出の層(光・尾・出現の輪)。絵は使い回す
@MainActor final class BulletFxLayer {
    private let root = SKNode()
    private var glows: [SKSpriteNode] = [], tails: [SKSpriteNode] = [], rings: [SKSpriteNode] = []
    private var usedGlow = 0, usedTail = 0, usedRing = 0

    init(parent: SKNode) { root.zPosition = 3.2; parent.addChild(root) }   // 弾(4)と自機(3)の間

    func begin() { usedGlow = 0; usedTail = 0; usedRing = 0 }

    private func take(_ pool: inout [SKSpriteNode], _ used: inout Int, _ texture: SKTexture) -> SKSpriteNode {
        if used >= pool.count {
            let n = SKSpriteNode(texture: texture)
            n.blendMode = .add; n.colorBlendFactor = 1
            root.addChild(n); pool.append(n)
        }
        let n = pool[used]; used += 1
        if n.isHidden { n.isHidden = false }
        return n
    }

    /// 弾 b の演出を描く。at は画面の位置、size は弾の絵の大きさ、total は画面の弾の数(多いと尾を短くする)
    func draw(_ b: Bullet, at p: CGPoint, size: CGFloat, color: UIColor, total: Int, time: Double, index: Int) {
        let fx = BulletFx(rawValue: Int(b.fx))
        let secs = fx.tailSeconds(bullets: total)
        let speed = (b.fxVX * b.fxVX + b.fxVY * b.fxVY).squareRoot()
        if secs > 0, speed > 8 {
            let n = take(&tails, &usedTail, BulletFxArt.tail)
            // 生まれてすぐは、まだ飛んでいないぶんの尾を伸ばさない
            n.size = CGSize(width: size / 2 + CGFloat(speed * min(secs, b.fxAge)), height: size * 0.95)
            n.anchorPoint = CGPoint(x: 1, y: 0.5)
            n.position = p
            n.zRotation = -CGFloat(atan2(b.fxVY, b.fxVX))
            n.color = color; n.alpha = 0.6
        }
        let level = fx.pulseLevel(time: b.fxAge, index: b.color)
        if level > 0 {
            let n = take(&glows, &usedGlow, BulletFxArt.glow)
            let d = size * CGFloat(2 + 0.9 * level)
            n.size = CGSize(width: d, height: d); n.position = p
            n.color = color; n.alpha = CGFloat(0.2 + 0.55 * level)
        }
        if fx.contains(.birth), b.fxAge < 0.28 {
            let n = take(&rings, &usedRing, BulletFxArt.ring)
            let u = CGFloat(b.fxAge / 0.28), d = size * (0.8 + 2.2 * u)
            n.size = CGSize(width: d, height: d); n.position = p
            n.color = color; n.alpha = 0.8 * (1 - u)
        }
    }

    func end() {
        for i in usedGlow..<glows.count where !glows[i].isHidden { glows[i].isHidden = true }
        for i in usedTail..<tails.count where !tails[i].isHidden { tails[i].isHidden = true }
        for i in usedRing..<rings.count where !rings[i].isHidden { rings[i].isHidden = true }
    }
}

extension GraphicsContext {
    /// エディタの見本・一覧の小さな見本の、弾の演出(弾の下に描く光・尾・輪)
    @MainActor func drawBulletFx(_ b: Bullet, color: UIColor, size: CGFloat, scale s: CGFloat, total: Int) {
        let fx = BulletFx(rawValue: Int(b.fx))
        let c = CGPoint(x: b.x * s, y: b.y * s)
        func tinted(_ img: UIImage, _ alpha: Double, _ rect: CGRect, rotate: Double = 0) {
            var g = self
            g.blendMode = .plusLighter
            g.opacity = alpha
            g.translateBy(x: c.x, y: c.y)
            g.rotate(by: .radians(rotate))
            g.addFilter(.colorMultiply(Color(color)))
            g.draw(Image(uiImage: img), in: rect)
        }
        let secs = fx.tailSeconds(bullets: total)
        let speed = (b.fxVX * b.fxVX + b.fxVY * b.fxVY).squareRoot()
        if secs > 0, speed > 8 {
            let w = size / 2 + CGFloat(speed * min(secs, b.fxAge)) * s, h = size * 0.95
            tinted(BulletFxArt.tailImage, 0.6, CGRect(x: -w, y: -h / 2, width: w, height: h), rotate: atan2(b.fxVY, b.fxVX))
        }
        let level = fx.pulseLevel(time: b.fxAge, index: b.color)
        if level > 0 {
            let d = size * CGFloat(2 + 0.9 * level)
            tinted(BulletFxArt.glowImage, 0.2 + 0.55 * level, CGRect(x: -d / 2, y: -d / 2, width: d, height: d))
        }
        if fx.contains(.birth), b.fxAge < 0.28 {
            let u = CGFloat(b.fxAge / 0.28), d = size * (0.8 + 2.2 * u)
            tinted(BulletFxArt.ringImage, Double(0.8 * (1 - u)), CGRect(x: -d / 2, y: -d / 2, width: d, height: d))
        }
    }
}
