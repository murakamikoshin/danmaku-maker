import DanmakuCore
import SwiftUI

/// 弾幕作成モード(有料): 指で線を描くと、弾がその線の上を、描いた速さで進む弾幕になる。
/// 始めた場所が発射位置、線を描く速さが弾の速さ。作った弾幕は保存して、ステージ作りで選べる
struct PatternMakerView: View {
    @ObservedObject private var library = PatternLibrary.shared
    @Environment(\.dismiss) private var dismiss

    // 描いている途中の記録: (時刻, 位置)
    @State private var raw: [(t: TimeInterval, p: CGPoint)] = []
    @State private var drawing = false
    @State private var path: [Double] = []
    @State private var origin = CGPoint(x: 180, y: 60)   // 発射位置(論理px)
    @State private var copies = 6
    @State private var speed = 2.0
    @State private var name = ""
    @State private var editingID: UUID?
    @State private var message: LocalizedStringKey?
    /// 描いた軌道を左右反転しているか(反転ボタンを、選んだ状態の見た目にする)
    @State private var flipped = false
    /// 消す確認をしている、保存した弾幕
    @State private var deleting: CustomPattern?
    /// 指の使いみち(1.7.0): 線を描く / 描いた線の点をつかんで直す / 発射台を動かす
    private enum Tool: Hashable { case draw, bend, source }
    @State private var tool: Tool = .draw
    /// つかめる点(軌道の番号)と、選んでいる点
    @State private var handles: [Int] = []
    @State private var picked = 0
    /// つかみ始めたときの線と、発射台の位置(指を動かすたびに、ここから計算し直す)
    @State private var grabbed: (path: [Double], origin: CGPoint, at: CGPoint)?
    /// 1つ前に戻すための控え
    /// 描き始める前に線があったか(押しただけなら、その線に戻す)
    @State private var hadLine = false
    @State private var history: [(path: [Double], origin: CGPoint, handles: [Int])] = []
    @State private var engine = PatternDemoEngine(source: Point(x: 180, y: 60), player: Point(x: 180, y: 290), sweepPlayer: false)

    private let fieldW = PatternDemoEngine.fieldWidth, fieldH = PatternDemoEngine.fieldHeight
    /// 画面に出す描く範囲の大きさ(論理px)
    private var emitterForPreview: Emitter? {
        guard !path.isEmpty else { return nil }
        return Emitter(t: .custom, x: 0.5, y: 0.2, s: 0, e: 60, i: 1.2, c: copies, v: speed, r: 0, k: 0, path: path)
    }

