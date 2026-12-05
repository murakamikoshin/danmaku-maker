import DanmakuCore
import FirebaseFirestore
import Foundation

/// ランキングに出る名前。自由入力にせず、決まった言葉の組み合わせ(番号で選ぶ)にする
struct PlayerHandle: Codable, Equatable {
    static let choices = 16
    var a: Int
    var n: Int

    static func random() -> PlayerHandle { PlayerHandle(a: Int.random(in: 0..<choices), n: Int.random(in: 0..<choices)) }

    /// 画面に出す名前。言葉は端末の言語で表示される(同じ記録でも、見る人の言語になる)
    static func name(a: Int, n: Int, num: Int) -> String {
        let adj = L("handle.adj.\(min(max(a, 0), choices - 1))")
        let animal = L("handle.animal.\(min(max(n, 0), choices - 1))")
        return String(format: L("handle.format"), adj, animal, num)
    }
}

/// 自分のランキング名(端末に保存)
@MainActor
final class HandleStore: ObservableObject {
    static let shared = HandleStore()
    private let key = "ranking.handle.v1"
    @Published var handle: PlayerHandle { didSet { save() } }

    init() {
        if let d = UserDefaults.standard.data(forKey: key), let h = try? JSONDecoder().decode(PlayerHandle.self, from: d) {
            handle = h
        } else {
            handle = .random()
        }
    }

    private func save() {
        if let d = try? JSONEncoder().encode(handle) { UserDefaults.standard.set(d, forKey: key) }
    }
}

/// ランキングとコメントに出す名前を、匿名(決まった言葉の名前)にするか、投稿者名にするか。端末に保存し、全ステージ共通
@MainActor
final class DisplayNameStore: ObservableObject {
    static let shared = DisplayNameStore()
    private let key = "display.useAuthorName"
    static let maxLength = 12
    @Published var useAuthorName: Bool { didSet { UserDefaults.standard.set(useAuthorName, forKey: key) } }

    /// まだ選んでいない人は、ユーザー名で出す(名前が空なら、そのまま匿名で出る)
    init() { useAuthorName = UserDefaults.standard.object(forKey: key) as? Bool ?? true }

    /// サーバーに送る名前。投稿者名で出す設定で、名前が入っているときだけ。nil なら匿名で出る
    var publicName: String? {
        let n = AuthorName.current
        return useAuthorName && !n.isEmpty ? n : nil
    }

    /// 画面に出す、いまの名前(番号なし)
    func label(_ handle: PlayerHandle) -> String {
        publicName ?? PlayerHandle.name(a: handle.a, n: handle.n, num: 0).replacingOccurrences(of: "#0000", with: "").trimmingCharacters(in: .whitespaces)
    }
}

struct ScoreEntry: Identifiable, Equatable {
    var id: String { uid }
    let uid: String
    let a: Int
    let n: Int
    let num: Int
    /// 投稿者名で記録したときの名前。nil なら匿名(a, n, num の名前)
    var name: String? = nil
    let value: Int
    var displayName: String { name ?? PlayerHandle.name(a: a, n: n, num: num) }
}

struct SubmitOutcome {
    var accepted: Bool
    var improved: Bool
    var value: Int
    var rank: Int
    var reason: String?
}

enum RankingError: Error { case notCleared, tooFast, badName, unavailable, month, other }

/// 世界ランキング。ボス戦は「クリアまでの時間(短いほど上)」、ダメージ勝負は「与えたダメージ(多いほど上)」
enum RankingService {
    static let listSize = 30

    static func ranks(for mode: Mode) -> Bool { mode != .survive }
    /// 時間で競うモードか(ボス戦と連戦は、クリアまでの時間。ダメージ勝負は、ダメージ)
    static func byTime(_ mode: Mode) -> Bool { mode == .boss || mode == .sequence }

    /// 「もっと見る」で 1 回に読む件数と、読める最後の順位(読み込みの費用を抑えるため)
    static let morePage = 100
    static let maxListed = 1000

    static func top(stageID: String, mode: Mode) async throws -> [ScoreEntry] {
        try await page(stageID: stageID, mode: mode, after: nil, limit: listSize).entries
    }

