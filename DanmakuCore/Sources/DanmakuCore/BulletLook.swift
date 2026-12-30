import Foundation

/// ボス専用の弾の見た目(Bullet.look の 16 以上)。0=標準、1=くの字、2=丸 は従来どおり。
/// look = 16 + 種類 × 2 + (覚醒なら 1)。見た目は描画だけに使うが、**当たる半径は種類ごとに決まっていて、計算に効く**
/// (半径は弾そのものの大きさ。自機の当たり判定 2.5px を足した距離で当たる。標準の弾は 3 + 2.5 = 5.5px)。
public enum BulletLook {
    public static let firstSpecial: UInt8 = 16
    /// 並びは変えない(look の番号になる)。足すときは必ず後ろへ
    public enum Kind: Int, CaseIterable, Sendable {
        case fox, ofuda, plankton, bubble, ink, missile, hex, shell, flake, icicle, shard, soul, blade, chain, jelly, eye, tooth, goo
        // 金魚姫の弾(2026-11-11 に追加)
        case kingyo, yoyo, spark, awa
        // 竜王の弾(2026-11-17 に追加。当たる大きさは、弾ごとに Bullet.radius で決める)
        case flame, slash, gust, sun, rock, spine, tornado, ember, pshot
        // 弾幕パック3の針(ニードル。1.4.2)
        case needle
        // ノエルの弾(1.5.0): プレゼント箱・キャンディ・鈴・星の飾り
        case gift, candy, bell, star
        // 羊王の弾(1.8.0。当たる大きさは、弾ごとに Bullet.radius で決める): 子羊・毛玉・悪夢・日・月・雲の粒・鷹・茄子・おみくじ・小判・餅・独楽・独楽の火花・金の毛
        case lamb, wool, nmare, day, night, fluff, taka, nasu, kuji, koban, mochi, koma, kospark, fleece
    }
    /// 各種類の、弾そのものの半径(px)
    static let bodyRadius: [Double] = [3, 3, 2.5, 4, 6, 3, 3, 2, 3, 3, 2.5, 3, 3, 2.5, 3.5, 4, 2.5, 2.5, 3, 4, 2.5, 2.5,
                                        3, 4, 4, 5, 4, 2.5, 5, 2, 2, 2.5,
                                        4, 2.5, 3, 2.5,
                                        8, 6, 6, 4, 4, 3, 6, 7, 3, 4, 9, 13, 2.5, 4]
    /// 自機の当たり判定の半径(px)
    static let playerRadius = 2.5

    public static func code(_ k: Kind, awakened: Bool = false) -> UInt8 {
        firstSpecial + UInt8(k.rawValue * 2 + (awakened ? 1 : 0))
    }
    public static func kind(of look: UInt8) -> Kind? {
        guard look >= firstSpecial else { return nil }
        return Kind(rawValue: Int(look - firstSpecial) / 2)
    }
    public static func isAwakened(_ look: UInt8) -> Bool { look >= firstSpecial && (look - firstSpecial) % 2 == 1 }
    /// 自機に当たる距離(px)。専用の弾でなければ nil
    public static func hitDistance(_ look: UInt8) -> Double? {
        kind(of: look).map { bodyRadius[$0.rawValue] + playerRadius }
    }
    /// 進む向きへ回して描く弾か(ほかは回さない)
    public static func isOriented(_ k: Kind) -> Bool {
        switch k {
        case .fox, .ofuda, .missile, .shell, .icicle, .shard, .soul, .chain, .tooth, .kingyo, .flame, .slash, .spine, .pshot, .gust, .needle, .taka, .kuji: return true
        default: return false
        }
    }
}
