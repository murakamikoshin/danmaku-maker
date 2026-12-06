import DanmakuCore
import FirebaseFirestore
import FirebaseFunctions
import Foundation

struct RemoteStage: Identifiable, Hashable {
    let id: String
    let authorUid: String
    let authorName: String
    let name: String
    let stage: Stage
    let plays: Int
    let clears: Int
    let likes: Int
    /// コメントの数(古いステージは項目がないので 0)
    let comments: Int
    /// 遊ぶのに必要な内容のレベル(サーバーが付ける。ないステージは 1)
    var needs = 1
    /// 作者が書いたステージの説明(1.3.0 から。なければ nil)
    var desc: String? = nil
    /// 作者が決めた見せ場の静止画があるか(あれば一覧はそれを出す。なければ動くプレビュー)
    var hasPreviewImage = false
    var previewImageURL: URL { AppConfig.webBase.appendingPathComponent("pv/\(id).png") }
    /// このアプリより新しい内容が要るか(要るなら、遊ばせずにアップデートを案内する)
    var needsNewerApp: Bool { needs > DanmakuConfig.contentLevel }

    var clearRatePercent: Int? { plays > 0 ? Int((Double(clears) / Double(plays) * 100).rounded()) : nil }
    static func == (a: RemoteStage, b: RemoteStage) -> Bool { a.id == b.id && a.likes == b.likes && a.comments == b.comments && a.plays == b.plays && a.clears == b.clears }
    func hash(into h: inout Hasher) { h.combine(id) }
}

/// クリア率での難しさの絞り込み(マリオメーカー2と同じ考え方。挑戦が10回以上のステージだけが対象)。
/// サーバーの hardRate(クリア数 ÷ 挑戦数)の範囲で絞る
enum WorldDifficulty: String, CaseIterable, Identifiable {
    case easy, normal, hard, oni
    var id: String { rawValue }
    var titleKey: String { "world.diff.\(rawValue)" }
    /// hardRate の範囲 [from, to)
    var range: (from: Double, to: Double) {
        switch self {
        case .easy: return (0.5, 1.0001)
        case .normal: return (0.2, 0.5)
        case .hard: return (0.05, 0.2)
        case .oni: return (0, 0.05)
        }
    }
}

enum StageSort: String, CaseIterable, Identifiable {
    /// おすすめ(1.5.4。最初に選ばれている): 同じ言語の作者のステージを上に、点数(いいね・遊ばれた数・新しさ)の高い順
    case recommended, popular, new, hard, trending
    var id: String { rawValue }
    var titleKey: String { "world.sort.\(rawValue)" }
}

/// 自分の投稿の実績(もらったハート、遊ばれた数、クリアされた数、コメント数の合計)と、投稿の一覧
struct MyStageSummary {
    var stages = 0, likes = 0, plays = 0, clears = 0, comments = 0
    var list: [RemoteStage] = []
    /// サーバーが返した公開中のステージの ID(読めなかった行も含む)と、通報で隠されているステージの ID
    var openIDs: Set<String> = []
    var hiddenIDs: Set<String> = []
    /// 公開中のステージを全部受け取れたか(50件を超えると一部だけ)
    var complete: Bool { openIDs.count >= stages }
}

struct StagePage {
    var stages: [RemoteStage]
    var cursor: DocumentSnapshot?
    var reachedEnd: Bool
}

/// 世界のステージの取得。一覧には必ず件数制限(20件)とページングを付ける
struct StageRepository {
    static let pageSize = 20

    func fetch(_ sort: StageSort, mode: Mode? = nil, difficulty: WorldDifficulty? = nil, after cursor: DocumentSnapshot?) async throws -> StagePage {
        var q: Query = Firestore.firestore().collection("stages").whereField("status", isEqualTo: "published")
        if let mode { q = q.whereField("mode", isEqualTo: mode.rawValue) }
        if let difficulty {
            // 難しさで絞るときは、クリア率の高い(やさしい)順に並べる。値が入っているのは、挑戦10回以上のステージだけ
            q = q.whereField("hardRate", isGreaterThanOrEqualTo: difficulty.range.from).whereField("hardRate", isLessThan: difficulty.range.to)
                .order(by: "hardRate", descending: true)
            if let cursor { q = q.start(afterDocument: cursor) }
            let snap = try await q.limit(to: Self.pageSize).getDocuments()
            return StagePage(stages: snap.documents.compactMap(Self.parse), cursor: snap.documents.last, reachedEnd: snap.documents.count < Self.pageSize)
        }
        switch sort {
        case .popular: q = q.order(by: "likes", descending: true)
        case .new: q = q.order(by: "createdAt", descending: true)
        case .hard: q = q.order(by: "hardRate", descending: false)   // 挑戦10回以上のものだけに値が入る
        case .trending: q = q.order(by: "trending", descending: true)
        case .recommended: return try await fetchRecommended(WorldRecommend.tiers(for: WorldRecommend.playerLang(Locale.preferredLanguages.first))[0], mode: mode, after: cursor)
        }
        if let cursor { q = q.start(afterDocument: cursor) }
        let snap = try await q.limit(to: Self.pageSize).getDocuments()
        return StagePage(stages: snap.documents.compactMap(Self.parse), cursor: snap.documents.last,
                         reachedEnd: snap.documents.count < Self.pageSize)
    }

