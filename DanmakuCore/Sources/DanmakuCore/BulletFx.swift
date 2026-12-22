import Foundation

/// 弾の演出(1.7.0。有料)。発射台ごとに組み合わせて選ぶ。見た目だけで、弾の動き・当たり判定・ランキングには関わらない
public struct BulletFx: OptionSet, Sendable, Hashable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    /// くるくる回る
    public static let spin = BulletFx(rawValue: 1)
    /// 光の尾(短い・長い。どちらか1つ)
    public static let shortTail = BulletFx(rawValue: 2)
    public static let longTail = BulletFx(rawValue: 4)
    /// 飛んでいる間に色が変わる
    public static let hue = BulletFx(rawValue: 8)
    /// 脈打つ光
    public static let pulse = BulletFx(rawValue: 16)
    /// 出現の演出(光の輪と、小さい状態からふくらむ)
    public static let birth = BulletFx(rawValue: 32)
    public static let all: [BulletFx] = [.spin, .shortTail, .longTail, .hue, .pulse, .birth]
    /// 使える番号の最大(サーバーの BULLET_FX_MAX と同じ)
    public static let maxValue = 63

    /// 範囲の外・何もないものは nil。尾は短いほうと長いほうの両方なら、長いほうだけ残す
    public static func sanitized(_ v: Int?) -> Int? {
        guard var v, (1...maxValue).contains(v) else { return nil }
        if v & 6 == 6 { v &= ~2 }
        return v
    }

    /// 尾の長さ(何秒前の場所まで伸ばすか)。弾が多いときは短くし、とても多いときは出さない(古い機種でも重くならないように)
    public func tailSeconds(bullets n: Int) -> Double {
        let base = contains(.longTail) ? 0.22 : contains(.shortTail) ? 0.09 : 0
        if n > 700 { return 0 }
        return n > 350 ? base * 0.5 : base
    }
    /// 出てからの秒数で決まる、絵の大きさの倍率(出現)。当たる広さは変わらない
    public func birthScale(age: Double) -> Double {
        guard contains(.birth), age < 0.18 else { return 1 }
        let u = max(0, age) / 0.18
        return 0.35 + 0.65 * u * (2 - u)
    }
    /// 脈打つ光の明るさ(0〜1)。弾が見えなくならないよう、光を足すだけで、弾は薄くしない
    public func pulseLevel(time: Double, index: Int) -> Double {
        guard contains(.pulse) else { return 0 }
        return 0.5 + 0.5 * sin(time * 2 * Double.pi / 0.9 + Double(index % 7) * 0.5)
    }
}

/// ボス・雑魚の絵だけの動き(1.7.0)。当たり判定・弾を撃つ場所は変わらない
public enum EnemyMotion: Int, CaseIterable, Codable, Sendable {
    /// 時計まわりに回る・反対に回る・上下にゆれる・左右にゆれる・傾いてゆれる・大きさが脈打つ
    case spin = 1, spinBack, bob, sway, tilt, pulse

    public static func sanitized(_ v: Int?) -> Int? { v.flatMap(EnemyMotion.init(rawValue:))?.rawValue }

    /// 時刻 t(秒)の、絵のずれ(px)・傾き(ラジアン)・大きさの倍率
    public func pose(at t: Double) -> (dx: Double, dy: Double, angle: Double, scale: Double) {
        let w = 2 * Double.pi
        switch self {
        case .spin: return (0, 0, w * t / 3, 1)
        case .spinBack: return (0, 0, -w * t / 3, 1)
        case .bob: return (0, 7 * sin(w * t / 1.8), 0, 1)
        case .sway: return (7 * sin(w * t / 1.8), 0, 0, 1)
        case .tilt: return (0, 0, 0.24 * sin(w * t / 2), 1)
        case .pulse: return (0, 0, 0, 1 + 0.08 * sin(w * t / 1.2))
        }
    }
}
