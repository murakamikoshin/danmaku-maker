import DanmakuCore
import SwiftUI

/// ボスの段階の数(3〜5)と、段階ごとの名前・必殺技(1.3.0)。
/// 名前と必殺技は見た目だけ(段階の始めに、名前を大きく出す)。段階の数を変えると、HP の区切りと、撃つ段階の選び方が変わる
struct BossPhaseControls: View {
    /// 段階の数(nil は3段階)
    @Binding var phases: Int?
    /// 段階ごとの名前と必殺技(nil は付けない)
    @Binding var info: [PhaseInfo]?
    /// ダメージ勝負か(段階は、HP ではなく時間で進む)
    var byTime = false
    /// 段階の名前と必殺技の欄を出すか(「くわしく」のときだけ。「かんたん」は段階の数だけ)
    var showNames = true
    /// 段階の数を変えたとき(覚醒の段階・撃つ段階を、新しい数に収めるため)。nil なら phases だけ変える
    var onCountChange: ((Int) -> Void)? = nil
    var idPrefix = "editor.phases"
    /// 段階ごとのボスの動き(1.5.1)と、段階1の動き(ボスの動きの欄で選んだもの)。nil の欄は出さない
    var moves: Binding<[Int]?>? = nil
    var baseMove = 0
    /// キャラクターのボスか(動きの名前と、選べる「動かない」が変わる。BossMoveCards と同じ)
    var character = false
    /// 耐久の段階(1.5.2)の秒数。nil の欄は出さない(ダメージ勝負は、時間で段階が進むので使わない)
    var holds: Binding<[Int]?>? = nil
    /// 制限時間(秒。0 は無制限)。耐久の合計が届いていたら、クリアできないと知らせる
    var limit = 0
    /// 段階ごとのボスの位置(1.7.0)。nil の欄は出さない
    var homes: PhaseHomes? = nil