    /// 上位から limit 件。after を渡すと、その記録の次から(「もっと見る」)。last は次に渡す目印、full は limit 件そろったか(続きがありそうか)
    static func page(stageID: String, mode: Mode, after: DocumentSnapshot?, limit: Int) async throws -> (entries: [ScoreEntry], last: DocumentSnapshot?, full: Bool) {
        let col = Firestore.firestore().collection("stages/\(stageID)/scores")
        var q = col.order(by: "value", descending: !byTime(mode))
        if let after { q = q.start(afterDocument: after) }
        let snap = try await q.limit(to: limit).getDocuments()
        return (entries(snap.documents), snap.documents.last ?? after, snap.documents.count == limit)
    }

    private static func entries(_ docs: [QueryDocumentSnapshot]) -> [ScoreEntry] {
        docs.compactMap { doc in
            let d = doc.data()
            guard let uid = d["uid"] as? String, let value = (d["value"] as? NSNumber)?.intValue else { return nil }
            return ScoreEntry(uid: uid, a: (d["a"] as? NSNumber)?.intValue ?? 0, n: (d["n"] as? NSNumber)?.intValue ?? 0,
                              num: (d["num"] as? NSNumber)?.intValue ?? 0, name: (d["name"] as? String).flatMap { $0.isEmpty ? nil : $0 }, value: value)
        }
    }

    /// 記録の表示(ボス戦は秒、ダメージ勝負はダメージ)
    static func format(_ value: Int, mode: Mode) -> String {
        if !byTime(mode) { return value.formatted() }
        return clearSecondsText(ticks: value) + L("unit.s")
    }

    /// クリアまでの秒数の表示(小数2桁)。記録のステップ数には開始前の「よーい」(readySeconds)の分も入っているので、引いて見せる。
    /// 結果画面とランキングは、必ずこれで表示をそろえる。順位も、この表示(1/100 秒)で比べる(見た目が同じなら同じ順位)
    static func clearSecondsText(ticks: Int) -> String { ClearTime.text(ticks: ticks) }

    /// 並んだ記録の順位。同じ記録(ボス戦と連戦は、表示が同じタイム)は同じ順位で、次はその人数ぶん飛ぶ(1, 1, 3)
    static func ranks(_ entries: [ScoreEntry], mode: Mode) -> [Int] {
        byTime(mode) ? TiedRanks.ranks(entries.map { ClearTime.centis(ticks: $0.value) }) : TiedRanks.ranks(entries.map(\.value))
    }

    /// 送った直後の順位を、同じタイム(表示が同じ)を同率にして数え直す(自分より速い人の数 + 1)。
    /// サーバーの古い数え方(ステップ数で比べる)でも正しい順位を出すため。読めなければサーバーの順位のまま
    static func tiedRank(stageID: String, mode: Mode, value: Int, fallback: Int) async -> Int {
        guard byTime(mode), Backend.isAvailable else { return fallback }
        let q = Firestore.firestore().collection("stages/\(stageID)/scores")
            .whereField("value", isLessThan: ClearTime.firstTickOfSameTime(ticks: value))
        guard let snap = try? await q.count.getAggregation(source: .server) else { return fallback }
        return snap.count.intValue + 1
    }

    /// 操作記録(リプレイ)を送る。サーバーが再生して、本当にクリアできているか確かめてから載せる
    /// month は遊んだ月(ランダムの狙い方の並び。サーバーは同じ月で再生する)
    static func submit(stageID: String, moves: [Move], month: Int = 0, handle: PlayerHandle, name: String? = nil, shot: ShotType = .standard) async throws -> SubmitOutcome {
        guard Backend.isAvailable else { throw RankingError.unavailable }
        var payload: [String: Any] = [
            "stageId": stageID, "replay": Replay(moves: moves).encoded(), "shot": shot.rawValue,
            "handle": ["a": handle.a, "n": handle.n], "month": month,
        ]
        if let name { payload["name"] = name }
        do {
            let r = try await Backend.functions.httpsCallable("submitScore").call(payload)
            let d = r.data as? [String: Any] ?? [:]
            if d["accepted"] as? Bool != true {
                // ランダムの狙い方の「遊んだ月」が合わない(端末の日付がずれているなど)
                if d["reason"] as? String == "month" { throw RankingError.month }
                throw RankingError.notCleared
            }
            return SubmitOutcome(accepted: true, improved: d["improved"] as? Bool ?? false,
                                 value: (d["value"] as? NSNumber)?.intValue ?? 0, rank: (d["rank"] as? NSNumber)?.intValue ?? 0)
        } catch let e as RankingError {
            throw e
        } catch {
            if "\(error)".contains("too-fast") { throw RankingError.tooFast }
            if "\(error)".contains("display-name") { throw RankingError.badName }
            throw RankingError.other
        }
    }
}
