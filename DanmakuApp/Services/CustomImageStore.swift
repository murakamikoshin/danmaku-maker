import DanmakuCore
import UIKit

/// 自分で選んだ画像を置く場所の種類。見た目だけを差し替える(当たり判定は変わらない)
enum CustomSlot: String, CaseIterable, Identifiable {
    case boss, bullet, ship, mook
    var id: String { rawValue }

    /// ゲーム画面での大きさ(ポイント)。標準の絵と同じにして、見た目の大きさで有利・不利が出ないようにする
    var pointSize: CGSize {
        switch self {
        case .boss: return CGSize(width: 48, height: 48)
        case .bullet: return CGSize(width: 12, height: 12)
        case .ship: return CGSize(width: 24, height: 24)
        case .mook: return CGSize(width: 36, height: 36)
        }
    }
    /// 動かせる状態(1.7.0)。弾は動かせない。自機はいつも撃っているので、攻撃の絵は分けない
    var animStates: [CustomAnimState] {
        switch self {
        case .boss, .mook: return [.idle, .attack, .move]
        case .ship: return [.idle, .move]
        case .bullet: return []
        }
    }
    var nameKey: String { "custom.slot.\(rawValue)" }
}

/// 画像は端末の中(Application Support)にだけ保存する。サーバーには送らない
enum CustomImageStore {
    private static var directory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("CustomImages", isDirectory: true)
    }

    /// 画像の名前。ボス・弾・自機は種類の名前、色ごとの弾(1.5.2)は「bullet_色の番号」
    static func name(_ slot: CustomSlot, color: Int? = nil) -> String {
        if slot == .bullet, let color { return "bullet_\(color)" }
        return slot.rawValue
    }
    private static func url(_ name: String) -> URL { directory.appendingPathComponent("\(name).png") }

    static func exists(_ slot: CustomSlot) -> Bool { FileManager.default.fileExists(atPath: url(slot.rawValue).path) }
    /// 弾の画像が1つでもあるか(共通の画像か、色ごとの画像)
    static var hasAnyBullet: Bool { exists(.bullet) || (0...Emitter.lastColor).contains { FileManager.default.fileExists(atPath: url(name(.bullet, color: $0)).path) } }

    static func load(_ slot: CustomSlot) -> UIImage? { load(name: slot.rawValue) }
    /// 読んだ画像は覚えておく(発射台の見本が、書きかえのたびに読み直さないように)。なかったことも覚える
    private static var cache: [String: UIImage?] = [:]
    static func load(name: String) -> UIImage? {
        if let c = cache[name] { return c }
        let img = UIImage(contentsOfFile: url(name).path)
        cache[name] = .some(img)
        return img
    }

    /// 弾の画像の大きさ(%。見た目だけ。当たる広さは変わらない)
    static let bulletSizeRange = 50...200
    static func bulletSize(name: String) -> Int {
        let v = UserDefaults.standard.integer(forKey: "customimg.size.\(name)")
        return v == 0 ? 100 : min(max(v, bulletSizeRange.lowerBound), bulletSizeRange.upperBound)
    }
    static func setBulletSize(_ v: Int, name: String) { UserDefaults.standard.set(v, forKey: "customimg.size.\(name)") }

    /// 弾の画像を、進む向きに合わせて回すか(1.6.3。見た目だけ。真下へ進むときは、いまと同じ向き)
    private static var rotateCache: [String: Bool] = [:]
    static func bulletRotates(name: String) -> Bool {
        if let c = rotateCache[name] { return c }
        let v = UserDefaults.standard.bool(forKey: "customimg.rotate.\(name)")
        rotateCache[name] = v
        return v
    }
    static func setBulletRotates(_ v: Bool, name: String) {
        UserDefaults.standard.set(v, forKey: "customimg.rotate.\(name)")
        rotateCache[name] = v
    }
    /// 色 k の弾で使う画像(色ごと → 共通の順。bullet(color:) と同じ選び方)を、進む向きに回すか
    static func bulletRotates(color k: Int) -> Bool {
        for n in [name(.bullet, color: k), name(.bullet)] where load(name: n) != nil { return bulletRotates(name: n) }
        return false
    }
    /// 進む向きに回すときの角度(ラジアン。画面の下向きを 0 とし、y が下向きの座標で時計回り)。止まっている弾は回さない
    static func travelAngle(_ b: Bullet) -> Double {
        let d = b.heading   // 描いた軌道の弾は vx, vy が 0 なので、軌道から出した向きを使う(1.7.4)
        return d.x * d.x + d.y * d.y < 1e-6 ? 0 : atan2(d.y, d.x) - Double.pi / 2
    }

    /// 色 k の弾に使う画像と大きさの倍率。色ごとの画像 → 共通の画像の順。どちらもなければ nil(標準の絵)
    static func bullet(color k: Int) -> (image: UIImage, scale: CGFloat)? {
        for n in [name(.bullet, color: k), name(.bullet)] {
            if let img = load(name: n) { return (img, CGFloat(bulletSize(name: n)) / 100) }
        }
        return nil
    }

    /// 中央を正方形に切り出し、256px に縮め、丸く切り抜いて保存する
    @discardableResult
    static func save(_ image: UIImage, for slot: CustomSlot, color: Int? = nil) -> Bool {
        let side = min(image.size.width, image.size.height) * image.scale
        guard side > 0, let cg = image.cgImage else { return false }
        let crop = CGRect(x: (CGFloat(cg.width) - side) / 2, y: (CGFloat(cg.height) - side) / 2, width: side, height: side)
        guard let cropped = cg.cropping(to: crop) else { return false }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        let size = CGSize(width: 256, height: 256)
        let rendered = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            UIBezierPath(ovalIn: CGRect(origin: .zero, size: size)).addClip()
            UIImage(cgImage: cropped, scale: 1, orientation: image.imageOrientation)
                .draw(in: CGRect(origin: .zero, size: size))
        }
        guard let data = rendered.pngData() else { return false }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try data.write(to: url(name(slot, color: color)), options: [.atomic, .completeFileProtection])
            cache[name(slot, color: color)] = nil
            return true
        } catch {
            return false
        }
    }

    static func remove(_ slot: CustomSlot, color: Int? = nil) {
        let n = name(slot, color: color)
        try? FileManager.default.removeItem(at: url(n))
        UserDefaults.standard.removeObject(forKey: "customimg.size.\(n)")
        cache[n] = nil
    }
}