    private var count: Int { phases ?? 3 }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("editor.phases.count").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary)
            // 1 は「段階なし」(1回倒せば終わり。1.4.2)
            ChipGrid(items: Emitter.phaseCountRange.map { ($0, $0 == 1 ? L("editor.phases.count.none") : String(format: L("editor.phases.count.value"), $0)) },
                     selection: Binding(get: { count }, set: { n in if let onCountChange { onCountChange(n) } else { phases = n == 3 ? nil : n } }), idPrefix: idPrefix, minimum: 72)
            Text(count == 1 ? (byTime ? "editor.phases.note.none.time" : "editor.phases.note.none") : (byTime ? "editor.phases.note.time" : "editor.phases.note.hp"))
                .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)

            if !showNames, info != nil {
                // 「くわしく」で付けた名前・必殺技は、「かんたん」でもゲームに出る。付いていることだけは知らせる
                Label("editor.phases.names.hidden", systemImage: "text.badge.star").font(.caption).foregroundStyle(.secondary)
            }
            if showNames, count >= 2, let moves {
                PhaseMovePicker(moves: moves, baseMove: baseMove, count: count, character: character, idPrefix: "\(idPrefix).move")
            }
            if showNames, count >= 2, let homes {
                PhaseHomePicker(homes: homes, count: count, idPrefix: "\(idPrefix).home")
            }
            if showNames, count >= 2, let holds {
                PhaseHoldPicker(holds: holds, count: count, limit: limit, idPrefix: "\(idPrefix).hold")
            }
            if showNames {
                Text("editor.phases.names").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary).padding(.top, 4)
                ForEach(0..<count, id: \.self) { i in row(i) }
                Text("editor.phases.names.note").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// 1つの段階: 名前の欄と、必殺技のスイッチ。必殺技にすると、その下で演出の種類を選べる(1.4.0)
    private func row(_ i: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            nameRow(i)
            if item(i).sp == true {
                Text("editor.phases.fx").font(.system(size: 10, weight: .heavy)).foregroundStyle(.secondary)
                ChipGrid(items: [(0, L("editor.phases.fx.0")), (1, L("editor.phases.fx.1")), (2, L("editor.phases.fx.2"))],
                         selection: Binding(get: { item(i).fx ?? 0 }, set: { v in update(i) { $0.fx = v == 0 ? nil : v } }),
                         idPrefix: "\(idPrefix).fx.\(i)", minimum: 96)
                Text("editor.phases.se").font(.system(size: 10, weight: .heavy)).foregroundStyle(.secondary).padding(.top, 2)
                ChipGrid(items: (0...7).map { ($0, L("editor.phases.se.\($0)")) },
                         selection: Binding(get: { item(i).se ?? 0 }, set: { v in
                             update(i) { $0.se = v == 0 ? nil : v }
                             // 選んだ音をその場で聞けるように
                             if let e = AudioManager.Effect.special(v) { Task { @MainActor in AudioManager.shared.se(e) } }
                         }),
                         idPrefix: "\(idPrefix).se.\(i)", minimum: 80)
            } else {
                // 必殺技でない段階は、金色の帯で名前を出すか、何も出さないかを選べる(1.4.0)
                Text("editor.phases.show").font(.system(size: 10, weight: .heavy)).foregroundStyle(.secondary)
                ChipGrid(items: [(0, L("editor.phases.show.band")), (1, L("editor.phases.show.none"))],
                         selection: Binding(get: { item(i).h == true ? 1 : 0 }, set: { v in update(i) { $0.h = v == 1 ? true : nil } }),
                         idPrefix: "\(idPrefix).show.\(i)", minimum: 96)
            }
        }
    }

    private func nameRow(_ i: Int) -> some View {
        HStack(spacing: 8) {
            TextField("", text: nameBinding(i), prompt: Text(String(format: L("play.phase"), i + 1)))
                .textFieldStyle(.plain)
                .font(.system(size: 14, weight: .semibold))
                .padding(.vertical, 8).padding(.horizontal, 10)
                .background(GameStyle.panelHi, in: PixelRect(cornerRadius: 10))
                .overlay(PixelRect(cornerRadius: 10).stroke(item(i).sp == true ? GameStyle.pinkColor : GameStyle.edge))
                .accessibilityIdentifier("\(idPrefix).name.\(i)")
            VStack(spacing: 2) {
                Text("editor.phases.special").font(.system(size: 10, weight: .heavy)).foregroundStyle(item(i).sp == true ? GameStyle.pinkColor : .secondary)
                GameToggle(isOn: Binding(get: { item(i).sp == true }, set: { v in update(i) { $0.sp = v ? true : nil; if v { $0.h = nil } else { $0.fx = nil; $0.se = nil } } }))
            }
            .accessibilityIdentifier("\(idPrefix).special.\(i)")
        }
    }

    private func item(_ i: Int) -> PhaseInfo {
        guard let info, i < info.count else { return PhaseInfo() }
        return info[i]
    }

    private func nameBinding(_ i: Int) -> Binding<String> {
        Binding(get: { item(i).n ?? "" }, set: { v in
            // 長さはサーバーと同じく、文字の部品(コードポイント)で数えて 16 まで。改行は入れない
            var scalars = String.UnicodeScalarView()
            scalars.append(contentsOf: v.replacingOccurrences(of: "\n", with: " ").unicodeScalars.prefix(PhaseInfo.maxName))
            let cut = String(scalars)
            update(i) { $0.n = cut.isEmpty ? nil : cut }
        })
    }

    /// i 番目を書きかえる。配列は段階の数(最大5)まで伸ばす。何も付いていなければ nil に戻す
    private func update(_ i: Int, _ change: (inout PhaseInfo) -> Void) {
        var list = info ?? []
        while list.count < Emitter.phaseCountRange.upperBound { list.append(PhaseInfo()) }
        change(&list[i])
        info = list.contains { ($0.n ?? "").isEmpty == false || $0.sp == true || $0.h == true } ? list : nil
    }
}

/// 連戦で、次の場面があるボスを倒したときの1UP(1.3.0)。出さない / 落ちてくるのを拾う / 倒したら自動
struct OneUpPicker: View {
    @Binding var oneUp: Int?
    /// 最後のボスか(倒したらクリアなので1UP は付けられない。欄は消さずに、押せない形で理由を出す)
    var isLast = false
    var idPrefix = "editor.oneup"

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("editor.oneup").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary)
            ChipGrid(items: [(0, L("editor.oneup.none")), (1, L("editor.oneup.pickup")), (2, L("editor.oneup.auto"))],
                     selection: Binding(get: { isLast ? 0 : (oneUp ?? 0) }, set: { oneUp = $0 == 0 ? nil : $0 }), idPrefix: idPrefix, minimum: 90)
                .disabled(isLast).opacity(isLast ? 0.4 : 1)
            Text(isLast ? "editor.oneup.last" : "editor.oneup.note").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}


/// 段階ごとのボスの動き(1.5.1)。段階1はボスの動きの欄で選んだもの。段階2から、ちがう動きにできる。
/// 段階が変わると、ボスは前の動きの位置から新しい動きへ、なめらかに移る
struct PhaseMovePicker: View {
    @Binding var moves: [Int]?
    var baseMove: Int
    var count: Int
    /// キャラクターのボスか。キャラクターのボスは、0 が「ゆらゆら」で、「動かない」は 11(1.5.6)
    var character = false
    var idPrefix = "editor.phases.move"

