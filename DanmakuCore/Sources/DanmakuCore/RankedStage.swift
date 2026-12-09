/// ランク戦(リアルタイム対戦)のステージと、勝ち負けの決め方。仕様書「ランク戦 仕様書(リアルタイム対戦)」。
///
/// ステージは 1 つの数(種)から作る、だんだん激しくなる 180 秒の耐久。15 秒ごとの区切り 12 個に、
/// スワイプ弾幕のランダム生成(`SwipeGenerator`)で作った弾幕を、区切りが進むほど難しくして並べる。
/// 同じ種からは、アプリでもサーバー(TypeScript の `rankedStage`)でもまったく同じステージになる。
/// 自機はライフ 1(当たったら終わり)で、撃たない。
public enum RankedStage {
    /// 1 つの区切りの長さ(秒)と、区切りの数。合わせて 180 秒が上限
    public static let segmentSeconds = 15
    public static let segments = 12
    public static var durationSec: Int { segmentSeconds * segments }

    /// 区切りごとの難しさ(0〜999)。最初から手ごたえがあり(序盤が易しすぎて退屈だった)、最後は一番難しい
    public static func hard(segment k: Int) -> Int { min(SwipeGenerator.maxHard, 300 + k * 63) }

    /// 区切りごとの種(32 ビットで回り込む。サーバーと同じ計算)
    public static func segmentSeed(_ seed: UInt32, _ k: Int) -> UInt32 { seed &+ UInt32(truncatingIfNeeded: k) &* 0x9E37_79B1 }

    // MARK: ボスの乱入

    /// 途中で乱入してくるボス。start(秒)に現れ、shotStart〜shotEnd の間だけ専用の技を撃ち、leave に去る
    public struct Invasion: Equatable, Sendable {
        public var boss: BossCharacter
        public var start: Double
        public var emitter: Emitter
        public var shotStart: Double { start + RankedStage.invasionShotDelay }
        public var shotEnd: Double { start + RankedStage.invasionShotEnd }
        public var leave: Double { start + RankedStage.invasionResume }
    }
    /// 乱入する区切り(60秒・120秒)
    public static let invasionSegments = [4, 8]
    /// 現れてから撃ち始めるまで・撃ち終わるまで・ふだんの弾幕に戻るまで(秒)
    public static let invasionShotDelay = 1.5, invasionShotEnd = 9.0, invasionResume = 9.5
    /// 乱入する場所(画面に対する割合)
    public static let invasionX = 0.5, invasionY = 0.2

    /// 乱入で使うボスと技(間隔・数・速さ・r はエディタの初期値)。サーバーの INVASION_MOVES と同じ並び。
    /// いつでも売っているボスだけ(期間限定・招待限定・本体が動く竜王は入れない)。
    /// 技は、狙い方=固定のとき自機の位置にまったく左右されないものだけ(二人が同じ弾をよける)。弾が多すぎる・画面が暗くなる技も入れない。
    /// 失楽園は、耐えきる場面では抜け道が無い(ボットが同じ所で必ず落ちた)ので外す
    public static let invasionMoves: [(boss: BossCharacter, moves: [(t: Pattern, i: Double, c: Int, v: Double, r: Double)])] = [
        (.fallenAngel, [(.angelTwin, 0.1, 4, 2.3, 10), (.angelFeather, 0.5, 7, 3.8, 0)]),
        (.kitsune, [(.kitsuneBarrier, 0.65, 12, 2.0, 0), (.kitsuneSunshower, 0.05, 8, 2.2, 0), (.kitsuneTorii, 0.45, 22, 1.4, 60)]),
        (.iceQueen, [(.iceCage, 0.85, 6, 2.0, 0), (.iceIcicles, 0.85, 6, 1.0, 0), (.iceMirror, 0.35, 5, 3.0, 0)]),
        (.reaper, [(.reaperRiver, 0.15, 5, 2.4, 0)]),
        (.witch, [(.witchBubbles, 0.75, 4, 1.2, 0), (.witchTentacles, 0.05, 8, 2.0, 0), (.witchMaelstrom, 0.05, 5, 1.9, 0)]),
        (.mech, [(.mechGatling, 0.05, 2, 3.4, 0), (.mechGrid, 0.4, 6, 2.4, 0), (.mechOverload, 0.3, 24, 1.2, 0)]),
        (.hire, [(.hireYoyo, 1.2, 6, 2.2, 0), (.hireHanabi, 0.6, 1, 4.0, 0), (.hireRipple, 0.5, 14, 1.5, 0)]),
    ]

