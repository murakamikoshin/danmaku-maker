import UIKit
import DanmakuCore
import Foundation

/// 作者名。全ステージで共通(同じ人が投稿したステージは、同じ名前で出る)。どのステージで変えても、全部に反映される
enum AuthorName {
    private static let key = "authorName"
    static var current: String { UserDefaults.standard.string(forKey: key)?.trimmingCharacters(in: .whitespaces) ?? "" }
    static func set(_ name: String) {
        let t = name.trimmingCharacters(in: .whitespaces)
        if !t.isEmpty { UserDefaults.standard.set(t, forKey: key) }
    }
    /// 共通の作者名が空なら、いままでのステージに入っていた名前を引き継ぐ
    static func migrate(from stages: [SavedStage]) {
        guard current.isEmpty, let n = stages.map(\.draft.authorName).first(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) else { return }
        set(n)
    }
}

/// 保存したステージ(マイステージ)。作っただけで投稿しなくても、端末に残り、いつでも遊べる・直せる
struct SavedStage: Identifiable, Codable, Equatable {
    var id = UUID()
    var draft: Draft
    var updatedAt = Date()
    /// テストプレイでクリアしたときのステージ(確認済みの内容)とリプレイ。内容を変えると、確認は自動で外れる
    var verifiedStage: Stage?
    var verifiedReplay: String?
    /// クリア確認をした月(ランダムの狙い方の並び。投稿のとき、サーバーは同じ月で再生して確かめる)
    var verifiedMonth: Int?
    /// 投稿した内容と、発行された ID(同じ内容を、二重に投稿しないため)
    var publishedStage: Stage?
    var publishedID: String?
    /// 投稿したアカウント(uid)と時刻。別のアカウントでサインインしたときや、一覧の読み込み中に投稿したときに、印を外さないため
    var publishedUid: String?
    var publishedAt: Date?
    /// 入れているフォルダの名前(マイステージの整理用。端末とバックアップだけで使い、投稿には関わらない)。nil はフォルダなし(1.5.1)
    var folder: String?

    var stage: Stage { draft.stage }
    /// クリア確認は、遊びの中身(弾・敵・時間など)が同じかで判断する。名前を付け直しただけでは外れない
    var isVerified: Bool { Self.isVerified(stage, against: verifiedStage, month: verifiedMonth) }
    /// ランダムの狙い方は月ごとに並びが変わる。前の月のクリアは、サーバーが受け付けないので、確認済みとしない
    /// (エディタの EditorModel.isVerified と同じ決まり)
    static func isVerified(_ stage: Stage, against verified: Stage?, month: Int?, now: Date = Date()) -> Bool {
        guard verified.map({ $0.samePlay(as: stage) }) ?? false else { return false }
        if Simulation.usesMonth(stage) { return month == Simulation.month(of: now) }
        return true
    }
    var isPublished: Bool { publishedStage != nil && publishedStage == stage && publishedID != nil }
    var displayName: String { draft.name.trimmingCharacters(in: .whitespaces).isEmpty ? L("mystage.unnamed") : draft.name }
}

/// マイステージの保存場所(アプリ専用の領域のファイル)。書き込みは、途中で切れても壊れないように一度に行う
@MainActor
final class LocalStageStore: ObservableObject {
    static let shared = LocalStageStore()
    static let maxStages = 100

    @Published private(set) var stages: [SavedStage] = []
    /// 作ったフォルダの名前(並び順どおり)。ステージが入っていないフォルダも残す。ステージに付いている名前は folderNames で合わせて出す
    @Published private(set) var folders: [String] = UserDefaults.standard.stringArray(forKey: LocalStageStore.foldersKey) ?? []
    static let foldersKey = "mystage.folders"
    nonisolated static let maxFolderName = 16
    nonisolated static let maxFolders = 30
    private let url: URL
    /// 保存するたびに呼ぶ(サーバーへのバックアップ用。StageBackup が設定する)
    var onPersist: (([SavedStage]) -> Void)?

    init(directory: URL? = nil) {
        let base = directory ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        url = base.appendingPathComponent("saved_stages.json")
        load()
        migrateOldDraftIfNeeded()
        AuthorName.migrate(from: stages)
        // 編集中は書き込みをまとめて遅らせるので、アプリが裏へ回る前に書き出す
        LocalStageStore.all.append(WeakStore(store: self))
        NotificationCenter.default.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { _ in
            Task { @MainActor in LocalStageStore.flushAll() }
        }
    }

    var canCreate: Bool { stages.count < Self.maxStages }

    func stage(id: UUID) -> SavedStage? { stages.first { $0.id == id } }

    /// 新しいステージを作って保存する(作者名は、前に使った名前を引き継ぐ)
    @discardableResult
    func create() -> SavedStage? {
        guard canCreate else { return nil }
        var d = Draft()
        d.authorName = AuthorName.current
        let s = SavedStage(draft: d)
        stages.insert(s, at: 0)
        persist()
        return s
    }

