/// ランキングの順位(同じ記録は同じ順位。1位が2人なら、次は3位)。
/// 送った直後にサーバーが返す順位(自分より良い記録の数 + 1)と同じ数え方。
public enum TiedRanks {
    /// keys は良い順に並んだ記録の比べる値(ランキングの表示順)。返すのは同じ長さの順位の列
    public static func ranks<K: Equatable>(_ keys: [K]) -> [Int] {
        var out: [Int] = []
        out.reserveCapacity(keys.count)
        for (i, v) in keys.enumerated() {
            if i > 0, keys[i - 1] == v { out.append(out[i - 1]) } else { out.append(i + 1) }
        }
        return out
    }
}

/// クリアタイムの表示と比べ方(1/100 秒)。
/// 記録はステップ数(1/120 秒)で、開始前の「よーい」の分も入っている。見た目が同じタイムは同じ順位にするため、
/// 順位も 1/100 秒で比べる。サーバー(firebase/functions/src/cleartime.ts)と同じ計算(整数だけ。四捨五入)
public enum ClearTime {
    public static let readySteps = Int((DanmakuConfig.readySeconds / DanmakuConfig.step).rounded())

    /// 1/100 秒の数(四捨五入)
    public static func centis(ticks: Int) -> Int {
        let k = max(0, ticks - readySteps)
        return (k * 100 + 60) / 120
    }

    /// この記録と同じ表示になる、いちばん速いステップ数。これより小さい記録だけが「上」(サーバーの firstTickOfSameTime と同じ)
    public static func firstTickOfSameTime(ticks: Int) -> Int {
        let c = centis(ticks: ticks)
        if c == 0 { return 0 }
        // k * 100 + 60 >= 120 * c になる最小の k(切り上げ)
        let need = 120 * c - 60
        return (need + 99) / 100 + readySteps
    }

    /// "12.34" の形
    public static func text(ticks: Int) -> String {
        let c = centis(ticks: ticks)
        let frac = c % 100
        return "\(c / 100)." + (frac < 10 ? "0\(frac)" : "\(frac)")
    }
}