    /// 選べる動き(並びは、ボスの動きの欄と同じ。逆向きは、その次に置く)
    private static let order = [0, 1, 9, 2, 10, 3, 4, 7, 5, 8, 6]
    private var order: [Int] {
        let base = character ? [Simulation.stillMove] + Array(Self.order.dropFirst()) + [0] : Self.order
        // 「自機を追う」(1.6.0)は、買ってあるか、どこかの段階で選んであるときだけ出す
        let used = (0..<count).contains { value($0) == Simulation.chaseMove }
        return cosmetics.ownership.hasBossChase || used ? base + [Simulation.chaseMove] : base
    }
    @EnvironmentObject private var cosmetics: CosmeticsStore

    private func name(_ m: Int) -> String {
        if m == 0 && character { return L("editor.boss.move.sway") }
        return Self.name(m)
    }
    /// 逆向きの動き → もとの動き
    private static let reverseOf: [Int: Int] = [9: 1, 10: 2, 7: 4, 8: 5]

    static func name(_ m: Int) -> String {
        if let b = reverseOf[m] { return String(format: L("editor.phases.move.reversed"), L("editor.boss.move.\(b)")) }
        if m == Simulation.stillMove { return L("editor.boss.move.0") }
        return L("editor.boss.move.\(m)")
    }

    private func value(_ i: Int) -> Int {
        guard i > 0, let ms = moves, !ms.isEmpty else { return baseMove }
        return ms[min(i, ms.count - 1)]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("editor.phases.move").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary).padding(.top, 4)
            ForEach(1..<count, id: \.self) { i in
                HStack {
                    Text(String(format: L("play.phase"), i + 1)).font(.system(size: 13, weight: .heavy)).foregroundStyle(GameStyle.text)
                    Spacer()
                    Menu {
                        ForEach(order, id: \.self) { m in
                            Button { set(i, m) } label: {
                                if value(i) == m { Label(name(m), systemImage: "checkmark") } else { Text(name(m)) }
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(name(value(i))).font(.system(size: 13, weight: .heavy)).foregroundStyle(value(i) == baseMove ? GameStyle.text.opacity(0.7) : GameStyle.yellow)
                            Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .bold)).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 6).padding(.horizontal, 10)
                        .background(GameStyle.panelHi, in: PixelRect(cornerRadius: 8))
                    }
                    .accessibilityIdentifier("\(idPrefix).\(i)")
                }
            }
            Text("editor.phases.move.note").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    /// 段階 i(0 から)の動きを決める。段階1はいつもボスの動きの欄の値。全部同じなら nil に戻す
    private func set(_ i: Int, _ m: Int) {
        gameTap()
        var list = (0..<count).map { value($0) }
        list[0] = baseMove
        list[i] = m
        moves = list.allSatisfy { $0 == baseMove } ? nil : list
    }
}

/// 耐久の段階(1.5.2)。決めた秒数を耐えるまで、次の段階へ進まない。その間、ボスに攻撃は効かない
struct PhaseHoldPicker: View {
    @Binding var holds: [Int]?
    var count: Int
    var limit: Int
    var idPrefix = "editor.phases.hold"

    private func value(_ i: Int) -> Int {
        guard let h = holds, i < h.count else { return 0 }
        return h[i]
    }
    private var total: Int { (0..<count).reduce(0) { $0 + value($1) } }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("editor.phases.hold").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary).padding(.top, 4)
            ForEach(0..<count, id: \.self) { i in
                SliderRow(label: LocalizedStringKey(phaseName(i)), value: Binding(get: { Double(value(i)) }, set: { set(i, Int($0)) }),
                          range: 0...Double(Wave.holdRange.upperBound), step: 1,
                          nudge: { d in gameStep(i, d) }) { $0 < 1 ? L("editor.phases.hold.off") : "\(Int($0))\(L("unit.s"))" }
                    .accessibilityIdentifier("\(idPrefix).\(i)")
            }
            if limit > 0 && total >= limit {
                Label("editor.phases.hold.toolong", systemImage: "exclamationmark.triangle.fill").font(.caption).foregroundStyle(GameStyle.pinkColor)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("editor.phases.hold.note").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func phaseName(_ i: Int) -> String { String(format: L("play.phase"), i + 1) }

    /// − / +: 0(ふつう)の次は、いちばん短い秒数
    private func gameStep(_ i: Int, _ d: Int) {
        let v = value(i), lo = Wave.holdRange.lowerBound
        if v == 0 { if d > 0 { set(i, lo) } } else { set(i, v + d < lo ? 0 : v + d) }
    }

    /// 段階 i(0 から)の秒数を決める。短すぎる値は、0 かいちばん短い秒数にそろえる。全部 0 なら nil に戻す
    private func set(_ i: Int, _ v: Int) {
        let lo = Wave.holdRange.lowerBound
        var list = (0..<count).map { value($0) }
        list[i] = v <= 1 ? 0 : min(max(v, lo), Wave.holdRange.upperBound)
        holds = list.allSatisfy { $0 == 0 } ? nil : list
    }
}

