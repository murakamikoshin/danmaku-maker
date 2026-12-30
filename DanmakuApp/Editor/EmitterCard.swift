import SwiftUI
import DanmakuCore

/// 発射間隔のスライダーの目盛り。0.05〜2 秒は 0.05 秒きざみ(40 段)、2.5〜15 秒は 0.5 秒きざみ(26 段)。計算の値は秒のまま
enum IntervalScale {
    static let fineSteps = 40
    static let maxIndex = fineSteps + 25   // 2.5 秒 〜 15 秒

    static func seconds(_ index: Int) -> Double {
        let i = min(max(index, 0), maxIndex)
        let v = i < fineSteps ? Double(i + 1) * 0.05 : 2.0 + Double(i - fineSteps + 1) * 0.5
        return (v * 100).rounded() / 100
    }

    /// 一番近い目盛り
    static func index(_ s: Double) -> Int {
        let v = min(max(s.isFinite ? s : 1, Emitter.minInterval), Emitter.maxInterval)
        if v <= 2 { return min(fineSteps - 1, max(0, Int((v / 0.05).rounded()) - 1)) }
        return min(maxIndex, fineSteps - 1 + Int(((v - 2.0) / 0.5).rounded()))
    }

    static func label(_ s: Double) -> String { String(format: "%.2fs", s) }

    /// − / + で、0.01 秒ずつ動かす(範囲の中に収める)
    static func nudged(_ s: Double, by dir: Int) -> Double {
        let v = ((s * 100).rounded() + Double(dir)) / 100
        return min(max(v, Emitter.minInterval), Emitter.maxInterval)
    }
}

/// ボスの、撃つ段階の選択。「全部」か、第1〜第3段階から1つ・2つを選ぶ(3つ全部を選ぶと「全部」と同じ)
private struct PhaseChips: View {
    @Binding var code: Int
    let index: Int
    /// ボスの段階の数(3〜5)
    var count = 3

    var body: some View {
        let set = Emitter.phases(of: code)
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 8, alignment: .leading)], alignment: .leading, spacing: 8) {
            chip(L("phase.all"), selected: code == 0, id: "0") { code = 0 }
            ForEach(1...count, id: \.self) { n in
                chip(String(format: L("play.phase"), n), selected: set.contains(n), id: "\(n)") {
                    var next = set
                    if next.contains(n) { next.remove(n) } else { next.insert(n) }
                    code = Emitter.phaseCode(next, count: count)
                }
            }
        }
    }

    private func chip(_ title: String, selected: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button { gameTap(); withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { action() } } label: {
            Chip(title: title, selected: selected)
        }
        .buttonStyle(BounceButtonStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("emitter.phase.\(index).\(id)")
    }
}

struct EmitterCard: View {
    let index: Int
    @Binding var emitter: Emitter
    let isBoss: Bool
    /// ボスの段階の数(3〜5)。撃つ段階の選び方に使う
    var phaseCount = 3
    let look: PreviewLook
    /// 同じ場面の発射台(この発射台も含む。1.7.0 の「弾に乗せる」で、乗せる発射台を選ぶのに使う)
    var siblings: [Emitter] = []
    /// 「くわしく」のとき、発射位置・時間・段階・間隔・角度など、細かい設定も出す
    var advanced = true
    let duration: Int
    let canDelete: Bool
    let onDelete: () -> Void
    /// 畳んだ状態を外で持つとき(プレビューを画面の上に固定する画面)。持たなければ、カードの中で持つ
    var externalCollapsed: Binding<Bool>? = nil
    /// カードの中にプレビューを出すか(連戦の場面は、場面ごとのカードの中)
    var showPreview = true
    @State private var localCollapsed = false
    @Environment(\.emitterFold) private var fold
    private var collapsed: Bool {
        get { externalCollapsed?.wrappedValue ?? localCollapsed }
        nonmutating set { if let b = externalCollapsed { b.wrappedValue = newValue } else { localCollapsed = newValue } }
    }

    @ObservedObject private var clipboard = EmitterClipboard.shared
    @Environment(\.editorScroller) private var scroller
    /// パターン欄の目印(選んだあと、ここへスクロールし直す)
    @State private var patternAnchor = UUID()
    /// 「くわしく」で増える設定のすぐ上の行(「もっと細かく設定する」を押したあと、ここへ戻す)
    @State private var moreAnchor = UUID()
    /// エディタの一番上の「かんたん / くわしく」と同じ設定(EditorView と同じ名前)
    @AppStorage("editor.advanced.v1") private var editorAdvanced = false
    @State private var confirmReset = false
    /// 項目ごとのロックを選んでいるところか(1.7.0)
    @State private var lockEditing = false

    /// カード全体を畳む(位置の設定などを探しやすくする)と、パターンの一覧を開いているか
    @State private var patternOpen = false
    /// 持っていないパターンを押したときに開くショップ(開く先の商品のカード)。一覧の外のカード全体で持つ
    @State private var shopFocus: ShopFocus?
    @EnvironmentObject private var cosmetics: CosmeticsStore
    struct ShopFocus: Identifiable { let id: String }

    /// 位置を選ばないパターン(画面の端や四隅などから出る)
    private var positionless: Bool { emitter.isPositionless }

