import SwiftUI
import DanmakuCore

/// 段階が変わっても弾を消さない(1.6.0)。ボス戦・ダメージ勝負・連戦のボスの場面
struct KeepBulletsToggle: View {
    @Binding var isOn: Bool?
    var idPrefix = "editor.keepbullets"

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 10) {
                Image(systemName: "circle.grid.3x3.fill").font(.system(size: 15, weight: .bold)).foregroundStyle(GameStyle.text.opacity(0.8)).frame(width: 22)
                Text("editor.keepbullets").font(.system(size: 14, weight: .heavy)).foregroundStyle(GameStyle.text)
                Spacer()
                GameToggle(isOn: Binding(get: { isOn == true }, set: { isOn = $0 ? true : nil }))
            }
            Text("editor.keepbullets.note").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityIdentifier(idPrefix)
    }
}

/// ボスが出る前の会話(1.6.0)。ボスと自機が、交互に1行ずつ話す。遊ぶ人は、タップで次へ・飛ばせる
/// lastWords が true なら「やられる直前のせりふ」(ボスの体力が0になったとき、撃破の演出の前に出す)。
/// どちらも有料(500円ずつ)。買っていない人は、せりふを足そうとするとショップを開く(すでにある行は、直す・消すができる)
struct TalkEditor: View {
    @EnvironmentObject private var cosmetics: CosmeticsStore
    @Binding var talk: [TalkLine]?
    var idPrefix = "editor.talk"
    var lastWords = false
    @State private var open = false
    @State private var showShop = false

    private var owned: Bool { lastWords ? cosmetics.ownership.hasBossLastWords : cosmetics.ownership.hasBossTalk }
    private var titleKey: LocalizedStringKey { lastWords ? "editor.lastwords" : "editor.talk" }
    private var noteKey: LocalizedStringKey { lastWords ? "editor.lastwords.note" : "editor.talk.note" }
    private var lockedKey: LocalizedStringKey { lastWords ? "editor.lastwords.locked" : "editor.talk.locked" }

    private var lines: [TalkLine] { talk ?? [] }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                gameTap()
                withAnimation(.easeInOut(duration: 0.2)) { open.toggle() }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: lastWords ? "exclamationmark.bubble.fill" : "text.bubble.fill").font(.system(size: 15, weight: .bold)).foregroundStyle(GameStyle.text.opacity(0.8)).frame(width: 22)
                    Text(titleKey).font(.system(size: 14, weight: .heavy)).foregroundStyle(GameStyle.text)
                    Spacer()
                    if !owned {
                        Image(systemName: "lock.fill").font(.system(size: 11, weight: .bold)).foregroundStyle(GameStyle.yellow)
                    }
                    Text(lines.isEmpty ? L("editor.talk.none") : String(format: L("editor.talk.count"), lines.count))
                        .font(.system(size: 12, weight: .bold)).foregroundStyle(lines.isEmpty ? Color.secondary : GameStyle.yellow)
                    Image(systemName: open ? "chevron.up" : "chevron.down").font(.system(size: 11, weight: .bold)).foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("\(idPrefix).toggle")
            if open {
                ForEach(Array(lines.enumerated()), id: \.offset) { i, line in
                    row(i, line)
                }
                if lines.count < TalkLine.maxLines {
                    Button {
                        gameTap()
                        guard owned else { showShop = true; return }
                        // 次は、前の行と反対の側が話す
                        let side = (lines.last?.w ?? 1) == 0 ? 1 : 0
                        let name = lines.last { $0.w == side }?.n
                        talk = lines + [TalkLine(w: side, n: name, x: "")]
                    } label: {
                        Label("editor.talk.add", systemImage: owned ? "plus.bubble.fill" : "lock.fill").font(.system(size: 13, weight: .heavy))
                            .frame(maxWidth: .infinity).padding(.vertical, 8)
                            .background(GameStyle.panelHi, in: PixelRect(cornerRadius: 10))
                    }
                    .buttonStyle(BounceButtonStyle())
                    .accessibilityIdentifier("\(idPrefix).add")
                }
                if !owned {
                    Text(lockedKey).font(.caption2.bold()).foregroundStyle(GameStyle.yellow).fixedSize(horizontal: false, vertical: true)
                }
                Text(noteKey).font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .sheet(isPresented: $showShop) { ShopView(focus: "extras") }
    }

    private func row(_ i: Int, _ line: TalkLine) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                ChipGrid(items: [(0, L("editor.talk.boss")), (1, L("editor.talk.player"))],
                         selection: Binding(get: { line.w }, set: { v in update(i) { $0.w = v } }), idPrefix: "\(idPrefix).\(i).side", minimum: 64)
                Button {
                    gameTap()
                    var l = lines
                    l.remove(at: i)
                    talk = l.isEmpty ? nil : l
                } label: {
                    Image(systemName: "trash").font(.system(size: 13, weight: .bold)).foregroundStyle(GameStyle.pinkColor)
                        .padding(8).background(GameStyle.panelHi, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("\(idPrefix).\(i).delete")
            }
            TextField(L("editor.talk.name"), text: Binding(get: { line.n ?? "" }, set: { v in
                update(i) { $0.n = v.isEmpty ? nil : String(v.unicodeScalars.prefix(TalkLine.maxName)) }
            }))
            .font(.system(size: 13, weight: .bold))
            .padding(8).background(Color.black.opacity(0.3), in: PixelRect(cornerRadius: 8))
            .accessibilityIdentifier("\(idPrefix).\(i).name")
            CompatMultilineField(text: Binding(get: { line.x }, set: { v in
                update(i) { $0.x = Self.limitText(v) }
            }), prompt: "editor.talk.text", minLines: 1, maxLines: 2)
            .font(.system(size: 14, weight: .semibold))
            .padding(8).background(Color.black.opacity(0.3), in: PixelRect(cornerRadius: 8))
            .accessibilityIdentifier("\(idPrefix).\(i).text")
        }
        .padding(10)
        .background(GameStyle.panelHi.opacity(0.6), in: PixelRect(cornerRadius: 12))
    }

    /// 打っている途中のせりふ: 60文字・改行1つまで(前後の空白は、保存するときに除く)
    static func limitText(_ v: String) -> String {
        var t = v.replacingOccurrences(of: "\r", with: "")
        if let first = t.firstIndex(of: "\n") {
            let head = t[...first]
            let rest = t[t.index(after: first)...].replacingOccurrences(of: "\n", with: " ")
            t = String(head) + rest
        }
        var s = String.UnicodeScalarView()
        s.append(contentsOf: t.unicodeScalars.prefix(TalkLine.maxText))
        return String(s)
    }

    private func update(_ i: Int, _ f: (inout TalkLine) -> Void) {
        var l = lines
        guard l.indices.contains(i) else { return }
        f(&l[i])
        talk = l
    }
}
