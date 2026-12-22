import DanmakuCore
import ImageIO
import SpriteKit
import UIKit

/// じぶんの画像を動かすときの、絵の種類(1.7.0): ふだん・攻撃しているとき・動いているとき
enum CustomAnimState: String, CaseIterable, Identifiable {
    case idle, attack, move
    var id: String { rawValue }
    var nameKey: String { "custom.anim.\(rawValue)" }
}

/// 動く画像の保存(端末の中だけ。サーバーには送らない)。コマを横に並べた1枚の PNG と、コマごとの秒数を置く
enum CustomAnimStore {
    struct Frame { let image: UIImage; let seconds: Double }
    /// 1コマの大きさ(px)と、コマ数の上限(長い GIF は間引く。古い機種のメモリを使いすぎないように)
    static let side = 128
    static let maxFrames = 24

    private static func key(_ slot: CustomSlot, _ state: CustomAnimState) -> String { "\(slot.rawValue)_anim_\(state.rawValue)" }
    private static func url(_ k: String) -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("CustomImages", isDirectory: true).appendingPathComponent("\(k).png")
    }
    private static func durations(_ k: String) -> [Double] { (UserDefaults.standard.array(forKey: "customimg.anim.\(k)") as? [Double]) ?? [] }
    private static var cache: [String: [Frame]] = [:]

    static func exists(_ slot: CustomSlot, state: CustomAnimState) -> Bool { !durations(key(slot, state)).isEmpty }

    /// GIF(動く PNG も)か、ふつうの画像を読む。ふつうの画像は1コマ。読めなければ nil。
    /// 大きな写真でもメモリを使いすぎないよう、読むときに縮める
    static func decode(_ data: Data) -> [Frame]? {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let n = CGImageSourceGetCount(src)
        guard n > 0 else { return nil }
        let opts = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: 512] as CFDictionary
        // 多すぎるコマは間引き、飛ばしたぶんの時間を足して、全体の速さを変えない
        let stride = max(1, Int((Double(n) / Double(maxFrames)).rounded(.up)))
        var out: [Frame] = []
        var i = 0
        while i < n {
            var secs = 0.0
            for j in i..<min(n, i + stride) { secs += delay(src, j) }
            if let cg = CGImageSourceCreateThumbnailAtIndex(src, i, opts) { out.append(Frame(image: UIImage(cgImage: cg), seconds: secs)) }
            i += stride
        }
        return out.isEmpty ? nil : out
    }

    private static func delay(_ src: CGImageSource, _ i: Int) -> Double {
        guard let p = CGImageSourceCopyPropertiesAtIndex(src, i, nil) as? [CFString: Any] else { return 0.1 }
        let gif = p[kCGImagePropertyGIFDictionary] as? [CFString: Any], png = p[kCGImagePropertyPNGDictionary] as? [CFString: Any]
        let v = (gif?[kCGImagePropertyGIFUnclampedDelayTime] as? Double) ?? (gif?[kCGImagePropertyGIFDelayTime] as? Double)
            ?? (png?[kCGImagePropertyAPNGUnclampedDelayTime] as? Double) ?? (png?[kCGImagePropertyAPNGDelayTime] as? Double) ?? 0.1
        return v < 0.02 ? 0.1 : min(v, 5)   // 0 や短すぎるものは、ブラウザと同じく 0.1 秒
    }

    /// 中央を正方形に切り出し、丸く切り抜いて並べる(止まった画像と同じ形)
    @discardableResult
    static func save(_ frames: [Frame], slot: CustomSlot, state: CustomAnimState) -> Bool {
        guard !frames.isEmpty else { return false }
        let k = key(slot, state), s = CGFloat(side)
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false
        let sheet = UIGraphicsImageRenderer(size: CGSize(width: s * CGFloat(frames.count), height: s), format: f).image { ctx in
            for (i, fr) in frames.enumerated() {
                let cell = CGRect(x: s * CGFloat(i), y: 0, width: s, height: s)
                ctx.cgContext.saveGState()
                UIBezierPath(ovalIn: cell).addClip()
                let w = fr.image.size.width, h = fr.image.size.height, m = s / max(1, min(w, h))
                fr.image.draw(in: CGRect(x: cell.midX - w * m / 2, y: cell.midY - h * m / 2, width: w * m, height: h * m))
                ctx.cgContext.restoreGState()
            }
        }
        guard let data = sheet.pngData() else { return false }
        do {
            try FileManager.default.createDirectory(at: url(k).deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url(k), options: [.atomic, .completeFileProtection])
            UserDefaults.standard.set(frames.map(\.seconds), forKey: "customimg.anim.\(k)")
            cache[k] = nil
            return true
        } catch { return false }
    }

    static func remove(_ slot: CustomSlot, state: CustomAnimState) {
        let k = key(slot, state)
        try? FileManager.default.removeItem(at: url(k))
        UserDefaults.standard.removeObject(forKey: "customimg.anim.\(k)")
        cache[k] = nil
    }

    static func frames(_ slot: CustomSlot, state: CustomAnimState) -> [Frame] {
        let k = key(slot, state)
        if let c = cache[k] { return c }
        let d = durations(k)
        guard !d.isEmpty, let cg = UIImage(contentsOfFile: url(k).path)?.cgImage, cg.width >= side * d.count else { return [] }
        let out = d.enumerated().compactMap { i, secs in
            cg.cropping(to: CGRect(x: i * side, y: 0, width: side, height: side)).map { Frame(image: UIImage(cgImage: $0), seconds: secs) }
        }
        cache[k] = out
        return out
    }
}

/// ゲーム画面で使う、1つの場所(ボス・自機・雑魚)の動く画像。何もなければ空
@MainActor struct CustomAnimSet {
    private var clips: [CustomAnimState: (textures: [SKTexture], ends: [Double])] = [:]
    nonisolated init() {}
    init(slot: CustomSlot) {
        guard CosmeticsStore.shared.ownership.hasImageMotion else { return }
        for s in slot.animStates {
            let f = CustomAnimStore.frames(slot, state: s)
            guard !f.isEmpty else { continue }
            var t = 0.0
            clips[s] = (f.map { SpriteFactory.customFrame($0.image, slot: slot) }, f.map { t += $0.seconds; return t })
        }
        // ふだんの絵が止まった画像のままでも、攻撃・移動の絵から戻れるように入れておく
        if clips[.idle] == nil, !clips.isEmpty, let still = SpriteFactory.custom(slot) { clips[.idle] = ([still], [1]) }
    }
    var isEmpty: Bool { clips.isEmpty }
    /// 状態と時刻から、いまのコマ。その状態の絵がなければ、ふだんの絵
    func texture(state: CustomAnimState, time: Double) -> SKTexture? {
        guard let c = clips[state] ?? clips[.idle], let total = c.ends.last, total > 0 else { return nil }
        let t = max(0, time).truncatingRemainder(dividingBy: total)
        return c.textures[c.ends.firstIndex { t < $0 } ?? 0]
    }
}
