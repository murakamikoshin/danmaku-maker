import SpriteKit
import UIKit
import DanmakuCore

/// 専用の絵を持つボス(ドット絵)の、待機アニメ。横に8コマ並んだ画像を切り分けて使う。
/// 見た目だけで、計算には関わらない(位置と当たり判定は DanmakuCore.BossCharacter)。拡大は必ず最近傍補間
enum BossSprites {
    struct Art {
        /// 待機の8コマ
        let frames: [SKTexture]
        /// 弾が当たったときの白い姿(同じ形)
        let flashFrames: [SKTexture]
        /// 1コマ目の絵(エディタの選択肢・プレビュー用)
        let still: UIImage
        /// 画面に出す大きさ(元の絵の2倍)
        let size: CGSize
        /// 構え・技中・硬直の絵(あるものだけ)。通常の姿と覚醒した姿で別。flash は、弾が当たったときの白い姿
        var actions: [Action: (frames: [SKTexture], flash: [SKTexture])] = [:]
        /// 待機の 1 コマの長さ(秒)。竜王だけ短い(25 コマ/秒)
        var frameDuration = BossSprites.frameDuration
        /// 構え・硬直の 1 コマの長さ(秒)と、技中(ループ)の 1 コマの長さ(秒)。コマ数の多いボス(ノエル)だけ短い
        var actionFrameDuration = BossSprites.actionFrameDuration
        var attackFrameDuration = 0.1
        func frameIndex(at t: Double) -> Int { Int(max(0, t) / frameDuration) % max(1, frames.count) }
    }

    /// 技の前後の動き: 構え → 技中(ループ)→ 硬直 → 待機。見た目だけ
    enum Action: String, CaseIterable { case windup, attack, recover }

    /// 構え(4コマ)と硬直(2コマ)の1コマの長さ(秒)。README の再生の目安(0.12秒)
    static let actionFrameDuration = 0.12

    /// 元の絵を、画面で何倍に拡大するか
    static let scale: CGFloat = 2
    /// 1コマの長さ(秒)。60fps で7フレームごと
    static let frameDuration = 7.0 / 60.0
    static let frameCount = 8

    private static var cache: [String: Art] = [:]

    /// 通常の姿と、覚醒した姿の絵。覚醒の絵がないボスは awakened が nil
    static func art(_ c: BossCharacter, awakened: Bool) -> Art? {
        if let who = c.giantArt { return dragonArt(form: awakened ? 1 : 0, who: who) }
        let name = awakened ? c.awakenedSheet : c.sheet
        guard let name else { return nil }
        if let a = cache[name] { return a }
        guard let url = Bundle.main.url(forResource: name, withExtension: "png"),
              let image = UIImage(contentsOfFile: url.path), let cg = image.cgImage else { return nil }
        let frameCount = c.idleFrameCount
        let fw = cg.width / frameCount, fh = cg.height
        var frames: [SKTexture] = [], flashes: [SKTexture] = []
        var first: UIImage?
        for i in 0..<frameCount {
            guard let part = cg.cropping(to: CGRect(x: i * fw, y: 0, width: fw, height: fh)) else { return nil }
            let ui = UIImage(cgImage: part, scale: 1, orientation: .up)
            if first == nil { first = ui }
            frames.append(texture(ui))
            flashes.append(texture(whiteSilhouette(of: ui)))
        }
        var art = Art(frames: frames, flashFrames: flashes, still: first!, size: CGSize(width: CGFloat(fw) * scale, height: CGFloat(fh) * scale))
        if let d = c.smoothFrameDuration { art.frameDuration = d; art.actionFrameDuration = d; art.attackFrameDuration = d }
        // 構え・技中・硬直の絵(<ボス>_<状態>[_awakened]_sheet.png。1コマの幅は待機と同じ)
        let base = name.replacingOccurrences(of: "_awakened_idle_sheet", with: "").replacingOccurrences(of: "_idle_sheet", with: "")
        for action in Action.allCases {
            let file = "\(base)_\(action.rawValue)" + (awakened ? "_awakened" : "") + "_sheet"
            guard let u = Bundle.main.url(forResource: file, withExtension: "png"), let img = UIImage(contentsOfFile: u.path), let c = img.cgImage else { continue }
            let n = c.width / fw
            var fs: [SKTexture] = [], fl: [SKTexture] = []
            for i in 0..<n {
                guard let part = c.cropping(to: CGRect(x: i * fw, y: 0, width: fw, height: c.height)) else { continue }
                let ui = UIImage(cgImage: part, scale: 1, orientation: .up)
                fs.append(texture(ui)); fl.append(texture(whiteSilhouette(of: ui)))
            }
            if n > 0 && fs.count == n { art.actions[action] = (fs, fl) }
        }
        cache[name] = art
        return art
    }