    /// おすすめ(1.5.4): 言語のまとまり1つを、点数(rec)の高い順に20件ずつ。まとまりを読み終えたら、アプリは次のまとまりへ進む
    func fetchRecommended(_ tier: WorldRecommend.Tier, mode: Mode? = nil, after cursor: DocumentSnapshot?) async throws -> StagePage {
        var q: Query = Firestore.firestore().collection("stages").whereField("status", isEqualTo: "published")
        if let mode { q = q.whereField("mode", isEqualTo: mode.rawValue) }
        switch tier {
        case .same(let lang): q = q.whereField("lg", isEqualTo: lang)
        case .others(let langs): q = q.whereField("lg", notIn: langs)
        }
        q = q.order(by: "rec", descending: true)
        if let cursor { q = q.start(afterDocument: cursor) }
        let snap = try await q.limit(to: Self.pageSize).getDocuments()
        return StagePage(stages: snap.documents.compactMap(Self.parse), cursor: snap.documents.last,
                         reachedEnd: snap.documents.count < Self.pageSize)
    }

    /// その作者の公開中のステージ(いいねの多い順、20件ずつ)。クリア条件(モード)でも絞れる
    func fetchByAuthor(uid: String, mode: Mode? = nil, after cursor: DocumentSnapshot?) async throws -> StagePage {
        var q: Query = Firestore.firestore().collection("stages").whereField("status", isEqualTo: "published").whereField("authorUid", isEqualTo: uid)
        if let mode { q = q.whereField("mode", isEqualTo: mode.rawValue) }
        q = q.order(by: "likes", descending: true)
        if let cursor { q = q.start(afterDocument: cursor) }
        let snap = try await q.limit(to: Self.pageSize).getDocuments()
        return StagePage(stages: snap.documents.compactMap(Self.parse), cursor: snap.documents.last,
                         reachedEnd: snap.documents.count < Self.pageSize)
    }

    /// 自分がいいねしたステージ(いいねした新しい順、20件ずつ)。toggleLike が書く控え users/{uid}/likes を読み、ステージを1件ずつ取りに行く。
    /// 消えた・隠れたステージは読めないので飛ばす(続きは、そのページの最後の次から)
    func fetchLiked(uid: String, after cursor: DocumentSnapshot?) async throws -> StagePage {
        var q: Query = Firestore.firestore().collection("users/\(uid)/likes").order(by: "createdAt", descending: true)
        if let cursor { q = q.start(afterDocument: cursor) }
        let snap = try await q.limit(to: Self.pageSize).getDocuments()
        let ids = snap.documents.map(\.documentID)
        let found = await withTaskGroup(of: (Int, RemoteStage?).self) { group -> [Int: RemoteStage] in
            for (i, id) in ids.enumerated() {
                group.addTask {
                    let doc = try? await Firestore.firestore().document("stages/\(id)").getDocument()
                    return (i, doc.flatMap(Self.parse))
                }
            }
            var out: [Int: RemoteStage] = [:]
            for await (i, s) in group { if let s { out[i] = s } }
            return out
        }
        return StagePage(stages: ids.indices.compactMap { found[$0] }, cursor: snap.documents.last ?? cursor,
                         reachedEnd: snap.documents.count < Self.pageSize)
    }

    func find(id: String) async throws -> RemoteStage? {
        let snap = try await Firestore.firestore().document("stages/\(id)").getDocument()
        return Self.parse(snap)
    }

    /// その人が投稿したステージの数(サーバーに保存されているもの。一覧に載るものと、URL で配るもの)。投稿数で解放される見た目の判定に使う。
    /// 1.5.5 までは一覧に載るものだけ数えていて、URL で配ったステージでは解放されなかった
    func publishedCount(uid: String) async -> Int? {
        let q = Firestore.firestore().collection("stages").whereField("authorUid", isEqualTo: uid).whereField("status", in: ["published", "unlisted"])
        let snap = try? await q.count.getAggregation(source: .server)
        return snap?.count.intValue
    }