    /// ステージを複製する(1.7.0)。中身・クリア確認・フォルダは引き継ぎ、「投稿済み」の印は付けない。名前には「のコピー」を付ける
    @discardableResult
    func duplicate(id: UUID) -> SavedStage? {
        guard canCreate, let i = stages.firstIndex(where: { $0.id == id }) else { return nil }
        var s = stages[i]
        s.id = UUID()
        s.updatedAt = Date()
        s.publishedStage = nil; s.publishedID = nil; s.publishedUid = nil; s.publishedAt = nil
        let base = s.draft.name.trimmingCharacters(in: .whitespaces)
        if !base.isEmpty {
            // ステージ名の長さの上限に収める(元の名前のほうを短くする)
            let suffix = L("mystage.copy.suffix")
            s.draft.name = String(base.prefix(max(1, EditorModel.maxName - suffix.count))) + suffix
        }
        stages.insert(s, at: 0)
        persist()
        return s
    }

    func update(_ s: SavedStage) {
        guard let i = stages.firstIndex(where: { $0.id == s.id }) else { return }
        var v = s
        if stages[i].draft != s.draft { v.updatedAt = Date() }
        v.folder = stages[i].folder   // フォルダは一覧で決める(エディタが持っている古い値で戻さない)
        stages[i] = v
        // エディタは、スライダーを動かすたびに呼ぶ。毎回ファイルへ全部書くと重い(エディタ全体がもたついていた)ので、
        // 動きが止まって少したってから1回だけ書く
        persistSoon()
    }

    private var pendingSave: Task<Void, Never>?
    private func persistSoon() {
        pendingSave?.cancel()
        pendingSave = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 800_000_000)
            guard !Task.isCancelled else { return }
            self?.persist()
        }
    }

    /// 作られたストア(ふつうは shared の1つ)。アプリが裏へ回るとき、まとめて書き出す
    private static var all: [WeakStore] = []
    private struct WeakStore { weak var store: LocalStageStore? }
    static func flushAll() { for w in all { w.store?.flush() } }

    /// 遅らせている書き込みがあれば、すぐ書く(エディタを閉じるとき・アプリが裏へ回るとき)
    func flush() {
        guard pendingSave != nil else { return }
        persist()
    }

    // MARK: フォルダ(1.5.1)

    /// 表示するフォルダの一覧: 作った順のあとに、バックアップから戻したステージにだけ付いている名前を足す
    var folderNames: [String] {
        var out = folders
        for s in stages { if let f = s.folder, !out.contains(f) { out.append(f) } }
        return out
    }

    /// フォルダの名前を整える(改行は空白に、前後の空白を除いて16文字まで)。空なら nil
    nonisolated static func sanitizedFolderName(_ v: String) -> String? {
        let one = v.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        let cut = String(one.prefix(maxFolderName)).trimmingCharacters(in: .whitespaces)
        return cut.isEmpty ? nil : cut
    }

    /// フォルダを作る。同じ名前があれば、それを返す。作れなければ nil
    @discardableResult
    func addFolder(_ raw: String) -> String? {
        guard let name = Self.sanitizedFolderName(raw) else { return nil }
        if folderNames.contains(name) {
            if !folders.contains(name) { folders.append(name); saveFolders() }
            return name
        }
        guard folderNames.count < Self.maxFolders else { return nil }
        folders.append(name)
        saveFolders()
        return name
    }

    /// フォルダの名前を変える(中のステージも付け替える)。同じ名前のフォルダがあれば、まとめる
    func renameFolder(_ old: String, to raw: String) {
        guard let name = Self.sanitizedFolderName(raw), name != old else { return }
        if let i = folders.firstIndex(of: old) {
            if folders.contains(name) { folders.remove(at: i) } else { folders[i] = name }
        } else if !folders.contains(name) { folders.append(name) }
        saveFolders()
        setFolder(name, where: { $0.folder == old })
    }

    /// フォルダを消す。中のステージは消さずに、フォルダなしに戻す
    func deleteFolder(_ name: String) {
        folders.removeAll { $0 == name }
        saveFolders()
        setFolder(nil, where: { $0.folder == name })
    }

    /// ステージを、フォルダへ入れる(nil でフォルダから出す)。更新の時刻は変えない(一覧の並びが変わらないように)
    func move(id: UUID, toFolder name: String?) {
        setFolder(name, where: { $0.id == id })
    }

    private func setFolder(_ name: String?, where match: (SavedStage) -> Bool) {
        var changed = false
        for i in stages.indices where match(stages[i]) && stages[i].folder != name {
            stages[i].folder = name
            changed = true
        }
        if changed { persist() }
    }

    private func saveFolders() { UserDefaults.standard.set(folders, forKey: Self.foldersKey) }

    func delete(id: UUID) {
        stages.removeAll { $0.id == id }
        persist()
    }

    /// 世界から消えたステージの「投稿済み」の印を外す(端末のステージは残す。もう一度投稿できるようにする)
    func forgetPublished(ids: Set<String>) {
        var changed = false
        for i in stages.indices {
            if let id = stages[i].publishedID, ids.contains(id) {
                stages[i].publishedStage = nil
                stages[i].publishedID = nil
                stages[i].publishedUid = nil
                stages[i].publishedAt = nil
                changed = true
            }
        }
        if changed { persist() }
    }

    /// 自分が公開中のステージの ID(サーバーの一覧。全部そろっているときだけ渡す)にないものは、世界から消えているので、投稿済みの印を外す。
    /// (詳しい画面から消したとき・別の端末で消したとき・前の版で消して印が残ったときなど)
    /// - uid: いまサインインしているアカウント。ほかのアカウントで投稿したものは比べない(印が残っていた前の版のものは、いまのアカウントのものとみなす)
    /// - since: 一覧を読みに行った時刻。それより後に投稿したものは、まだ一覧に入っていないので比べない
    /// - keep: 通報で隠されているなど、消えてはいないステージの ID(印を外さない。同じ内容の出し直しを防ぐ)
    func reconcilePublished(openIDs: Set<String>, keep: Set<String> = [], uid: String?, since: Date) {
        var gone = Set<String>()
        for s in stages {
            guard let id = s.publishedID, !openIDs.contains(id), !keep.contains(id) else { continue }
            if let owner = s.publishedUid, owner != uid { continue }
            if let at = s.publishedAt, at >= since { continue }
            gone.insert(id)
        }
        if !gone.isEmpty { forgetPublished(ids: gone) }
    }

    /// バックアップから戻す。端末にない ID のものだけ足す(端末にあるものは、端末の内容を優先する)。足した数を返す
    @discardableResult
    func restore(_ list: [SavedStage]) -> Int {
        let have = Set(stages.map(\.id))
        let add = list.filter { !have.contains($0.id) }.prefix(max(0, Self.maxStages - stages.count))
        guard !add.isEmpty else { return 0 }
        stages += add
        persist()
        return add.count
    }

    /// 全部消す(アカウント削除のときではなく、端末内のデータの初期化用。テストでも使う)
    func removeAll() { stages = []; persist() }

    private func load() {
        guard let data = try? Data(contentsOf: url), let list = try? JSONDecoder().decode([SavedStage].self, from: data) else { return }
        stages = list
    }

    private func persist() {
        pendingSave?.cancel()
        pendingSave = nil
        let sorted = stages.sorted { $0.updatedAt > $1.updatedAt }
        stages = sorted
        if let data = try? JSONEncoder().encode(sorted) { try? data.write(to: url, options: [.atomic, .completeFileProtection]) }
        onPersist?(sorted)
    }

    /// 前のバージョンの「下書き1つだけ」を、最初のマイステージとして引き継ぐ(一度だけ)
    private func migrateOldDraftIfNeeded() {
        let key = "editor.draft.v1"
        let flag = "mystage.migrated.v1"
        let d = UserDefaults.standard
        guard !d.bool(forKey: flag) else { return }
        d.set(true, forKey: flag)
        guard stages.isEmpty, let data = d.data(forKey: key), let draft = try? JSONDecoder().decode(Draft.self, from: data) else { return }
        if draft == Draft() { return }   // 手つかずの下書きは、引き継がない
        stages = [SavedStage(draft: draft)]
        persist()
    }
}