    /// ショップの見本用の、軽い待機の絵(8コマ)。構え・技中・白い影などは作らない(ショップの一覧で全ボスぶんを一度に読み込んでも重くならないように)。
    /// 絵の読み込みは最初の1回だけで、以降は取り出すだけ
    struct ShopArt {
        let frames: [CGImage]; let size: CGSize
        /// 1 コマの長さ(秒)。竜王だけ短い
        var frameDuration = BossSprites.frameDuration
        func frameIndex(at t: Double) -> Int { Int(max(0, t) / frameDuration) % max(1, frames.count) }
    }
    private static var shopCache: [String: ShopArt] = [:]
    static func shopArt(_ c: BossCharacter, awakened: Bool) -> ShopArt? {
        if let who = c.giantArt {
            // 竜王・羊王: 待機(竜王 72 コマ・羊王 48 コマ)を色の番号の絵から塗る。覚醒の見本は、2つ目の姿(蒼炎・宵闇)
            let key = "\(who.rawValue)\(awakened ? 1 : 0)"
            if let a = shopCache[key] { return a }
            let fr = DragonArt.frames("idle", form: awakened ? 1 : 0, who: who)
            guard let f0 = fr.first else { return nil }
            let a = ShopArt(frames: fr, size: CGSize(width: f0.width, height: f0.height), frameDuration: DragonArt.frameSeconds)
            shopCache[key] = a
            return a
        }
        guard let name = awakened ? c.awakenedSheet : c.sheet else { return nil }
        if let a = shopCache[name] { return a }
        guard let url = Bundle.main.url(forResource: name, withExtension: "png"),
              let image = UIImage(contentsOfFile: url.path), let cg = image.cgImage else { return nil }
        let frameCount = c.idleFrameCount
        let fw = cg.width / frameCount, fh = cg.height
        let frames = (0..<frameCount).compactMap { cg.cropping(to: CGRect(x: $0 * fw, y: 0, width: fw, height: fh)) }
        guard frames.count == frameCount else { return nil }
        var art = ShopArt(frames: frames, size: CGSize(width: fw, height: fh))
        if let d = c.smoothFrameDuration { art.frameDuration = d }
        shopCache[name] = art
        return art
    }

    /// 竜王の待機の絵(エディタの見本・プレビュー用)。ゲームの中は DragonArt から、技ごとの動きを使う
    private static func dragonArt(form: Int, who: DragonArt.Who = .dragon) -> Art? {
        let key = "\(who.rawValue)_art_\(form)"
        if let a = cache[key] { return a }
        let fr = DragonArt.frames("idle", form: form, who: who)
        guard let f0 = fr.first else { return nil }
        let tex = fr.map { cg -> SKTexture in let t = SKTexture(cgImage: cg); t.filteringMode = .nearest; return t }
        var art = Art(frames: tex, flashFrames: tex, still: UIImage(cgImage: f0, scale: 1, orientation: .up), size: DragonArt.drawSize)
        art.frameDuration = DragonArt.frameSeconds
        cache[key] = art
        return art
    }

    /// 時刻(ステージの経過秒)に合わせたコマの番号。ループする
    static func frameIndex(at t: Double) -> Int {
        Int(max(0, t) / frameDuration) % frameCount
    }

    private static func texture(_ image: UIImage) -> SKTexture {
        let t = SKTexture(image: image)
        t.filteringMode = .nearest
        return t
    }

    /// 絵の形のまま、真っ白に塗った絵
    private static func whiteSilhouette(of image: UIImage) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        return UIGraphicsImageRenderer(size: image.size, format: format).image { ctx in
            image.draw(at: .zero)
            ctx.cgContext.setBlendMode(.sourceAtop)
            ctx.cgContext.setFillColor(UIColor.white.cgColor)
            ctx.cgContext.fill(CGRect(origin: .zero, size: image.size))
        }
    }
}

extension BossCharacter {
    /// 竜王と同じ形の絵(色の番号の絵を、姿ごとに塗る)を使うボスの、絵の名前。ほかのボスは nil
    var giantArt: DragonArt.Who? { self == .dragon ? .dragon : self == .sheep ? .sheep : nil }

    /// 待機の絵のコマ数。ふつうは 8。ノエルは、なめらかに動かすために 16(art/bosses/santa/anim.json)
    var idleFrameCount: Int { self == .santa ? 16 : BossSprites.frameCount }
    /// コマ数の多いボスの、1 コマの長さ(秒)。待機・構え・技中・硬直に同じ値を使う。nil は、ふつうの長さ
    var smoothFrameDuration: Double? { self == .santa ? 0.08 : nil }

    /// 画像ファイル名(拡張子なし)
    var sheet: String? {
        switch self {
        case .fallenAngel: return "fallen_angel_idle_sheet"
        case .kitsune: return "kitsune_idle_sheet"
        case .iceQueen: return "ice_idle_sheet"
        case .reaper: return "reaper_idle_sheet"
        case .witch: return "witch_idle_sheet"
        case .mech: return "mech_idle_sheet"
        case .puni: return "puni_idle_sheet"
        case .hire: return "hire_idle_sheet"
        case .santa: return "santa_idle_sheet"      // 待機 16 コマ(idleFrameCount)
        case .dragon, .sheep: return nil      // 竜王・羊王は DragonArt(色の番号の絵を姿ごとに塗る)
        }
    }
    /// 覚醒した姿の画像ファイル名。nil は、姿を変えない
    var awakenedSheet: String? {
        switch self {
        case .fallenAngel: return "fallen_angel_awakened_idle_sheet"
        case .kitsune: return "kitsune_awakened_idle_sheet"
        case .iceQueen: return "ice_awakened_idle_sheet"
        case .reaper: return "reaper_awakened_idle_sheet"
        case .witch: return "witch_awakened_idle_sheet"
        case .mech: return "mech_awakened_idle_sheet"
        case .puni: return "puni_awakened_idle_sheet"
        case .hire: return "hire_awakened_idle_sheet"
        case .santa: return "santa_awakened_idle_sheet"
        case .dragon, .sheep: return nil
        }
    }
}
