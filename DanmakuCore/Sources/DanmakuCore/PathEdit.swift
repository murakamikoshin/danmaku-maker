import Foundation

/// 弾幕作成モードで、描いたあとの線を直す計算(1.7.0)。軌道は PathData と同じ形(0.1 秒ごとの x, y の並び)
public enum PathEdit {
    /// 直すときにつかむ点の番号。両端を含めて、等間隔に 2〜7 個
    public static func handles(count n: Int) -> [Int] {
        guard n > 1 else { return n == 1 ? [0] : [] }
        let k = min(7, max(2, (n - 1) / 5 + 1))
        return (0..<k).map { Int((Double($0) * Double(n - 1) / Double(k - 1)).rounded()) }
    }

    /// つかんだ点(index)を (dx, dy) 動かす。まわりの点は、離れるほど少なく動くので、線はなめらかなまま曲がる
    public static func bend(_ p: [Double], at index: Int, dx: Double, dy: Double, reach: Int) -> [Double] {
        var out = p
        let r = Double(max(1, reach))
        for i in 0..<(p.count / 2) {
            let d = Double(abs(i - index))
            guard d < r else { continue }
            let w = 0.5 * (1 + cos(Double.pi * d / r))
            out[2 * i] += dx * w
            out[2 * i + 1] += dy * w
        }
        return out
    }

    /// 発射台だけを (dx, dy) 動かす(線は画面の同じ場所に残る)
    public static func shift(_ p: [Double], dx: Double, dy: Double) -> [Double] {
        p.enumerated().map { $0 % 2 == 0 ? $1 - dx : $1 - dy }
    }

    /// 手ぶれをならす。両端は動かさない
    public static func smoothed(_ p: [Double]) -> [Double] {
        let n = p.count / 2
        guard n > 2 else { return p }
        var out = p
        for _ in 0..<4 {
            let q = out
            for i in 1..<(n - 1) {
                for a in 0..<2 { out[2 * i + a] = q[2 * i + a] * 0.5 + (q[2 * i - 2 + a] + q[2 * i + 2 + a]) * 0.25 }
            }
        }
        return out
    }

    /// 線の形はそのままで、最初から最後まで同じ速さにする(かかる時間は変えない)
    public static func evened(_ p: [Double]) -> [Double] {
        let n = p.count / 2
        guard n > 2 else { return p }
        var len = [0.0]
        for i in 1..<n { len.append(len[i - 1] + dist(p, i - 1, i)) }
        guard let total = len.last, total > 0.001 else { return p }
        var out: [Double] = []
        var j = 0
        for i in 0..<n {
            let want = total * Double(i) / Double(n - 1)
            while j < n - 2 && len[j + 1] < want { j += 1 }
            let seg = len[j + 1] - len[j], u = seg > 0 ? min(1, max(0, (want - len[j]) / seg)) : 0
            out.append(p[2 * j] + (p[2 * j + 2] - p[2 * j]) * u)
            out.append(p[2 * j + 1] + (p[2 * j + 3] - p[2 * j + 1]) * u)
        }
        return out
    }

    /// 番号 from〜to の区間の速さ(px/秒)
    public static func speed(_ p: [Double], from: Int, to: Int) -> Double {
        guard from >= 0, to > from, to < p.count / 2 else { return 0 }
        return (from..<to).reduce(0) { $0 + dist(p, $1, $1 + 1) } / (Double(to - from) * PathData.step)
    }

    /// 区間 from〜to を、faster なら短い時間で、そうでなければ長い時間で通るようにする。線の形は変えない。
    /// これ以上変えられない(1点まで詰まった・全体が長すぎる)ときは nil。返す to は、新しい区間の終わりの番号
    public static func retimed(_ p: [Double], from: Int, to: Int, faster: Bool) -> (path: [Double], to: Int)? {
        let n = p.count / 2
        guard from >= 0, to > from, to < n else { return nil }
        let old = to - from
        let scaled = Int((Double(old) * (faster ? 0.8 : 1.25)).rounded())
        let new = faster ? min(old - 1, scaled) : max(old + 1, scaled)
        guard new >= 1, PathData.pointRange.contains(n - old + new) else { return nil }
        var out = Array(p[0..<(2 * from)])
        for i in 0..<new {
            let f = Double(from) + Double(i) * Double(old) / Double(new), k = min(Int(f), to - 1), u = f - Double(k)
            out.append(p[2 * k] + (p[2 * k + 2] - p[2 * k]) * u)
            out.append(p[2 * k + 1] + (p[2 * k + 3] - p[2 * k + 1]) * u)
        }
        out += p[(2 * to)...]
        return (out, from + new)
    }

    private static func dist(_ p: [Double], _ i: Int, _ j: Int) -> Double {
        let dx = p[2 * j] - p[2 * i], dy = p[2 * j + 1] - p[2 * i + 1]
        return (dx * dx + dy * dy).squareRoot()
    }
}