/// 段階ごとのボスの位置(1.7.0)の入れ物。x・y は段階1からの並び(段階1は baseX・baseY と同じ)
struct PhaseHomes {
    let x: Binding<[Double]?>
    let y: Binding<[Double]?>
    let baseX: Double?
    let baseY: Double?
}

/// 段階ごとのボスの位置(1.7.0)。段階1はボスの位置の欄のとおり。段階2から、スイッチを入れると別の位置にできる
struct PhaseHomePicker: View {
    let homes: PhaseHomes
    var count: Int
    var idPrefix = "editor.phases.home"
    /// 位置の枠を開いている段階(0 から)
    @State private var open: Int?

    private var base: (Double, Double) { (homes.baseX ?? EditorPhaseHomes.stdX, homes.baseY ?? EditorPhaseHomes.stdY) }
    private func value(_ i: Int) -> (Double, Double) {
        guard i > 0, let xs = homes.x.wrappedValue, let ys = homes.y.wrappedValue, i < xs.count, i < ys.count else { return base }
        return (xs[i], ys[i])
    }
    private func same(_ a: (Double, Double), _ b: (Double, Double)) -> Bool { abs(a.0 - b.0) < 0.001 && abs(a.1 - b.1) < 0.001 }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("editor.phases.home").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary).padding(.top, 4)
            ForEach(1..<count, id: \.self) { i in
                let v = value(i), changed = !same(v, base)
                Button { gameTap(); withAnimation(.easeInOut(duration: 0.2)) { open = open == i ? nil : i } } label: {
                    HStack {
                        Text(String(format: L("play.phase"), i + 1)).font(.system(size: 13, weight: .heavy)).foregroundStyle(GameStyle.text)
                        Spacer()
                        Text(changed ? "X \(Int((v.0 * 100).rounded()))%  Y \(Int((v.1 * 100).rounded()))%" : L("editor.phases.home.same"))
                            .font(.system(size: 13, weight: .heavy)).foregroundStyle(changed ? GameStyle.yellow : GameStyle.text.opacity(0.7))
                        Image(systemName: open == i ? "chevron.up" : "chevron.down").font(.system(size: 10, weight: .bold)).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 8).padding(.horizontal, 10)
                    .background(GameStyle.panelHi, in: PixelRect(cornerRadius: 8))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("\(idPrefix).\(i)")
                if open == i {
                    // 位置の枠は、画面の標準の位置を nil で渡してくる
                    BossPositionPad(x: Binding(get: { value(i).0 }, set: { nx in set(i, nx ?? (EditorPhaseHomes.stdX), nil) }),
                                    y: Binding(get: { value(i).1 }, set: { ny in set(i, nil, ny ?? (EditorPhaseHomes.stdY)) }))
                }
            }
            Text("editor.phases.home.note").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        #if DEBUG
        .onAppear { if ProcessInfo.processInfo.arguments.contains("-demo170-edit") { open = 1 } }   // 画面確認用
        #endif
    }

    private func set(_ i: Int, _ x: Double?, _ y: Double?) {
        var list = (0..<count).map { value($0) }
        list[0] = base
        if let x { list[i].0 = x }
        if let y { list[i].1 = y }
        store(list)
    }

    private func store(_ list: [(Double, Double)]) {
        let all = list.allSatisfy { same($0, base) }
        homes.x.wrappedValue = all ? nil : list.map { $0.0 }
        homes.y.wrappedValue = all ? nil : list.map { $0.1 }
    }
}

/// ボス・雑魚の、絵だけの動き(1.7.0。「弾の演出セット」に入っている)。当たり判定・撃つ場所は変わらない
struct EnemyMotionPicker: View {
    let title: LocalizedStringKey
    @Binding var motion: Int?
    var idPrefix = "editor.motion"
    @EnvironmentObject private var cosmetics: CosmeticsStore
    @State private var shopOpen = false

    var body: some View {
        let owned = cosmetics.ownership.hasBulletFx
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Text(title).font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary)
                if !owned { Image(systemName: "lock.fill").font(.system(size: 10, weight: .heavy)).foregroundStyle(GameStyle.yellow) }
            }
            ChipGrid(items: [(0, L("editor.motion.0"))] + EnemyMotion.allCases.map { ($0.rawValue, L("editor.motion.\($0.rawValue)")) },
                     selection: Binding(get: { motion ?? 0 }, set: { v in
                         if v != 0 && !owned { shopOpen = true; return }
                         motion = v == 0 ? nil : v
                     }), idPrefix: idPrefix, minimum: 96)
            Text("editor.motion.note").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .sheet(isPresented: $shopOpen) { ShopView(focus: "bulletfx") }
    }
}