    /// 種から、乱入するボスを決める(2回とも別のボス)
    public static func invasions(seed: UInt32) -> [Invasion] {
        var rng = Mulberry32(seed: seed ^ 0x1B0B_55ED)
        func pick(_ n: Int) -> Int { min(n - 1, Int(rng.next() * Double(n))) }
        let n = invasionMoves.count
        let first = pick(n)
        let second = (first + 1 + pick(n - 1)) % n
        return zip(invasionSegments, [first, second]).map { seg, b in
            let m = invasionMoves[b].moves[pick(invasionMoves[b].moves.count)]
            let start = Double(seg * segmentSeconds)
            let e = Emitter(t: m.t, x: invasionX, y: invasionY, s: start + invasionShotDelay, e: start + invasionShotEnd,
                            i: m.i, c: m.c, v: m.v, r: m.r, aim: 1)
            return Invasion(boss: invasionMoves[b].boss, start: start, emitter: e)
        }
    }

    /// 種からステージを作る
    public static func stage(seed: UInt32) -> Stage {
        var emitters: [Emitter] = []
        for k in 0..<segments {
            // 版 4(1.6.0 から): 「四隅から」を弱めた生成を使う(サーバーの rankedStage の版 4 と同じ)
            let part = SwipeGenerator.stage(seed: segmentSeed(seed, k), hard: hard(segment: k), version: 2)
            let start = Double(k * segmentSeconds)
            for var e in part.emitters {
                e.s += start
                // 乱入の間は、ふだんの弾幕を休む
                if invasionSegments.contains(k) { e.s = max(e.s, start + invasionResume) }
                e.e = start + Double(segmentSeconds)
                // 自機狙いをやめて、固定の向きに撃つ(二人とも同じ弾をよける。自機狙いだと、相手の画面の弾は相手を狙っていて、
                // こちらに見える弾と重なっても相手は落ちなかった)
                e.aim = 1
                emitters.append(e)
            }
        }
        emitters += invasions(seed: seed).map(\.emitter)
        return Stage(name: "ranked", mode: .survive, durationSec: durationSec, emitters: emitters, lifeMode: .lives, lifeCount: 1)
    }

    /// 1 人ぶんの結果。サーバーが操作の記録から計算し直したものを使う
    public struct Score: Equatable, Sendable {
        /// 生き残ったステップ数(1 ステップ = 1/120 秒)。180 秒を生き切ったときは、その時点のステップ数
        public var ticks: Int
        /// かすった数(同じ秒で落ちたときの決め手)
        public var grazes: Int
        public init(ticks: Int, grazes: Int) { self.ticks = ticks; self.grazes = grazes }
    }

    /// 操作の記録から、結果を計算する(サーバーと同じ手順)。記録が尽きたら、その場で落ちたものとする
    public static func score(seed: UInt32, moves: [Move]) -> Score {
        var sim = Simulation(stage: stage(seed: seed))
        let limit = (durationSec + 3) * 120 + 144
        while sim.outcome == .playing && sim.tick < limit {
            guard sim.tick < moves.count else { break }
            sim.step(moves[sim.tick])
        }
        return Score(ticks: sim.tick, grazes: sim.grazeCount)
    }

    /// 勝ち負け。1 = a の勝ち、-1 = b の勝ち、0 = 引き分け。長く生き残った方、同じならかすった数が多い方
    public static func compare(_ a: Score, _ b: Score) -> Int {
        if a.ticks != b.ticks { return a.ticks > b.ticks ? 1 : -1 }
        if a.grazes != b.grazes { return a.grazes > b.grazes ? 1 : -1 }
        return 0
    }
}
