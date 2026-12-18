import Foundation

/// 発射台の動き(1.5.4)。決めた場所から撃つ発射台(生き残りの場面・ボス戦で「決めた場所」から出すもの)を動かす。
/// 番号は保存される値(Emitter.mv)なので、変えない。左右・上下の往復は無料、ほかは1つずつ買うか、全部入りで買う
public enum EmitterMove: Int, CaseIterable, Codable, Sendable {
    /// 左右に往復
    case sway = 1
    /// 上下に往復
    case bob = 2
    /// 円を描く(決めた場所から下へまわる)
    case circle = 3
    /// 8の字
    case eight = 4
    /// ジグザグ(角で折り返しながら左右へ。縦にも小さく折れる)
    case zigzag = 5
    /// 自機を追う(横だけ。幅の範囲で、自機の真上へ向かう)
    case chase = 6
    /// 螺旋(1.6.3 から): まわりながら広がって、また中心へ戻る。円を持っている人が使える(別の商品にはしない)。needs: 15
    case spiral = 7

    /// 無料で使える動き
    public var isFree: Bool { self == .sway || self == .bob }
    /// 買う動き(売り場に並べる順)
    public static let paid: [EmitterMove] = allCases.filter { !$0.isFree && $0.includedWith == nil }
    /// 別の動きを買うとついてくる動き(螺旋は円についてくる)。ショップには並べない
    public var includedWith: EmitterMove? { self == .spiral ? .circle : nil }

    /// 商品 ID の一部(com.koshin.danmakumaker.move.<key>)
    public var productKey: String {
        switch self {
        case .sway: return "sway"
        case .bob: return "bob"
        case .circle: return "circle"
        case .eight: return "eight"
        case .zigzag: return "zigzag"
        case .chase: return "chase"
        case .spiral: return "spiral"
        }
    }

    /// 画面の文言のキー(Localizable.xcstrings)
    public var nameKey: String { "move.\(productKey)" }

    /// 保存する値に整える(知らない番号は動かない = nil)
    public static func sanitized(_ v: Int?) -> Int? { v.flatMap { EmitterMove(rawValue: $0)?.rawValue } }
}