extension Stage {
    /// 遊びの中身が同じか。飾り(見た目・音・演出)は、遊びの結果に関わらないので比べない。
    /// 変えても、テストプレイ(クリア確認)のやり直しは要らない。サーバーも、投稿されたステージでリプレイを計算し直すので問題ない。
    /// 比べないもの: 名前・一覧のプレビュー・BGM・見た目(弾・背景・自機・ドット絵の自機)・ごほうびの演出・ボスの警告・倒したときの演出・雑魚の見た目・段階の名前と必殺技
    func samePlay(as other: Stage) -> Bool { withoutDecor() == other.withoutDecor() }

    private func withoutDecor() -> Stage {
        var a = self
        a.name = ""
        a.previewStart = nil; a.noPreview = nil
        a.bgm = nil
        a.themeBullets = nil; a.themeBackground = nil; a.themeShip = nil; a.shipSkin = nil
        a.rewardFx = nil
        a.bossWarning = nil; a.bossDefeat = nil
        a.mookLook = nil
        a.phaseInfo = nil
        a.bmo = nil; a.mmo = nil
        a.emitters = Self.plain(emitters)
        a.waves = waves?.map { var w = $0; w.warning = nil; w.defeat = nil; w.mookLook = nil; w.phaseInfo = nil; w.bmo = nil; w.mmo = nil; w.emitters = Self.plain(w.emitters); return w }
        return a
    }
    /// 発射台の、遊びに関わらない項目(自分用の名前・ロック・弾の演出)を外す
    private static func plain(_ list: [Emitter]) -> [Emitter] { list.map { var m = $0; m.nm = nil; m.lk = nil; m.fx = nil; return m } }
}