    /// 自分が投稿したステージを、世界から消す(ランキング・コメント・いいねも一緒に消える)。成功したら true
    func deleteStage(id: String) async -> Bool {
        do {
            _ = try await Backend.functions.httpsCallable("deleteStage").call(["stageId": id])
            // マイステージに同じステージがあれば、「投稿済み」の印を外す(どの画面から消しても、もう一度投稿できるように)
            await LocalStageStore.shared.forgetPublished(ids: [id])
            return true
        } catch { return false }
    }

    func isLiked(id: String, uid: String) async -> Bool {
        (try? await Firestore.firestore().document("stages/\(id)/likes/\(uid)").getDocument().exists) ?? false
    }

    /// ステージ名で探す(部分一致、最大30件、いいねの多い順)。サーバーが検索する
    func search(_ query: String, mode: Mode? = nil) async throws -> [RemoteStage] {
        var payload: [String: Any] = ["query": query]
        if let mode { payload["mode"] = mode.rawValue }
        let r = try await Backend.functions.httpsCallable("searchStages").call(payload)
        let rows = (r.data as? [String: Any])?["stages"] as? [[String: Any]] ?? []
        return rows.compactMap { Self.parse(data: $0, id: $0["id"] as? String ?? "") }
    }

    /// 自分が投稿したステージ(新しい順、最大50件)と、もらったハート・遊ばれた数などの合計
    func mine() async throws -> MyStageSummary {
        let r = try await Backend.functions.httpsCallable("myStages").call([:] as [String: Any])
        let d = r.data as? [String: Any] ?? [:]
        let t = d["totals"] as? [String: Any] ?? [:]
        func n(_ k: String) -> Int { (t[k] as? NSNumber)?.intValue ?? 0 }
        let rows = d["stages"] as? [[String: Any]] ?? []
        return MyStageSummary(stages: n("stages"), likes: n("likes"), plays: n("plays"), clears: n("clears"), comments: n("comments"),
                              list: rows.compactMap { Self.parse(data: $0, id: $0["id"] as? String ?? "") },
                              openIDs: Set(rows.compactMap { $0["id"] as? String }),
                              hiddenIDs: Set((d["hiddenIds"] as? [String]) ?? []))
    }

    static func parse(_ doc: DocumentSnapshot) -> RemoteStage? {
        guard let d = doc.data() else { return nil }
        return parse(data: d, id: doc.documentID)
    }

    /// 検索結果や自分の投稿(関数が返す形)は status を持たないこともあるので、公開中・URL限定のものを通す
    static func parse(data d: [String: Any], id: String) -> RemoteStage? {
        if let st = d["status"] as? String, !["published", "unlisted"].contains(st) { return nil }
        var json: [String: Any] = [:]
        // Stage の全項目(見た目・撃ち方・連戦の場面なども)。足りないと、世界のステージで作者の設定が反映されない
        for key in ["name", "mode", "durationSec", "bossHp", "bossMove", "emitters", "lifeMode", "lifeCount", "bgm",
                    "themeBullets", "themeBackground", "themeShip", "hideMarkers", "waves", "bossWarning", "bossDefeat",
                    "bossSize", "mooks", "bossLook", "mookLook", "awaken", "shot", "rewardFx", "previewStart", "noPreview", "bossX", "bossY",
                    "mooksBreakable", "mookHits", "mooksClear", "shipSkin", "bodyHit", "phases", "phaseInfo", "forms", "noCutIn", "pm", "pd"] {
            if let v = d[key], !(v is NSNull) { json[key] = v }
        }
        json["formatVersion"] = 1
        guard let data = try? JSONSerialization.data(withJSONObject: json),
              let stage = try? JSONDecoder().decode(Stage.self, from: data) else { return nil }
        func int(_ k: String) -> Int { (d[k] as? NSNumber)?.intValue ?? 0 }
        return RemoteStage(id: id, authorUid: d["authorUid"] as? String ?? "", authorName: d["authorName"] as? String ?? "",
                           name: stage.name, stage: stage.sanitized(), plays: int("plays"), clears: int("clears"), likes: int("likes"), comments: int("comments"), needs: max(1, int("needs")), desc: (d["desc"] as? String).flatMap { $0.isEmpty ? nil : $0 },
                           hasPreviewImage: (d["pv"] as? Bool) == true && ((d["pvv"] as? NSNumber)?.intValue ?? 0) >= 2)
    }
}