    /// 狙い方(1.3.0): 自機狙い・固定(真下)・ランダム(月ごとに変わる)。自機を見ないパターン(雨など)は「毎回同じ / ランダム」
    private var aimPicker: some View {
        let full = emitter.aimSupport == .full
        let items: [(Int, String)] = full
            ? [(0, L("editor.aim.player")), (1, L("editor.aim.fixed")), (2, L("editor.aim.random"))]
            : [(0, L("editor.aim.same")), (2, L("editor.aim.random"))]
        return VStack(alignment: .leading, spacing: 6) {
            // 自機を見ないパターン(雨など)は、狙いではなく「散らばり方」として出す(同じ欄に別の意味の言葉が出て紛らわしくないように)
            Text(full ? "editor.aim.label" : "editor.aim.label.scatter").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary)
            ChipGrid(items: items, selection: Binding(get: { emitter.aim ?? 0 }, set: { emitter.aim = $0 == 0 ? nil : $0 }),
                     idPrefix: "emitter.aim.\(index)", minimum: 96)
            if emitter.aim == 1 {
                Text(emitter.canRotate ? "editor.aim.help.fixed.rotate" : "editor.aim.help.fixed")
                    .font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            } else if emitter.aim == 2 {
                Text("editor.aim.help.random").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                HStack(spacing: 8) {
                    bulletBadge
                    VStack(alignment: .leading, spacing: 0) {
                        Text(String(format: L("editor.emitter"), index + 1)).font(.display(14)).foregroundStyle(GameStyle.yellow)
                        if collapsed, let nm = emitter.nm, !nm.isEmpty {
                            Text(nm).font(.system(size: 12, weight: .heavy)).foregroundStyle(GameStyle.text).lineLimit(1)
                        }
                    }
                }
                Spacer()
                Button { gameTap(); withAnimation(.easeInOut(duration: 0.2)) { collapsed.toggle() } } label: {
                    Image(systemName: collapsed ? "chevron.down.circle.fill" : "chevron.up.circle.fill")
                        .font(.system(size: 22)).foregroundStyle(GameStyle.text.opacity(0.6))
                        .frame(width: 44, height: 44).contentShape(Rectangle())   // 押せる範囲は 44pt
                }
                .buttonStyle(BounceButtonStyle())
                .accessibilityLabel(Text(collapsed ? "a11y.expand" : "a11y.collapse"))
                .accessibilityIdentifier("emitter.collapse.\(index)")
                // コピー(ほかの発射台・場面・ステージへ貼り付けられる)と、初期値に戻す
                Menu {
                    Button { gameTap(); clipboard.emitter = emitter } label: { Label("editor.copy", systemImage: "doc.on.doc") }
                    Button { gameTap(); lockEditing = false; emitter.toggleLock(Emitter.lockAll) } label: {
                        Label(emitter.isLocked ? "editor.lock.off" : "editor.lock.all", systemImage: emitter.isLocked ? "lock.open.fill" : "lock.fill")
                    }
                    if !emitter.isLocked {
                        Button { gameTap(); collapsed = false; lockEditing.toggle() } label: { Label("editor.lock.items", systemImage: "lock.rectangle.stack") }
                        Button(role: .destructive) { confirmReset = true } label: { Label("editor.reset.all", systemImage: "arrow.counterclockwise") }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle.fill")
                        .font(.system(size: 22)).foregroundStyle(GameStyle.text.opacity(0.6))
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .accessibilityLabel(Text("editor.emitter.menu"))
                .accessibilityIdentifier("emitter.menu.\(index)")
                if canDelete && !emitter.isLocked {
                    Button { gameTap(); onDelete() } label: {
                        Label("editor.delete", systemImage: "trash.fill").font(.system(size: 12, weight: .heavy))
                            .foregroundStyle(GameStyle.pinkColor)
                            .padding(.vertical, 6).padding(.horizontal, 10)
                            .background(GameStyle.pinkColor.opacity(0.15), in: PixelRect(cornerRadius: 8))
                    }
                    .buttonStyle(BounceButtonStyle())
                    .accessibilityIdentifier("emitter.delete.\(index)")
                }
            }
            if collapsed {
                // 畳んだときは、1行の要約だけ
                // 竜王の大技は数を使わないので、数は出さない
                Text("\(L("pattern.\(emitter.t.rawValue)")) · \(String(format: "%.2fs", emitter.i))" + (isDragonMove ? "" : " · \(emitter.c)"))
                    .font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
            }
            if !collapsed {
            if showPreview { EmitterPreview(emitter: emitter, carrier: carrier, isBoss: isBoss, look: look.inPhase(emitter.ph)) }
            lockBanner
            Group {
            // 発射台の名前(1.5.2。自分用のメモ。一覧と、畳んだカードに出る)
            TextField("", text: Binding(get: { emitter.nm ?? "" }, set: { v in
                let cut = String(v.replacingOccurrences(of: "\n", with: " ").prefix(Emitter.maxMemo))
                emitter.nm = cut.isEmpty ? nil : cut
            }), prompt: Text("editor.emitter.memo"))
                .textFieldStyle(.plain).font(.system(size: 13, weight: .semibold))
                .padding(.vertical, 8).padding(.horizontal, 10)
                .background(GameStyle.panelHi, in: PixelRect(cornerRadius: 8))
                .accessibilityIdentifier("emitter.memo.\(index)")

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("editor.pattern").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary)
                    Spacer()
                    // 一覧は大きいので、選んだら畳む。いまのパターンだけを見せて、下の設定に早く行けるようにする
                    Button { gameTap(); withAnimation(.easeInOut(duration: 0.2)) { patternOpen.toggle() } } label: {
                        HStack(spacing: 4) {
                            Text(L("pattern.\(emitter.t.rawValue)")).font(.system(size: 13, weight: .heavy)).foregroundStyle(GameStyle.text)
                            Image(systemName: patternOpen ? "chevron.up" : "chevron.down").font(.system(size: 11, weight: .bold)).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 5).padding(.horizontal, 10)
                        .background(GameStyle.panelHi, in: PixelRect(cornerRadius: 8))
                    }
                    .buttonStyle(BounceButtonStyle())
                    .accessibilityIdentifier("emitter.pattern.toggle.\(index)")
                }
                .id(patternAnchor)
                if patternOpen {
                    PatternTiles(selection: Binding(get: { emitter.t }, set: { choosePattern($0) }), index: index, character: isBoss ? BossCharacter.of(look: look.bossLook) : nil,
                                 onLocked: { shopFocus = ShopFocus(id: $0) }, emitter: $emitter)
                }
            }

            if !isDragonMove {
            VStack(alignment: .leading, spacing: 6) {
                Text("editor.color.label").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary)
                ColorSwatches(selection: $emitter.k, index: index, theme: look.bullets)
            }
            .modifier(lock("k"))
            }

            if emitter.aimSupport != .none { aimPicker.modifier(lock("aim")) }

            if !isDragonMove {
                // 弾の形: 標準(パターンごとの形) / くの字(ブーメラン) / 丸 / 棒(細長いカプセル)。見た目だけ(当たる範囲は同じ)。
                // 発射台ごとに見た目を変えられるよう、「かんたん」でも出す
                VStack(alignment: .leading, spacing: 6) {
                    Text("editor.shape.label").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary)
                    ChipGrid(items: [(0, L("editor.shape.auto")), (1, L("editor.shape.hook")), (2, L("editor.shape.round")), (3, L("editor.shape.bar"))],
                             selection: Binding(get: { emitter.sh ?? 0 }, set: { emitter.sh = $0 == 0 ? nil : $0 }),
                             idPrefix: "emitter.shape.\(index)", minimum: 72)
                }
                .modifier(lock("sh"))
                if !Emitter.beamPatterns.contains(emitter.t) { fxSection.modifier(lock("fx")) }
                rideSection
            }