    var body: some View {
        screenContent.hidesBannerWhileShown()
            #if DEBUG
            .onAppear {
                // 画面確認用: 線を1本入れて、直すところを開く
                if ProcessInfo.processInfo.arguments.contains("-maker-demo"), path.isEmpty {
                    path = (0..<40).flatMap { (n: Int) -> [Double] in
                        let u = Double(n), y: Double = 60 * sin(u / 6)
                        return [u * 5 - 100, y + u * 3]
                    }
                    handles = PathEdit.handles(count: 40); picked = 3; tool = .bend
                    path = PathEdit.shift(path, dx: 0, dy: -20)
                }
            }
            #endif
            .gameDialog("maker.delete.confirm", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } })) {
                guard let item = deleting else { return [.cancel()] }
                return [GameDialogAction(title: "editor.delete", role: .destructive) { library.delete(id: item.id) }, .cancel()]
            }
    }

    private var screenContent: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "maker.title") {
                RoundIconButton(systemImage: "xmark", label: "editor.close") { dismiss() }
            } trailing: { Color.clear.frame(width: 38, height: 38) }
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    GameTabs(items: [(Tool.draw, "maker.tool.draw"), (.bend, "maker.tool.bend"), (.source, "maker.tool.source")], selection: $tool, idPrefix: "maker.tool")
                    Text(hint).font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    canvas
                    if !path.isEmpty || !history.isEmpty { fixRow }
                    controls
                    savedList
                }
                .padding(16)
            }
        }
        .background(GameStyle.night.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    private var hint: LocalizedStringKey {
        switch tool {
        case .draw: return "maker.draw.hint"
        case .bend: return path.isEmpty ? "maker.tool.needline" : "maker.bend.hint"
        case .source: return path.isEmpty ? "maker.tool.needline" : "maker.source.hint"
        }
    }

    // MARK: 描いたあとに直す(1.7.0)

    /// 選んでいる点から次の点までの区間(最後の点なら、その手前の区間)
    private var section: (from: Int, to: Int)? {
        guard handles.count > 1 else { return nil }
        let k = min(picked, handles.count - 2)
        return (handles[k], handles[k + 1])
    }

    /// 1つ前に戻す・なめらかに・速さをそろえると、選んだ区間の速さ
    private var fixRow: some View {
        VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                fixButton("maker.undo", enabled: !history.isEmpty) { undo() }
                fixButton("maker.smooth", enabled: true) { change { PathEdit.smoothed($0) } }
                fixButton("maker.even", enabled: true) { change { PathEdit.evened($0) } }
            }
            if tool == .bend, let sec = section {
                stepRow(String(format: L("maker.section.speed"), Int(PathEdit.speed(path, from: sec.from, to: sec.to).rounded())),
                        minus: { retime(sec, faster: false) }, plus: { retime(sec, faster: true) },
                        canMinus: PathEdit.retimed(path, from: sec.from, to: sec.to, faster: false) != nil,
                        canPlus: PathEdit.retimed(path, from: sec.from, to: sec.to, faster: true) != nil)
                    .accessibilityIdentifier("maker.section.speed")
            }
        }
    }

    private func fixButton(_ key: String, enabled: Bool, _ run: @escaping () -> Void) -> some View {
        Button { gameTap(); run() } label: { Chip(title: L(key), selected: false, fill: true) }
            .buttonStyle(BounceButtonStyle()).disabled(!enabled).opacity(enabled ? 1 : 0.4)
            .accessibilityIdentifier(key)
    }

    private func remember() {
        history.append((path, origin, handles))
        if history.count > 30 { history.removeFirst() }
    }

    private func undo() {
        guard let h = history.popLast() else { return }
        path = h.path; handles = h.handles
        picked = min(picked, max(0, h.handles.count - 1))
        moveOrigin(h.origin)
        message = nil
    }

    private func change(_ edit: ([Double]) -> [Double]) {
        guard !path.isEmpty, let q = PathData.sanitized(edit(path)), q != path else { return }
        remember()
        path = q
        message = nil
    }

    private func retime(_ sec: (from: Int, to: Int), faster: Bool) {
        guard let r = PathEdit.retimed(path, from: sec.from, to: sec.to, faster: faster), let q = PathData.sanitized(r.path) else { return }
        remember()
        let d = r.to - sec.to
        path = q
        handles = handles.map { $0 >= sec.to ? $0 + d : $0 }   // うしろの点の番号も、増えた・減ったぶんずらす
        message = nil
    }

    private func moveOrigin(_ p: CGPoint) {
        origin = p
        engine.source = Point(x: Double(p.x), y: Double(p.y))
    }

    private func screenPoint(_ i: Int) -> CGPoint { CGPoint(x: origin.x + path[2 * i], y: origin.y + path[2 * i + 1]) }

    /// 直す・発射台を動かすときの、指の動き(p は論理px)
    private func dragEdit(_ p: CGPoint) {
        guard !path.isEmpty else { return }
        if grabbed == nil {
            if tool == .bend {
                // いちばん近い点をつかむ
                guard let k = handles.indices.min(by: { dist(screenPoint(handles[$0]), p) < dist(screenPoint(handles[$1]), p) }) else { return }
                picked = k
            }
            remember()
            grabbed = (path, origin, p)
        }
        guard let g = grabbed else { return }
        let dx = Double(p.x - g.at.x), dy = Double(p.y - g.at.y)
        if tool == .bend {
            guard handles.indices.contains(picked) else { return }
            let reach = handles.count > 1 ? max(1, (g.path.count / 2 - 1) / (handles.count - 1)) : 1
            path = PathData.sanitized(PathEdit.bend(g.path, at: handles[picked], dx: dx, dy: dy, reach: reach)) ?? path
        } else {
            let to = CGPoint(x: min(fieldW, max(0, g.origin.x + CGFloat(dx))), y: min(fieldH, max(0, g.origin.y + CGFloat(dy))))
            path = PathData.sanitized(PathEdit.shift(g.path, dx: Double(to.x - g.origin.x), dy: Double(to.y - g.origin.y))) ?? path
            moveOrigin(to)
        }
    }

    private func endEdit() {
        // 点を選んだだけ(動かしていない)なら、控えは要らない
        guard let g = grabbed else { return }
        if g.path == path, g.origin == origin { _ = history.popLast() }
        grabbed = nil
        flipped = false
    }

    private func dist(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }

    // MARK: 描く場所(実際の画面と同じ比率。幅 360 を枠いっぱいに使う)

    private var canvas: some View {
        let images = SpriteFactory.bulletImages(.classic)
        return GeometryReader { geo in
            let s = geo.size.width / fieldW
            VisibleTimeline(interval: 1.0 / 30.0) { tl in
                Canvas { ctx, size in
                    if let m = emitterForPreview {
                        engine.advance(to: tl.date, emitters: [m], key: PreviewKey(path: path, copies: copies, speed: speed, ox: origin.x, oy: origin.y))
                    }
                    // 描いた線
                    let pts = drawing ? raw.map(\.p) : (path.isEmpty ? [] : stride(from: 0, to: path.count, by: 2).map { CGPoint(x: origin.x + path[$0], y: origin.y + path[$0 + 1]) })
                    if pts.count > 1 {
                        var line = Path()
                        line.move(to: CGPoint(x: pts[0].x * s, y: pts[0].y * s))
                        for q in pts.dropFirst() { line.addLine(to: CGPoint(x: q.x * s, y: q.y * s)) }
                        ctx.stroke(line, with: .color(GameStyle.yellow.opacity(0.5)), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round, dash: drawing ? [] : [4, 4]))
                    }
                    // 弾(ゲームと同じ 12×12)
                    let bs = 12 * s
                    for b in engine.bullets where !path.isEmpty {
                        ctx.draw(Image(uiImage: images[b.color % images.count]), in: CGRect(x: b.x * s - bs / 2, y: b.y * s - bs / 2, width: bs, height: bs))
                    }
                    // 発射位置
                    if !path.isEmpty || drawing {
                        let o = CGPoint(x: origin.x * s, y: origin.y * s)
                        ctx.fill(GameBossShape().path(in: CGRect(x: o.x - 14 * s * 1.6, y: o.y - 14 * s * 1.6, width: 28 * s * 1.6, height: 28 * s * 1.6)),
                                 with: .color(GameStyle.pinkColor.opacity(0.85)), style: FillStyle(eoFill: true))
                    }
                    // つかめる点(選んでいる点は大きく)
                    if tool == .bend && !path.isEmpty {
                        for (k, i) in handles.enumerated() where 2 * i + 1 < path.count {
                            let q = screenPoint(i), r: CGFloat = k == picked ? 10 : 7
                            let dot = Path(ellipseIn: CGRect(x: q.x * s - r, y: q.y * s - r, width: r * 2, height: r * 2))
                            ctx.fill(dot, with: .color(k == picked ? GameStyle.yellow : GameStyle.cyanColor))
                            ctx.stroke(dot, with: .color(.white), lineWidth: 2)
                        }
                    }
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { v in
                    // 枠のすぐ外(画面の端)から始めた指は、画面を送るためのもの。線を描いたり曲げたりしない
                    guard CGRect(origin: .zero, size: geo.size).contains(v.startLocation) else { return }
                    let p = CGPoint(x: min(fieldW, max(0, v.location.x / s)), y: min(fieldH, max(0, v.location.y / s)))
                    if tool != .draw { dragEdit(p); return }
                    if !drawing { hadLine = !path.isEmpty; if hadLine { remember() }; drawing = true; raw = []; path = []; origin = p }
                    raw.append((Date.timeIntervalSinceReferenceDate, p))
                }
                .onEnded { _ in if tool == .draw { if drawing { finishDrawing() } } else { endEdit() } })
        }
        .aspectRatio(fieldW / fieldH, contentMode: .fit)
        .background(GameStyle.night, in: PixelRect(cornerRadius: 14))
        .overlay(PixelRect(cornerRadius: 14).stroke(GameStyle.edge))
        .clipShape(PixelRect(cornerRadius: 14))
        .overlay {
            if path.isEmpty && !drawing {
                Text("maker.draw.empty").font(.system(size: 15, weight: .heavy)).foregroundStyle(.secondary).multilineTextAlignment(.center).padding()
            }
        }
        .accessibilityIdentifier("maker.canvas")
    }

    /// 描き終わり: 描いた時間の流れ(速さ)のまま、PathData.step ごとの点に並べ直す
    private func finishDrawing() {
        drawing = false
        guard let first = raw.first, let last = raw.last, last.t - first.t >= PathData.step * 2 else {
            // 線のある所をうっかり押しただけで、前の線が消えないように戻す
            raw = []
            if hadLine { undo() }
            message = "maker.tooshort"
            return
        }
        let duration = min(last.t - first.t, PathData.step * Double(PathData.pointRange.upperBound - 1))
        let n = Int(duration / PathData.step) + 1
        var out: [Double] = []
        var j = 0
        for i in 0..<n {
            let t = first.t + Double(i) * PathData.step
            while j + 1 < raw.count - 1 && raw[j + 1].t < t { j += 1 }
            let a = raw[j], b = raw[min(j + 1, raw.count - 1)]
            let u = b.t > a.t ? min(1, max(0, (t - a.t) / (b.t - a.t))) : 0
            out.append(Double(a.p.x + (b.p.x - a.p.x) * u) - Double(first.p.x))
            out.append(Double(a.p.y + (b.p.y - a.p.y) * u) - Double(first.p.y))
        }
        path = PathData.sanitized(out) ?? []
        handles = PathEdit.handles(count: path.count / 2); picked = 0
        flipped = false
        origin = first.p
        engine.source = Point(x: Double(first.p.x), y: Double(first.p.y))
        raw = []
        message = nil
    }

    // MARK: 設定と保存

    /// ゲーム風の「文字  −  ＋」の行(標準のステッパーの代わり)
    private func stepRow(_ text: String, minus: @escaping () -> Void, plus: @escaping () -> Void, canMinus: Bool, canPlus: Bool) -> some View {
        HStack(spacing: 10) {
            Text(text).font(.system(size: 14, weight: .bold)).foregroundStyle(GameStyle.text)
            Spacer()
            ForEach([(false, "minus"), (true, "plus")], id: \.1) { item in
                let enabled = item.0 ? canPlus : canMinus
                Button { gameTap(); (item.0 ? plus : minus)() } label: {
                    Image(systemName: item.1).font(.system(size: 15, weight: .heavy)).foregroundStyle(GameStyle.ink)
                        .frame(width: 38, height: 38).background(KeyCap(fill: GameStyle.accent, radius: 10, depth: 3)).padding(.bottom, 3)
                        .overlay(Circle().stroke(Color.white.opacity(0.5), lineWidth: 1))
                        .padding(3).contentShape(Rectangle()).padding(-3)   // 押せる範囲は 44pt
                }
                .buttonStyle(BounceButtonStyle()).opacity(enabled ? 1 : 0.35).disabled(!enabled)
            }
        }
    }

    private var controls: some View {
        GamePanel(title: "maker.settings") {
            stepRow(String(format: L("maker.copies"), copies),
                    minus: { if copies > CustomPattern.copiesRange.lowerBound { copies -= 1 } }, plus: { if copies < CustomPattern.copiesRange.upperBound { copies += 1 } },
                    canMinus: copies > CustomPattern.copiesRange.lowerBound, canPlus: copies < CustomPattern.copiesRange.upperBound)
            stepRow(String(format: L("maker.speed"), speed),
                    minus: { if speed > 1 { speed -= 0.5 } }, plus: { if speed < 4 { speed += 0.5 } },
                    canMinus: speed > 1, canPlus: speed < 4)
            TextField("", text: $name, prompt: Text("maker.name.placeholder"))
                .textFieldStyle(.plain)
                .font(.system(size: 16, weight: .semibold))
                .padding(.vertical, 11).padding(.horizontal, 12)
                .background(GameStyle.panelHi, in: PixelRect(cornerRadius: 12))
                .overlay(PixelRect(cornerRadius: 12).stroke(GameStyle.edge))
                .onChange(of: name) { v in if v.count > CustomPattern.maxNameLength { name = String(v.prefix(CustomPattern.maxNameLength)) } }
                .accessibilityIdentifier("maker.name")
            if let message { Text(message).font(.caption.bold()).foregroundStyle(GameStyle.yellow) }
            HStack(spacing: 10) {
                Button { gameTap(); clear() } label: { Chip(title: L("maker.clear"), selected: false) }.buttonStyle(BounceButtonStyle())
                // 描いた軌道を左右反転する(要望。左右対称の弾幕を、描き直さずに作れる)
                Button { gameTap(); flip() } label: { Chip(title: L("maker.flip"), selected: flipped) }
                    .buttonStyle(BounceButtonStyle())
                    .disabled(path.isEmpty).opacity(path.isEmpty ? 0.5 : 1)
                    .accessibilityIdentifier("maker.flip")
                GameActionButton(title: "maker.save", systemImage: "square.and.arrow.down.fill", fill: GameStyle.accent) { save() }
                    .disabled(path.isEmpty).opacity(path.isEmpty ? 0.5 : 1)
                    .accessibilityIdentifier("maker.save")
            }
        }
    }

    /// 描いた軌道を左右反転する(横の動きの向きを逆にし、発射位置も画面の左右で入れ替える)
    private func flip() {
        guard !path.isEmpty else { return }
        remember()
        let mirrored = path.enumerated().map { i, v in i % 2 == 0 && v != 0 ? -v : v }
        path = PathData.sanitized(mirrored) ?? path
        origin.x = CGFloat(DanmakuConfig.width) - origin.x
        engine.source = Point(x: Double(origin.x), y: Double(origin.y))
        flipped.toggle()
        message = nil
    }

    private func clear() {
        raw = []; path = []; drawing = false; editingID = nil; name = ""; message = nil; flipped = false
        history = []; handles = []; picked = 0; tool = .draw
    }

    private func save() {
        guard !path.isEmpty else { return }
        let n = name.trimmingCharacters(in: .whitespaces)
        let p = CustomPattern(id: editingID ?? UUID(), name: n.isEmpty ? L("maker.name.default") : n, path: path, copies: copies, speed: speed)
        if library.save(p) { editingID = nil; message = "maker.saved" } else { message = "maker.limit" }
    }

    private var savedList: some View {
        GamePanel(title: "maker.saved.title") {
            if library.items.isEmpty {
                Text("maker.saved.empty").font(.footnote).foregroundStyle(.secondary)
            }
            ForEach(library.items) { item in
                HStack(spacing: 10) {
                    CustomPatternIcon(path: item.path).frame(width: 40, height: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.name).font(.system(size: 15, weight: .heavy)).foregroundStyle(GameStyle.text)
                        Text(String(format: L("maker.item.detail"), item.copies, Double(item.path.count / 2 - 1) * PathData.step)).font(.caption2).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button { gameTap(); load(item) } label: { Chip(title: L("maker.edit"), selected: false) }.buttonStyle(BounceButtonStyle()).accessibilityIdentifier("maker.saved.edit")
                    // 消す前に確かめる。押せる範囲は 44pt、読み上げの名前つき
                    Button { gameTap(); deleting = item } label: {
                        Image(systemName: "trash").foregroundStyle(GameStyle.pinkColor).frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("editor.delete"))
                }
                .padding(10).background(GameStyle.panelHi, in: PixelRect(cornerRadius: 12))
            }
        }
    }

    private func load(_ item: CustomPattern) {
        path = item.path; copies = item.copies; speed = item.speed; name = item.name; editingID = item.id
        // 線が枠の中に収まる場所に発射台を置く(はみ出した点は、つかんで直せない)
        func place(_ v: [Double], _ size: CGFloat, _ std: Double) -> Double {
            let lo = min(0, v.min() ?? 0), hi = max(0, v.max() ?? 0), a = 14 - lo, b = Double(size) - 14 - hi
            return min(Double(size), max(0, a <= b ? min(b, max(a, std)) : (a + b) / 2))
        }
        moveOrigin(CGPoint(x: place(stride(from: 0, to: path.count, by: 2).map { path[$0] }, fieldW, 180),
                           y: place(stride(from: 1, to: path.count, by: 2).map { path[$0] }, fieldH, 60)))
        message = nil; flipped = false
        // 前に作った弾幕は、描き直さずに直せる
        history = []; handles = PathEdit.handles(count: path.count / 2); picked = 0; tool = .bend
    }
}

