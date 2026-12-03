import DanmakuCore
import FirebaseFirestore
import Foundation

/// 作者での絞り込み
struct AuthorFilter: Equatable { let uid: String; let name: String }

@MainActor
final class WorldViewModel: ObservableObject {
    @Published private(set) var stages: [RemoteStage] = []
    @Published private(set) var isLoading = false
    @Published private(set) var failed = false
    @Published private(set) var reachedEnd = false
    @Published var sort: StageSort = .recommended
    /// クリア条件(モード)での絞り込み。nil はすべて
    @Published var mode: Mode?
    /// 難しさ(クリア率)での絞り込み。nil はすべて
    @Published var difficulty: WorldDifficulty?
    /// ステージ名の検索語。空なら、一覧(並べ替え)を出す
    @Published var query = ""
    @Published private(set) var searching = false
    /// 作者で絞り込んでいるとき(その人の公開ステージだけを出す)
    @Published var author: AuthorFilter?
    /// 自分がいいねしたステージだけを出しているとき(いいねした新しい順。並び順・絞り込み・検索は使わない)。値はサインイン済みの uid
    @Published var likedBy: String?

    private var cursor: DocumentSnapshot?
    /// おすすめで、いま読んでいる言語のまとまり(同じ言語 →(英語)→ それ以外)
    private var tier = 0
    private let tiers = WorldRecommend.tiers(for: WorldRecommend.playerLang(Locale.preferredLanguages.first))
    private let repo = StageRepository()
    private var generation = 0

    func reload() async {
        generation += 1
        // 前の読み込みの途中でも、新しい条件で読み込み直せるようにする(古い読み込みの結果は generation で捨てる)
        isLoading = false
        cursor = nil; tier = 0; reachedEnd = false; stages = []; failed = false
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        // 作者で絞り込んでいるときは、そちらを優先する(ステージ名の検索は使わない)
        searching = author == nil && likedBy == nil && !q.isEmpty
        if searching { await runSearch(q) } else { await loadMore() }
    }

    private func runSearch(_ q: String) async {
        guard Backend.isAvailable else { return }
        isLoading = true
        let gen = generation
        defer { if gen == generation { isLoading = false } }
        do {
            let found = try await repo.search(q, mode: mode)
            guard gen == generation else { return }
            stages = found
            reachedEnd = true
        } catch {
            if gen == generation { failed = true }
        }
    }

    /// 次のページを読む。`isVisible` は一覧に出すステージか(ブロックした人のものは出さない)。
    /// 読んだページに、一覧に出るものが1つも増えなかったときは、続けて次のページを読む
    /// (一覧の最後の行が画面に出たときに次を読む作りなので、増えないと、そこで止まって古いステージが出てこなかった)
    func loadMore(isVisible: (RemoteStage) -> Bool = { _ in true }) async {
        guard !isLoading, !reachedEnd, !searching, Backend.isAvailable else { return }
        isLoading = true
        failed = false
        let gen = generation
        defer { if gen == generation { isLoading = false } }
        do {
            for _ in 0..<10 {
                let page: StagePage
                if let uid = likedBy { page = try await repo.fetchLiked(uid: uid, after: cursor) }
                else if let a = author { page = try await repo.fetchByAuthor(uid: a.uid, mode: mode, after: cursor) }
                else if sort == .recommended && difficulty == nil { page = try await repo.fetchRecommended(tiers[tier], mode: mode, after: cursor) }
                else { page = try await repo.fetch(sort, mode: mode, difficulty: difficulty, after: cursor) }
                guard gen == generation else { return }
                let added = page.stages.filter { s in !stages.contains { $0.id == s.id } }
                stages += added
                // 読めなかったステージがあっても、続きはそのページの最後の次から読む
                if page.cursor != nil { cursor = page.cursor }
                reachedEnd = page.reachedEnd
                // おすすめで、言語のまとまりを読み終えたら、次のまとまりを頭から読む(一覧は空にならず、下にほかの言語が続く)
                let recommending = likedBy == nil && author == nil && sort == .recommended && difficulty == nil
                if recommending && reachedEnd && tier + 1 < tiers.count {
                    tier += 1; cursor = nil; reachedEnd = false
                    if added.contains(where: isVisible) { break }
                    continue
                }
                if reachedEnd || added.contains(where: isVisible) { break }
            }
        } catch {
            if gen == generation { failed = true }
        }
    }
}