            if emitter.t == .sideL || emitter.t == .sideR {
                // 左から・右からの、弾が出る高さ(1.4.2)。標準は画面の上から 78% まで(画面の下までは届かない)
                VStack(alignment: .leading, spacing: 6) {
                    Text("editor.height.label").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary)
                    ChipGrid(items: [(0, L("editor.height.standard")), (1, L("editor.height.full")), (2, L("editor.height.lower"))],
                             selection: Binding(get: { emitter.yr ?? 0 }, set: { emitter.yr = $0 == 0 ? nil : $0 }),
                             idPrefix: "emitter.height.\(index)", minimum: 96)
                }
            }

            if isDragonMove {
                // 竜王の技: 弾の形・撃つ場所・向きは決まっている。選べるのは、出す段階と間隔だけ。
                // ほかに選ぶものが無いので、段階は「かんたん」でも出す(「くわしく」の奥にあって、見つからなかった)
                VStack(alignment: .leading, spacing: 6) {
                    Text("editor.phase").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary)
                    PhaseChips(code: $emitter.ph, index: index, count: phaseCount)
                    Text("editor.phase.note").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            } else if advanced {
                if isBoss {
                    if carrier == nil { bossOriginSection.modifier(lock("pos")) }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("editor.phase").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary)
                        PhaseChips(code: $emitter.ph, index: index, count: phaseCount)
                        Text("editor.phase.note").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    .modifier(lock("time"))
                    bossStartRow
                } else {
                    if carrier == nil { placeSection }
                    SliderRow(label: "editor.start", value: $emitter.s, range: 0...Double(duration), step: 0.5, typeStep: 0.01) { String(format: "%g%@", $0, L("unit.s")) }
                    SliderRow(label: "editor.end", value: Binding(get: { min(emitter.e, Double(duration)) }, set: { emitter.e = $0 }),
                              range: 0...Double(duration), step: 0.5, typeStep: 0.01) { $0 >= Double(duration) ? L("editor.until.end") : String(format: "%g%@", $0, L("unit.s")) }
                }
            } else if carrier != nil {
                // 弾に乗る発射台(1.7.0)は、場所を自分では決めない(乗せている弾の位置から撃つ)
                if isBoss { bossStartRow }
            } else if isBoss && !positionless {
                // かんたん(1.6.4): ボス戦でも、弾を出す場所(ボスの位置 / 好きな場所)を選べるようにする。
                // 「くわしく」の奥にしかなく、見つけられずに「発射位置の設定が無くなった」と要望が来た(2026-12-19)
                bossOriginSection.modifier(lock("pos"))
                bossStartRow
            } else if isBoss {
                bossStartRow
            } else if !isBoss && !positionless {
                // かんたん: 生き残りの発射台は、位置だけ選べる(時間は、最初から最後まで)
                placeSection
            }
            // 間隔: 2 秒までは 0.05 秒きざみ(これまでと同じ)、それより先は 0.5 秒きざみで 15 秒まで(1本のスライダーのまま)
            // − / + で 0.01 秒ずつ細かく決められる(スライダーの目盛りの間の値も使える)
            SliderRow(label: "editor.interval", value: Binding(get: { Double(IntervalScale.index(emitter.i)) }, set: { emitter.i = IntervalScale.seconds(Int($0)) }),
                      range: 0...Double(IntervalScale.maxIndex), step: 1,
                      nudge: { emitter.i = IntervalScale.nudged(emitter.i, by: $0) },
                      onReset: resetter(abs(emitter.i - defaults.i) > 0.001) { emitter.i = defaults.i },
                      typedValue: emitter.i, onType: { emitter.i = IntervalScale.nudged($0, by: 0) }) { _ in IntervalScale.label(emitter.i) }
                .modifier(lock("i"))
            if isDragonMove {
                Text(emitter.t.sheepMove != nil ? "editor.sheep.interval.note" : "editor.dragon.interval.note").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            } else {
            SliderRow(label: "editor.count", value: Binding(get: { Double(emitter.c) }, set: { emitter.c = Int($0) }), range: 1...Double(Emitter.maxCount), step: 1,
                      onReset: resetter(emitter.c != defaults.c) { emitter.c = defaults.c }) { String(Int($0)) }
                .modifier(lock("c"))
            // 速さ: スライダーは 0.1 きざみ、− / + で 0.01 ずつ(1.5.2。以前は 0.25 きざみだけ)
            // 速さ: 1.5.4 から 0.1 まで遅くできる(1 より遅い弾は、新しい版でだけ遊べる)
            SliderRow(label: "editor.speed", value: Binding(get: { emitter.v }, set: { emitter.v = ($0 * 100).rounded() / 100 }), range: Emitter.speedRange, step: 0.1,
                      nudge: { emitter.v = min(Emitter.speedRange.upperBound, max(Emitter.speedRange.lowerBound, ((emitter.v * 100).rounded() + Double($0)) / 100)) },
                      onReset: resetter(abs(emitter.v - defaults.v) > 0.001) { emitter.v = defaults.v }, typeStep: 0.01) { String(format: "%.2f", $0) }
                .modifier(lock("v"))
            // 向き: スライダーは 15° きざみ、− / + で 1° ずつ
            SliderRow(label: "editor.rotate", value: Binding(get: { Double(emitter.a) }, set: { emitter.a = Int($0) }),
                      range: -180...180, step: 15, disabled: !emitter.canRotate,
                      nudge: { emitter.a = min(180, max(-180, emitter.a + $0)) },
                      onReset: resetter(emitter.a != 0) { emitter.a = 0 }, typeStep: 1) { "\(Int($0))°" }
                .modifier(lock("a"))
            // 左右反転(線対称): 発射位置・向き・回る向きを、画面の左右で反転して撃つ。
            // 向きの設定のすぐ下に置く(「くわしく」の奥の、弾の形と撃つ場所のあいだにあって、見つけにくかった)
            HStack {
                Image(systemName: "arrow.left.and.right.righttriangle.left.righttriangle.right").font(.system(size: 13, weight: .heavy)).foregroundStyle(GameStyle.pinkColor)
                Text("editor.mirror").font(.system(size: 14, weight: .heavy)).foregroundStyle(GameStyle.text)
                Spacer()
                GameToggle(isOn: Binding(get: { emitter.mir == 1 }, set: { emitter.mir = $0 ? 1 : nil }))
            }
            .accessibilityIdentifier("emitter.mirror.\(index)")
            // 逆再生(1.5.4): 弾が画面の端から、発射台へ戻ってきて消える
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Image(systemName: "backward.fill").font(.system(size: 13, weight: .heavy)).foregroundStyle(GameStyle.pinkColor)
                    Text("editor.reverse").font(.system(size: 14, weight: .heavy)).foregroundStyle(GameStyle.text)
                    Spacer()
                    GameToggle(isOn: Binding(get: { emitter.rv == 1 }, set: { emitter.rv = $0 ? 1 : nil }))
                }
                if emitter.rv == 1 {
                    Text("editor.reverse.note").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityIdentifier("emitter.reverse.\(index)")
            // 光線の予告・照射の秒数(1.5.2): 光線を撃つパターンだけ
            if Emitter.beamPatterns.contains(emitter.t) {
                // 光線の太さ(1.7.0): 当たる広さも同じ倍率で変わる
                SliderRow(label: "editor.beam.width", value: Binding(get: { Double(emitter.bw ?? 100) }, set: { emitter.bw = Emitter.sanitizedBeamWidth(Int($0)) }),
                          range: Double(Emitter.beamWidthRange.lowerBound)...Double(Emitter.beamWidthRange.upperBound), step: 10,
                          nudge: { emitter.bw = Emitter.sanitizedBeamWidth((emitter.bw ?? 100) + $0 * 10) },
                          onReset: resetter(emitter.bw != nil) { emitter.bw = nil }) { "\(Int($0))%" }
                    .modifier(lock("beam"))
                    .accessibilityIdentifier("emitter.beam.width.\(index)")
                SliderRow(label: "editor.beam.charge", value: Binding(get: { emitter.bc ?? DanmakuConfig.beamCharge }, set: { emitter.bc = Emitter.sanitizedBeamCharge($0) }),
                          range: Emitter.beamChargeRange, step: 0.1,
                          nudge: { emitter.bc = Emitter.sanitizedBeamCharge((emitter.bc ?? DanmakuConfig.beamCharge) + Double($0) * 0.1) },
                          onReset: resetter(emitter.bc != nil) { emitter.bc = nil }) { String(format: "%.1f%@", $0, L("unit.s")) }
                SliderRow(label: "editor.beam.fire", value: Binding(get: { emitter.bf ?? DanmakuConfig.beamFire }, set: { emitter.bf = Emitter.sanitizedBeamFire($0) }),
                          range: Emitter.beamFireRange, step: 0.1,
                          nudge: { emitter.bf = Emitter.sanitizedBeamFire((emitter.bf ?? DanmakuConfig.beamFire) + Double($0) * 0.1) },
                          onReset: resetter(emitter.bf != nil) { emitter.bf = nil }) { emitter.bf == nil ? L("editor.beam.fire.auto") : String(format: "%.1f%@", $0, L("unit.s")) }
                Text("editor.beam.note").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            // 弾の大きさ(1.5.1): 当たる広さ・光線の太さも同じ倍率で変わる(見た目だけではない)
            SliderRow(label: "editor.size", value: Binding(get: { Double(emitter.sz ?? 100) }, set: { emitter.sz = Emitter.sanitizedSize(Int($0)) }),
                      range: Double(Emitter.sizeRange.lowerBound)...Double(Emitter.sizeRange.upperBound), step: Double(Emitter.sizeStep),
                      onReset: resetter(emitter.sz != nil) { emitter.sz = nil }) { "\(Int($0))%" }
                .modifier(lock("sz"))
                .id(moreAnchor)
            settings163
            if advanced { newSettings }
            if advanced {
                // 発射位置をずらす(1.5.1): 撃つたびに、ボスの位置(決めた場所)のまわりでランダムにずらす
                SliderRow(label: "editor.jitter", value: Binding(get: { Double(emitter.jr ?? 0) }, set: { emitter.jr = Emitter.sanitizedJitter(Int($0)) }),
                          range: 0...Double(Emitter.jitterRange.upperBound), step: 10, disabled: positionless,
                          onReset: resetter(emitter.jr != nil) { emitter.jr = nil }) { $0 < 1 ? L("editor.jitter.off") : "±\(Int($0))px" }
                // 画面の外でも消さない(1.5.1): 曲がって戻ってくる弾のため。画面の端から少し離れるまで残す
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Image(systemName: "arrow.uturn.backward.circle").font(.system(size: 13, weight: .heavy)).foregroundStyle(GameStyle.pinkColor)
                        Text("editor.offscreen").font(.system(size: 14, weight: .heavy)).foregroundStyle(GameStyle.text)
                        Spacer()
                        GameToggle(isOn: Binding(get: { emitter.om == 1 }, set: { emitter.om = $0 ? 1 : nil }))
                    }
                    Text("editor.offscreen.note").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityIdentifier("emitter.offscreen.\(index)")
                SliderRow(label: angleLabel, value: $emitter.r, range: -90...90, step: 1, disabled: [.rain, .heart, .lightning, .carpetBomb, .pincer, .whirlwind, .trackLaser, .encircle, .slideLaser, .uprising, .constellation, .needleRain, .twinBeam].contains(emitter.t),
                          nudge: { emitter.r = min(90, max(-90, emitter.r.rounded() + Double($0))) },
                          onReset: resetter(abs(emitter.r - defaults.r) > 0.001) { emitter.r = defaults.r }) { "\(Int($0))" + (emitter.t == .kitsuneTorii || emitter.t == .reaperDeadline || emitter.t == .zoneRain ? "px" : "°") }
                    .modifier(lock("r"))
            }
            }   // if !isDragonMove
            }
            .allowsHitTesting(!emitter.isLocked).opacity(emitter.isLocked ? 0.5 : 1)
            // 「かんたん」のとき: 細かい設定がまだあることを、カードの一番下で知らせる(1.7.4。「発射位置・広がりの設定が無くなった」という問い合わせが2回来た)。
            // 竜王の大技は「くわしく」にしても増える設定がないので、出さない
            if !advanced && !isDragonMove { moreSettingsButton }
            }   // if !collapsed
        }
        .padding(14)
        .background(GameStyle.panel, in: PixelRect(cornerRadius: 18))
        .overlay(PixelRect(cornerRadius: 18).stroke(GameStyle.edge))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("emitter.card.\(index)")
        .sheet(item: $shopFocus) { ShopView(focus: $0.id) }
        .onChange(of: fold) { f in if externalCollapsed == nil { localCollapsed = f.collapsed } }
        .gameDialog("editor.reset.title", isPresented: $confirmReset, message: "editor.reset.message") {
            [GameDialogAction(title: "editor.reset.do", role: .destructive) { withAnimation(.easeInOut(duration: 0.2)) { emitter.resetSettings() } }, .cancel()]
        }
    }

    /// 「もっと細かく設定する」: 「くわしく」に切り替える。上のほうにも欄が増えて画面がずれるので、増えた設定が見える場所へ戻す
    private var moreSettingsButton: some View {
        Button {
            gameTap()
            editorAdvanced = true
            DispatchQueue.main.async { scroller?.scrollTo(moreAnchor, anchor: UnitPoint(x: 0.5, y: 0.4)) }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "slider.horizontal.3").font(.system(size: 15, weight: .heavy))
                VStack(alignment: .leading, spacing: 2) {
                    Text("editor.more").font(.system(size: 13, weight: .heavy))
                    Text("editor.more.note").font(.caption2).foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "chevron.down").font(.system(size: 12, weight: .heavy))
            }
            .foregroundStyle(GameStyle.yellow)
            .padding(12)
            .background(GameStyle.yellow.opacity(0.12), in: PixelRect(cornerRadius: 12))
        }
        .buttonStyle(BounceButtonStyle())
        .accessibilityIdentifier("emitter.more.\(index)")
    }

    /// パターンを選ぶ。縦に長い一覧が畳まれる(竜王の技なら下の設定も消える)ので、そのままだとページが短くなって、
    /// 画面がずっと下へ飛んでいた。畳むのと同時に、このカードのパターン欄が画面の上のほう(固定のプレビューの下)に来るよう戻す
    private func choosePattern(_ t: Pattern) {
        withAnimation(.easeInOut(duration: 0.2)) {
            emitter.changePattern(to: t)
            patternOpen = false
            scroller?.scrollTo(patternAnchor, anchor: UnitPoint(x: 0.5, y: 0.4))
        }
    }

    /// このパターンの初期値(間隔・数・速さ・角度)。「初期値に戻す」に使う
    private var defaults: Emitter { Emitter.make(emitter.t, end: emitter.e) }
    /// 値が初期値と違えば、戻すボタンの動作を返す
    private func resetter(_ changed: Bool, _ action: @escaping () -> Void) -> (() -> Void)? { changed ? action : nil }

    /// 竜王の技(本体が動く・範囲攻撃。数・速さ・向きなどは使わない)
    private var isDragonMove: Bool { emitter.t.isGiantMove }

    /// ボス戦の、弾を出す場所(ボスの位置 / 好きな場所)と、好きな場所のときの X・Y・発射台の動き
    @ViewBuilder private var bossOriginSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("editor.origin").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary)
            ChipGrid(items: [(0, L("editor.origin.boss")), (1, L("editor.origin.point"))],
                     selection: Binding(get: { emitter.p }, set: { choosePoint($0) }), idPrefix: "emitter.origin.\(index)", minimum: 110)
            if emitter.firesFromPoint {
                Text("editor.origin.point.note").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        if emitter.firesFromPoint && !positionless {
            SliderRow(label: "editor.x", value: $emitter.x, range: 0...1, step: 0.05, typeStep: 0.01, typeScale: 100) { "\(Int(($0 * 100).rounded()))%" }
            SliderRow(label: "editor.y", value: $emitter.y, range: 0...Emitter.maxY, step: 0.05, typeStep: 0.01, typeScale: 100) { "\(Int(($0 * 100).rounded()))%" }
            moveSection
        }
    }

    /// 位置(X・Y)と発射台の動き(生き残りの発射台)
    @ViewBuilder private var placeSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SliderRow(label: "editor.x", value: $emitter.x, range: 0...1, step: 0.05, disabled: positionless, typeStep: 0.01, typeScale: 100) { "\(Int(($0 * 100).rounded()))%" }
            SliderRow(label: "editor.y", value: $emitter.y, range: 0...Emitter.maxY, step: 0.05, disabled: positionless, typeStep: 0.01, typeScale: 100) { "\(Int(($0 * 100).rounded()))%" }
            if !positionless { moveSection }
        }
        .modifier(lock("pos"))
    }

    // MARK: 1.7.0

    /// 項目ごとのロック。選んでいる間は、行を押すとロックを切り替える。ロックした行は触れない(パターンを変えても・初期値に戻しても残る)
    private func lock(_ key: String) -> LockRow {
        LockRow(locked: emitter.isLocked(key), editing: lockEditing && !emitter.isLocked, id: "emitter.lock.\(index).\(key)") { emitter.toggleLock(key) }
    }

    /// ロック中の知らせと、解除・終わるボタン
    @ViewBuilder private var lockBanner: some View {
        if emitter.isLocked || lockEditing {
            HStack(spacing: 10) {
                Image(systemName: "lock.fill").font(.system(size: 14, weight: .heavy))
                Text(emitter.isLocked ? "editor.lock.on" : "editor.lock.pick").font(.system(size: 12, weight: .heavy)).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Button {
                    gameTap()
                    if emitter.isLocked { emitter.toggleLock(Emitter.lockAll) } else { lockEditing = false }
                } label: { Chip(title: L(emitter.isLocked ? "editor.lock.off" : "editor.lock.done"), selected: true) }
                    .buttonStyle(BounceButtonStyle())
                    .accessibilityIdentifier("emitter.lock.close.\(index)")
            }
            .foregroundStyle(GameStyle.yellow)
            .padding(10)
            .background(GameStyle.yellow.opacity(0.12), in: PixelRect(cornerRadius: 10))
        }
    }

    /// ボス戦の撃ち始め(段階が始まってから何秒後に撃つか)
    private var bossStartRow: some View {
        VStack(alignment: .leading, spacing: 2) {
            SliderRow(label: "editor.bossstart", value: Binding(get: { emitter.bs ?? 0 }, set: { emitter.bs = Emitter.sanitizedBossStart($0) }),
                      range: Emitter.bossStartRange, step: 0.5,
                      nudge: { emitter.bs = Emitter.sanitizedBossStart((emitter.bs ?? 0) + Double($0) * 0.5) },
                      onReset: resetter(emitter.bs != nil) { emitter.bs = nil }) { $0 < 0.5 ? L("editor.bossstart.now") : String(format: "%g%@", $0, L("unit.s")) }
            Text("editor.bossstart.note").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .modifier(lock("time"))
        .accessibilityIdentifier("emitter.bossstart.\(index)")
    }

    /// この発射台を弾に乗せている発射台(1.7.0)。設定が効かない組み合わせなら nil(Emitter.fixedRiders と同じ決まり)
    private var carrier: Emitter? { emitter.carrier(in: siblings, index: index) }

    /// 発射台から発射台(1.7.0。有料): ほかの発射台の弾に乗せて、その弾から撃つ
    @ViewBuilder private var rideSection: some View {
        if Emitter.canRide(emitter.t) {
            let owned = cosmetics.ownership.hasCarrier
            let choices = siblings.indices.filter { $0 != index && siblings[$0].cr == nil && Emitter.canCarry(siblings[$0].t) }
            // ほかの発射台を乗せている発射台は、自分は乗れない(1段だけ)
            let carrying = siblings.indices.contains { $0 != index && siblings[$0].cr == index + 1 }
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 5) {
                    Text("editor.ride").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary)
                    if !owned { Image(systemName: "lock.fill").font(.system(size: 10, weight: .heavy)).foregroundStyle(GameStyle.yellow) }
                }
                if carrying {
                    Text("editor.ride.carrying").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                } else if choices.isEmpty {
                    Text("editor.ride.need").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                } else {
                    ChipGrid(items: [(0, L("editor.ride.none"))] + choices.map { ($0 + 1, String(format: L("editor.emitter"), $0 + 1)) },
                             selection: Binding(get: { carrier == nil ? 0 : (emitter.cr ?? 0) }, set: { n in
                                 if n != 0 && !owned && emitter.cr == nil { shopFocus = ShopFocus(id: "carrier"); return }
                                 ride(n)
                             }), idPrefix: "emitter.ride.\(index)", minimum: 96)
                    Text(carrier == nil ? "editor.ride.note" : "editor.ride.on").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            .modifier(lock("ride"))
        }
    }

    private func ride(_ n: Int) {
        guard n > 0 else { emitter.cr = nil; return }
        var m = emitter
        m.cr = n
        // 場所と動きは、乗せている弾で決まる
        m.p = 0; m.mv = nil; m.mw = nil; m.mt = nil; m.mr = nil; m.ma = nil; m.fo = nil
        emitter = m
    }

    /// 弾の演出(1.7.0。有料): 回転・光の尾・色の変化・脈打つ光・出現の演出。いくつでも重ねられる(尾は、短め・長めのどちらか)
    private var fxSection: some View {
        let owned = cosmetics.ownership.hasBulletFx
        let fx = BulletFx(rawValue: emitter.fx ?? 0)
        let items: [(BulletFx, String)] = [(.spin, "spin"), (.shortTail, "tail.short"), (.longTail, "tail.long"), (.hue, "hue"), (.pulse, "pulse"), (.birth, "birth")]
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Text("editor.fx").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary)
                if !owned { Image(systemName: "lock.fill").font(.system(size: 10, weight: .heavy)).foregroundStyle(GameStyle.yellow) }
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8, alignment: .leading)], alignment: .leading, spacing: 8) {
                ForEach(items, id: \.1) { f, key in
                    let on = fx.contains(f)
                    Button {
                        gameTap()
                        if !on && !owned { shopFocus = ShopFocus(id: "bulletfx"); return }
                        var next = fx
                        if on { next.remove(f) } else {
                            if f == .shortTail { next.remove(.longTail) }
                            if f == .longTail { next.remove(.shortTail) }
                            next.insert(f)
                        }
                        emitter.fx = next.isEmpty ? nil : next.rawValue
                    } label: { Chip(title: L("editor.fx.\(key)"), selected: on, fill: true) }
                    .buttonStyle(BounceButtonStyle())
                    .accessibilityAddTraits(on ? .isSelected : [])
                    .accessibilityIdentifier("emitter.fx.\(index).\(key)")
                }
            }
            Text("editor.fx.note").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    /// 発射台の動き(1.5.4): 動かない・左右・上下(無料)と、円・8の字・ジグザグ・自機を追う(買うと使える)。
    /// 持っていない動きを押すと、ショップの「発射台の動き」を開く
    @ViewBuilder private var moveSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("editor.move").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary)
            MoveChips(selection: Binding(get: { emitter.mv ?? 0 }, set: { v in
                emitter.mv = v == 0 ? nil : v
                if v == 0 { emitter.mw = nil; emitter.mt = nil }
                if v == 0 || v == EmitterMove.chase.rawValue { emitter.mr = nil; emitter.ma = nil }
            }), index: index, onLocked: { shopFocus = ShopFocus(id: "moves") })
            if let mv = emitter.move {
                SliderRow(label: "editor.move.width", value: Binding(get: { emitter.moveWidth }, set: { emitter.mw = Emitter.sanitizedMoveWidth(Int($0)) }),
                          range: Double(Emitter.moveWidthRange.lowerBound)...Double(Emitter.moveWidthRange.upperBound), step: 10,
                          onReset: resetter(emitter.mw != nil) { emitter.mw = nil }) { "\(Int($0))px" }
                SliderRow(label: LocalizedStringKey(mv == .chase ? "editor.move.chase" : "editor.move.period"), value: Binding(get: { emitter.movePeriod }, set: { emitter.mt = Emitter.sanitizedMovePeriod($0) }),
                          range: Emitter.movePeriodRange, step: 0.5,
                          onReset: resetter(emitter.mt != nil) { emitter.mt = nil }) { String(format: "%g%@", $0, L("unit.s")) }
                Text(LocalizedStringKey(mv == .chase ? "editor.move.chase.note" : mv == .spiral ? "editor.move.spiral.note" : "editor.move.note")).font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                if mv != .chase {
                    // 1.6.3: 向きを反対に(左右の往復なら左から)・動き始めの位置(円なら周り始めの角度)
                    toggleRow(icon: "arrow.left.arrow.right", title: "editor.move.reverse", isOn: Binding(get: { emitter.mr == 1 }, set: { emitter.mr = $0 ? 1 : nil }))
                        .accessibilityIdentifier("emitter.move.reverse.\(index)")
                    SliderRow(label: "editor.move.angle", value: Binding(get: { Double(emitter.ma ?? 0) }, set: { emitter.ma = Emitter.sanitizedMoveAngle(Int($0)) }),
                              range: 0...345, step: Double(Emitter.moveAngleStep),
                              nudge: { emitter.ma = Emitter.sanitizedMoveAngle((emitter.ma ?? 0) + $0 * Emitter.moveAngleStep) },
                              onReset: resetter(emitter.ma != nil) { emitter.ma = nil }) { "\(Int($0))°" }
                }
            }
        }
        .accessibilityIdentifier("emitter.move.\(index)")
    }

    /// 1.6.3 の設定: はじける数(分裂・地雷・近接信管など)、曲がり具合(うずまき玉など)、円の広さと、動く発射台についていく(衛星・つむじ風)
    @ViewBuilder private var settings163: some View {
        if Emitter.burstPatterns.contains(emitter.t) {
            SliderRow(label: "editor.burstcount", value: Binding(get: { Double(emitter.bk ?? Emitter.defaultBurstCount(emitter.t)) }, set: { emitter.bk = Emitter.sanitizedBurstCount(Int($0)) }),
                      range: Double(Emitter.burstCountRange.lowerBound)...Double(Emitter.burstCountRange.upperBound), step: 1,
                      nudge: { emitter.bk = Emitter.sanitizedBurstCount((emitter.bk ?? Emitter.defaultBurstCount(emitter.t)) + $0) },
                      onReset: resetter(emitter.bk != nil) { emitter.bk = nil }) { String(Int($0)) }
                .accessibilityIdentifier("emitter.burstcount.\(index)")
        }
        if Emitter.curvePatterns.contains(emitter.t) {
            SliderRow(label: "editor.curve", value: Binding(get: { Double(emitter.cv ?? 100) }, set: { emitter.cv = Emitter.sanitizedCurve(Int($0)) }),
                      range: Double(Emitter.curveRange.lowerBound)...Double(Emitter.curveRange.upperBound), step: 10,
                      nudge: { emitter.cv = Emitter.sanitizedCurve((emitter.cv ?? 100) + $0 * 10) },
                      onReset: resetter(emitter.cv != nil) { emitter.cv = nil }) { "\(Int($0))%" }
                .accessibilityIdentifier("emitter.curve.\(index)")
        }
        if Emitter.ringPatterns.contains(emitter.t) {
            SliderRow(label: "editor.ringsize", value: Binding(get: { Double(emitter.ow ?? 100) }, set: { emitter.ow = Emitter.sanitizedRingSize(Int($0)) }),
                      range: Double(Emitter.ringSizeRange.lowerBound)...Double(Emitter.ringSizeRange.upperBound), step: 10,
                      nudge: { emitter.ow = Emitter.sanitizedRingSize((emitter.ow ?? 100) + $0 * 10) },
                      onReset: resetter(emitter.ow != nil) { emitter.ow = nil }) { "\(Int($0))%" }
                .accessibilityIdentifier("emitter.ringsize.\(index)")
        }
        if emitter.t == .orbit {
            VStack(alignment: .leading, spacing: 2) {
                toggleRow(icon: "scope", title: "editor.orbit.follow", isOn: Binding(get: { emitter.fo == 1 }, set: { emitter.fo = $0 ? 1 : nil }))
                Text("editor.orbit.follow.note").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityIdentifier("emitter.orbit.follow.\(index)")
        }
    }

    /// 1.6.0 の設定: 撃つ・止めるのくり返し、下の端ではね返る、回復の弾(有料)、だんだん大きく・小さく(膨らむ泡を持つ人の特典)
    @ViewBuilder private var newSettings: some View {
        // 撃つ・止めるのくり返し
        VStack(alignment: .leading, spacing: 2) {
            toggleRow(icon: "playpause.fill", title: "editor.burst", isOn: Binding(get: { emitter.bn != nil }, set: { on in
                if on { emitter.bn = 2; emitter.bo = 2 } else { emitter.bn = nil; emitter.bo = nil }
            }))
            if let on = emitter.bn, let off = emitter.bo {
                SliderRow(label: "editor.burst.on", value: Binding(get: { on }, set: { v in setBurst(v, off) }), range: Emitter.burstRange, step: 0.5,
                          nudge: { setBurst(on + Double($0) * 0.5, off) }) { String(format: "%g%@", $0, L("unit.s")) }
                SliderRow(label: "editor.burst.off", value: Binding(get: { off }, set: { v in setBurst(on, v) }), range: Emitter.burstRange, step: 0.5,
                          nudge: { setBurst(on, off + Double($0) * 0.5) }) { String(format: "%g%@", $0, L("unit.s")) }
                Text("editor.burst.note").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityIdentifier("emitter.burst.\(index)")
        // はね返る弾が、下の端でもはね返る
        if Emitter.bouncePatterns.contains(emitter.t) {
            VStack(alignment: .leading, spacing: 2) {
                toggleRow(icon: "arrow.down.to.line", title: "editor.floorbounce", isOn: Binding(get: { emitter.bb == 1 }, set: { emitter.bb = $0 ? 1 : nil }))
                Text("editor.floorbounce.note").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityIdentifier("emitter.floorbounce.\(index)")
            // はね返る弾が、上の端でもはね返る(1.7.0)
            VStack(alignment: .leading, spacing: 2) {
                toggleRow(icon: "arrow.up.to.line", title: "editor.ceilbounce", isOn: Binding(get: { emitter.ub == 1 }, set: { emitter.ub = $0 ? 1 : nil }))
                Text("editor.ceilbounce.note").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityIdentifier("emitter.ceilbounce.\(index)")
        }
        // 回復の弾(有料。選んであれば外せる)
        if Emitter.healPatternOK(emitter.t) {
            let owned = cosmetics.ownership.hasHealShot
            VStack(alignment: .leading, spacing: 2) {
                toggleRow(icon: "cross.circle.fill", title: "editor.heal", locked: !owned && emitter.hl != 1,
                          isOn: Binding(get: { emitter.hl == 1 }, set: { on in
                              if on && !owned { shopFocus = ShopFocus(id: "extras"); return }
                              emitter.hl = on ? 1 : nil
                          }))
                Text("editor.heal.note").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityIdentifier("emitter.heal.\(index)")
        }
        // だんだん大きく・小さく(膨らむ泡を持つ人の特典)
        let growOwned = cosmetics.ownership.hasGrowSize
        VStack(alignment: .leading, spacing: 2) {
            toggleRow(icon: "arrow.up.left.and.arrow.down.right", title: "editor.grow", locked: !growOwned && emitter.gz == nil,
                      isOn: Binding(get: { emitter.gz != nil }, set: { on in
                          if on && !growOwned { shopFocus = ShopFocus(id: "patterns2"); return }
                          emitter.gz = on ? 200 : nil
                          if !on { emitter.gt = nil }
                      }))
            if let gz = emitter.gz {
                SliderRow(label: "editor.grow.size", value: Binding(get: { Double(gz) }, set: { emitter.gz = Emitter.sanitizedGrowSize(Int($0)) }),
                          range: Double(Emitter.growSizeRange.lowerBound)...Double(Emitter.growSizeRange.upperBound), step: 10,
                          nudge: { emitter.gz = Emitter.sanitizedGrowSize(gz + $0 * 10) }) { $0 < 1 ? L("editor.grow.vanish") : "\(Int($0))%" }
                SliderRow(label: "editor.grow.time", value: Binding(get: { emitter.growSeconds }, set: { emitter.gt = Emitter.sanitizedGrowTime($0) }),
                          range: Emitter.growTimeRange, step: 0.5,
                          nudge: { emitter.gt = Emitter.sanitizedGrowTime(emitter.growSeconds + Double($0) * 0.5) }) { String(format: "%g%@", $0, L("unit.s")) }
            }
            Text(growOwned ? "editor.grow.note" : "editor.grow.locked").font(.caption2).foregroundStyle(growOwned ? Color.secondary : GameStyle.yellow)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityIdentifier("emitter.grow.\(index)")
    }

    private func setBurst(_ on: Double, _ off: Double) {
        if let b = Emitter.sanitizedBurst(on, off) { emitter.bn = b.on; emitter.bo = b.off }
    }

    /// 1行のスイッチ(アイコン・名前)。locked なら錠を出す(押すとショップ)
    private func toggleRow(icon: String, title: LocalizedStringKey, locked: Bool = false, isOn: Binding<Bool>) -> some View {
        HStack {
            Image(systemName: icon).font(.system(size: 13, weight: .heavy)).foregroundStyle(GameStyle.pinkColor)
            Text(title).font(.system(size: 14, weight: .heavy)).foregroundStyle(GameStyle.text)
            if locked { Image(systemName: "lock.fill").font(.system(size: 11, weight: .heavy)).foregroundStyle(GameStyle.yellow) }
            Spacer()
            GameToggle(isOn: isOn)
        }
    }

    /// 撃つ場所を選ぶ。「好きな場所」にしたとき、場所がボスのすぐ近く(初期値のまま)なら、少し離して変わったことが分かるようにする
    private func choosePoint(_ p: Int) {
        emitter.p = p
        if p == 0 { emitter.mv = nil; emitter.mw = nil; emitter.mt = nil }   // ボスの位置から撃つときは、発射台は動かせない
        if p == 1 && abs(emitter.x - 0.5) < 0.08 && abs(emitter.y - 0.2) < 0.08 {
            emitter.x = 0.25; emitter.y = 0.35
        }
    }

    private var bulletBadge: some View {
        ZStack {
            Circle().fill(Color(Skin.of(look.bullets).bulletColors[min(max(emitter.k, 0), Emitter.lastColor)]))
            Circle().fill(Color.white).frame(width: 9, height: 9)
        }
        .frame(width: 22, height: 22)
    }

    private var angleLabel: LocalizedStringKey {
        switch emitter.t {
        case .ring, .spiral: return "angle.rotate"
        // 弾幕パック4(1.6.0)
        case .zoneRain: return "angle.band"
        case .pendulum: return "angle.swing"
        case .pinball, .trailDrop, .proximity: return "angle.spread"
        case .wrapShot, .stepShot: return "angle.rotate"
        case .encircle, .slideLaser, .uprising, .constellation: return "angle.none"
        // 弾幕パック5(1.7.0)
        case .needleRing, .needleSpiral: return "angle.rotate"
        case .needleChase, .wideBeam, .fanBeam: return "angle.spread"
        case .spinBeam: return "angle.swing"
        case .needleRain, .twinBeam: return "angle.none"
        case .radialLaser, .implode: return "angle.rotate"
        case .dashShot, .bounceBall, .needle, .blinkShot: return "angle.spread"
        case .lightning, .carpetBomb, .pincer, .whirlwind, .trackLaser: return "angle.none"
        case .aim, .corner: return "angle.spread"
        case .rain: return "angle.none"
        case .sweep: return "angle.swing"
        case .sideL, .sideR: return "angle.jitter"
        case .homing: return "angle.turn"
        case .flower, .star, .cross: return "angle.rotate"
        case .heart: return "angle.none"
        case .beam: return "angle.aimshift"
        case .accel, .bounce, .stopgo, .split: return "angle.spread"
        case .timed: return "angle.rotate"
        case .custom: return "angle.rotate"
        case .angelTwin: return "angle.rotate"
        case .angelParadise: return "angle.gap"
        case .angelFeather, .angelHalo, .angelCross: return "angle.none"
        case .iceCage, .iceIcicles, .iceBlizzard, .iceFreeze, .iceMirror: return "angle.none"
        case .witchAbyss, .witchBubbles, .witchTentacles, .witchMaelstrom, .witchInk: return "angle.none"
        case .hireSukui, .hireYoyo, .hireHanabi, .hireRipple, .hireKaiyu: return "angle.none"
        case .santaGift, .santaBell, .santaCane, .santaTree, .santaDelivery: return "angle.none"
        case .dragonWings, .dragonGeyser, .dragonClaw, .dragonTwister, .dragonJaws: return "angle.none"
        case .puniPoyon, .puniShower, .puniKorokoro, .puniPurupuru, .puniOsusowake: return "angle.none"
        case .mechLockOn, .mechMissiles, .mechGatling, .mechGrid, .mechOverload: return "angle.none"
        case .reaperDeadline: return "angle.gap"
        case .reaperScythe, .reaperSouls, .reaperChains, .reaperRiver: return "angle.none"
        case .kitsuneTorii: return "angle.gap"
        case .kitsuneLanterns, .kitsuneBarrier, .kitsuneSunshower, .kitsuneDance: return "angle.none"
        default:
            // 広告で解放するパターン: 形によって、角度の意味が違う
            guard let r = emitter.t.recipe else { return "angle.none" }
            switch r.mode {
            case 0: return r.spin == 0 ? "angle.none" : "angle.rotate"
            case 1: return r.fan < 0 ? "angle.none" : (r.fan > 0 ? "angle.none" : "angle.spread")
            default: return r.sweepAmp > 0 ? "angle.swing" : (r.fan == 0 ? "angle.spread" : "angle.none")
            }
        }
    }
}

/// ロックできる行(1.7.0)
private struct LockRow: ViewModifier {
    let locked: Bool
    let editing: Bool
    let id: String
    let toggle: () -> Void

    func body(content: Content) -> some View {
        content
            .allowsHitTesting(!locked && !editing)
            .opacity(locked ? 0.45 : editing ? 0.7 : 1)
            .overlay {
                if editing {
                    // 選んでいる間は、行ぜんぶが「ロックする・外す」のボタンになる
                    Button { gameTap(); toggle() } label: {
                        ZStack {
                            PixelRect(cornerRadius: 8).fill((locked ? GameStyle.yellow : Color.white).opacity(locked ? 0.16 : 0.05))
                            PixelRect(cornerRadius: 8).stroke(locked ? GameStyle.yellow : Color.white.opacity(0.3), lineWidth: 1.5)
                            Image(systemName: locked ? "lock.fill" : "lock.open").font(.system(size: 16, weight: .heavy))
                                .foregroundStyle(locked ? GameStyle.yellow : GameStyle.text.opacity(0.8))
                                .padding(6).background(GameStyle.night, in: Circle())
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(-4)
                    .accessibilityLabel(Text(locked ? "editor.lock.off" : "editor.lock.items"))
                    .accessibilityIdentifier(id)
                }
            }
            .overlay(alignment: .topLeading) {
                if locked && !editing {
                    Image(systemName: "lock.fill").font(.system(size: 9, weight: .heavy)).foregroundStyle(GameStyle.yellow).offset(x: -11, y: 0)
                }
            }
    }
}

extension Emitter {
    /// 場面の発射台 list の index 番目(自分)を、弾に乗せている発射台。効かない組み合わせなら nil(DanmakuCore の fixedRiders と同じ決まり)
    func carrier(in list: [Emitter], index: Int) -> Emitter? {
        guard let cr, cr >= 1, cr <= list.count, cr - 1 != index, list[cr - 1].cr == nil,
              Emitter.canCarry(list[cr - 1].t), Emitter.canRide(t) else { return nil }
        return list[cr - 1]
    }
}

/// エディタの縦スクロール(パターンを選んだあと、カードの位置へ戻すのに使う)
private struct EditorScrollerKey: EnvironmentKey { static let defaultValue: ScrollViewProxy? = nil }
extension EnvironmentValues {
    var editorScroller: ScrollViewProxy? {
        get { self[EditorScrollerKey.self] }
        set { self[EditorScrollerKey.self] = newValue }
    }
}

/// 弾の色の選択(ゲームの弾と同じ、色つきの円に白い芯)
private struct ColorSwatches: View {
    @Binding var selection: Int
    let index: Int
    let theme: Theme
    private var colors: [UIColor] { Skin.of(theme).bulletColors }

    var body: some View {
        // 9色は1行に入らない幅があるので、入らなければ折り返す
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 38), spacing: 4)], spacing: 10) {
            ForEach(Emitter.colorOrder, id: \.self) { j in
                let selected = selection == j
                Button {
                    gameTap()
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) { selection = j }
                } label: {
                    ZStack {
                        Circle().fill(Color(colors[j]))
                        // 黒っぽい暗い色(6つ目)は、ゲームと同じく明るい縁つき
                        if Skin.isDark(colors[j]) { Circle().stroke(Color(white: 0.85).opacity(0.9), lineWidth: 2) }
                        Circle().fill(Color.white).frame(width: 14, height: 14)
                    }
                    .frame(width: 30, height: 30)
                    .overlay(Circle().stroke(Color.white, lineWidth: selected ? 2.5 : 0).padding(-4))
                    .scaleEffect(selected ? 1.15 : 1)
                }
                .buttonStyle(BounceButtonStyle())
                .accessibilityLabel(Text(String(format: L("editor.color"), (Emitter.colorOrder.firstIndex(of: j) ?? j) + 1)))
                .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
                .accessibilityIdentifier("emitter.color.\(index).\(j)")
            }
        }
    }
}