private struct PreviewKey: Hashable {
    let path: [Double]; let copies: Int; let speed: Double; let ox: CGFloat; let oy: CGFloat
}

/// 描いた軌道を小さく描いた絵(保存した弾幕の一覧とエディタの選択に使う)
struct CustomPatternIcon: View {
    let path: [Double]

    var body: some View {
        Canvas { ctx, size in
            let n = path.count / 2
            guard n > 1 else { return }
            let xs = stride(from: 0, to: path.count, by: 2).map { path[$0] }, ys = stride(from: 1, to: path.count, by: 2).map { path[$0] }
            let minX = xs.min()!, maxX = xs.max()!, minY = ys.min()!, maxY = ys.max()!
            let span = max(maxX - minX, maxY - minY, 20)
            let sc = (min(size.width, size.height) - 8) / span
            func pt(_ i: Int) -> CGPoint {
                CGPoint(x: size.width / 2 + (path[2 * i] - (minX + maxX) / 2) * sc, y: size.height / 2 + (path[2 * i + 1] - (minY + maxY) / 2) * sc)
            }
            var line = Path()
            line.move(to: pt(0))
            for i in 1..<n { line.addLine(to: pt(i)) }
            ctx.stroke(line, with: .color(GameStyle.yellow.opacity(0.8)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
            let s = pt(0)
            ctx.fill(Path(ellipseIn: CGRect(x: s.x - 3, y: s.y - 3, width: 6, height: 6)), with: .color(GameStyle.pinkColor))
        }
    }
}
