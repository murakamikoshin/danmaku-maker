import DanmakuCore
import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var auth: AuthService
    @EnvironmentObject private var blocks: BlockStore
    @EnvironmentObject private var deepLink: DeepLink
    @EnvironmentObject private var ads: AdsService
    @EnvironmentObject private var purchases: PurchaseService
    @ObservedObject private var nativeAds = NativeAdStore.shared
    @StateObject private var world = WorldViewModel()
    @State private var tab: Tab = .samples
    @Environment(\.tabShown) private var tabShown
    /// 世界のステージの絞り込み欄(クリア条件・難しさ)を開いているか。はじめは畳んでおく(場所を取るので)
    @AppStorage("home.world.filterOpen") private var filterOpen = false
    @State private var playing: SampleStage?
    @State private var detail: RemoteStage?
    /// 自分が世界に投稿したステージと、実績の合計(マイステージの下に出す)
    @State private var posted = MyStageSummary()
    @State private var postedLoaded = false
    @StateObject private var saved = LocalStageStore.shared
    @State private var editingEntry: SavedStage?
    @State private var playingMine: SavedStage?
    @State private var deletingEntry: SavedStage?
    @State private var worldDeleteFailed = false
    @State private var publishingEntry: SavedStage?
    /// マイステージで見ているフォルダ(空 = すべて)。1.5.1
    @AppStorage("home.mine.folder") private var mineFolder = ""
    /// フォルダへ移すステージ・名前を入れる画面(新しいフォルダ / 名前の変更)・操作するフォルダ
    @State private var movingEntry: SavedStage?
    @State private var folderPrompt: FolderPrompt?
    @State private var folderMenu: String?
    /// ステージをドラッグして重ねているフォルダの札("" は「すべて」= フォルダから出す)
    @State private var dropTarget: String?
    @State private var query = ""
    @State private var searchError = false
    /// 一覧がスクロール中か(世界のステージのプレビュー・タイトルを止める)
    @State private var listScrolling = false
    #if DEBUG
    @State private var showStoreDebug = false
    #endif

    enum Tab: Hashable { case samples, mine, world }

    /// 上に別の画面が開いている・ほかのタブを見ている間は、一覧の動くプレビューを止める(ゲーム中に、見えない裏で動かさない)
    private var covered: Bool {
        playing != nil || playingMine != nil || editingEntry != nil || detail != nil || publishingEntry != nil || !tabShown
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom, spacing: 10) {
                LogoTitle(text: "app.title", size: 26)
                Spacer(minLength: 8)
            }
            .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 8)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    CreateHero { newStage() }
                    SeasonPromoBanner()
                    HomePromoCards()
                    GameSearchField(text: $query, prompt: "home.search.prompt") { Task { await search() } }
                    GameTabs(items: [(Tab.samples, "home.tab.samples"), (Tab.mine, "home.tab.mine"), (Tab.world, "home.tab.world")], selection: $tab, idPrefix: "home.tab")
                    switch tab {
                    case .samples: samples
                    case .mine: mine; postedSection
                    case .world: worldList
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 24).padding(.top, 4)
                .trackListScrollingFallback($listScrolling)
            }
            .refreshable { if tab == .world { await world.reload() } }
            .trackListScrolling($listScrolling)
            .environment(\.listScrolling, listScrolling || covered)
        }
        .background(GameStyle.night.ignoresSafeArea())
        .gameDialog("home.search.notfound", isPresented: $searchError) { [.ok()] }
        .fullScreenCover(item: $playing) { s in
            PlayView(stage: s.stage, title: s.title) { playing = nil }
        }
        .fullScreenCover(item: $editingEntry) { entry in EditorView(entry: entry) { editingEntry = nil } }
        .fullScreenCover(item: $playingMine) { entry in
            // マイステージから遊んでクリアしても、テストプレイと同じ「クリア確認済み」にする(復活を使ったクリアは、サーバーで検証できないので除く)
            PlayView(stage: entry.stage, title: entry.displayName, customs: entry.draft.customImages,
                     onResult: { result, moves in
                         guard result.outcome == .cleared, !result.revived else { return }
                         var e = saved.stage(id: entry.id) ?? entry
                         guard e.stage == entry.stage else { return }
                         e.verifiedStage = entry.stage
                         e.verifiedReplay = Replay(moves: moves).encoded()
                         e.verifiedMonth = result.month
                         saved.update(e)
                     },
                     onExit: { playingMine = nil })
        }
        .sheet(item: $publishingEntry) { entry in
            PublishFlowView(stage: entry.stage, authorName: AuthorName.current.isEmpty ? entry.draft.authorName : AuthorName.current,
                            replay: entry.isVerified ? entry.verifiedReplay.flatMap({ Replay(encoded: $0) }) : nil, replayMonth: entry.verifiedMonth ?? 0) { id in
                var e = saved.stage(id: entry.id) ?? entry
                e.publishedStage = e.stage; e.publishedID = id; e.publishedUid = auth.uid; e.publishedAt = Date()
                saved.update(e)
                Task { await CosmeticsStore.shared.notePosted() }
            }
        }
        .gameDialog("mystage.delete.title", isPresented: Binding(get: { deletingEntry != nil }, set: { if !$0 { deletingEntry = nil } }),
                    message: deletingEntry?.publishedID != nil ? "mystage.delete.world.message" : "mystage.delete.message") {
            guard let e = deletingEntry else { return [.cancel()] }
            if e.publishedID != nil {
                // 投稿済み: 世界から消すか、端末のコピーだけ消すかを選ぶ
                return [GameDialogAction(title: "mystage.delete.world", role: .destructive) { Task { await deleteFromWorld(e) } },
                        GameDialogAction(title: "mystage.delete.local", role: .destructive) { saved.delete(id: e.id) }, .cancel()]
            }
            return [GameDialogAction(title: "mystage.delete", role: .destructive) { saved.delete(id: e.id) }, .cancel()]
        }
        .gameDialog("mystage.delete.failed", isPresented: $worldDeleteFailed) { [.ok()] }
        // フォルダへ移す(1.5.1): 作ったフォルダ・フォルダから出す・新しいフォルダ
        .gameDialog("mystage.folder.move", isPresented: Binding(get: { movingEntry != nil }, set: { if !$0 { movingEntry = nil } })) {
            guard let e = movingEntry else { return [.cancel()] }
            var list = saved.folderNames.filter { $0 != e.folder }.map { name in
                GameDialogAction(title: "\(name)") { saved.move(id: e.id, toFolder: name) }
            }
            if saved.folderNames.count < LocalStageStore.maxFolders {
                list.append(GameDialogAction(title: "mystage.folder.new") { DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { folderPrompt = .create(moving: e.id) } })
            }
            if e.folder != nil { list.append(GameDialogAction(title: "mystage.folder.out") { saved.move(id: e.id, toFolder: nil) }) }
            return list + [.cancel()]
        }
        .gameDialog("mystage.folder.menu", isPresented: Binding(get: { folderMenu != nil }, set: { if !$0 { folderMenu = nil } }), message: "mystage.folder.delete.note") {
            guard let name = folderMenu else { return [.cancel()] }
            return [GameDialogAction(title: "mystage.folder.rename") { DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { folderPrompt = .rename(name) } },
                    GameDialogAction(title: "mystage.folder.delete", role: .destructive) { saved.deleteFolder(name); if mineFolder == name { mineFolder = "" } },
                    .cancel()]
        }
        .sheet(item: $folderPrompt) { p in
            FolderNameSheet(prompt: p) { text in
                switch p {
                case .create(let moving):
                    if let name = saved.addFolder(text) {
                        if let id = moving { saved.move(id: id, toFolder: name) } else { mineFolder = name }
                    }
                case .rename(let old):
                    saved.renameFolder(old, to: text)
                    if mineFolder == old, let n = LocalStageStore.sanitizedFolderName(text) { mineFolder = n }
                }
            }
        }
        .sheet(item: $detail, onDismiss: { if world.likedBy != nil { Task { await world.reload() } } }) { s in StageDetailView(remote: s, onShowAuthor: { showAuthor($0) }) }
        #if DEBUG
        .sheet(isPresented: $showStoreDebug) { StoreView() }
        #endif
        #if DEBUG
        .onAppear { applyLaunchArguments() }
        #endif
        .task(id: tab) { if tab == .world && world.stages.isEmpty { await world.reload() } }
        .task(id: "\(tab == .mine)-\(auth.isMember)") { if tab == .mine { await loadPosted() } }
        .onChange(of: world.sort) { _ in Task { await world.reload() } }
        .onChange(of: world.mode) { _ in Task { await world.reload() } }
        .onChange(of: world.difficulty) { _ in Task { await world.reload() } }
        .onChange(of: auth.uid) { uid in
            if world.likedBy != nil && (world.likedBy != uid || !auth.isMember) { world.likedBy = nil; Task { await world.reload() } }
        }
        // 弾幕バトルの対戦中に通知・リンクから開いたステージは、対戦が終わってから開く(対戦の上に重なって、見えないまま負けないように)
        .onChange(of: ads.playingTabs) { tabs in
            if !tabs.contains("battle"), let id = deepLink.stageID { deepLink.stageID = nil; Task { await open(id: id) } }
        }
        .onChange(of: deepLink.stageID) { id in
            guard let id, !ads.playingTabs.contains("battle") else { return }
            // 弾幕バトルで相手を探している最中なら、探すのをやめる(ステージの画面の裏で対戦が始まって負けないように)
            NotificationCenter.default.post(name: .cancelBattleSearch, object: nil)
            deepLink.stageID = nil
            Task { await open(id: id) }
        }
    }

    /// 世界から消す(端末のコピーは残し、投稿済みの印だけ外す)
    private func deleteFromWorld(_ e: SavedStage) async {
        guard let id = e.publishedID else { return }
        guard await StageRepository().deleteStage(id: id) else { worldDeleteFailed = true; return }
        var v = saved.stage(id: e.id) ?? e
        v.publishedStage = nil; v.publishedID = nil
        saved.update(v)
    }

    /// 新しいステージを作って、すぐに編集画面を開く(作った時点で、マイステージに保存される)
    private func newStage() {
        guard let s = saved.create() else { return }
        tab = .mine
        editingEntry = s
    }

    /// マイステージ: 作ったステージを、投稿しなくても保存して、いつでも遊べる・直せる
    private var mine: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("home.mine").font(.display(17)).foregroundStyle(GameStyle.text).padding(.horizontal, 4)
            Text("home.mine.note").font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary).padding(.horizontal, 4)
            if saved.stages.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "square.and.pencil").font(.system(size: 34)).foregroundStyle(GameStyle.pinkColor)
                    Text("home.mine.empty").font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    GameActionButton(title: "home.create", systemImage: "plus", fill: GameStyle.accent) { newStage() }
                }
                .padding(.vertical, 24).frame(maxWidth: .infinity)
            } else {
                folderBar
                ForEach(mineVisible) { e in MyStageRow(entry: e, onFolder: { movingEntry = e }, onPlay: { playingMine = e }, onEdit: { editingEntry = e },
                                                         onPublish: { if e.draft.name.trimmingCharacters(in: .whitespaces).isEmpty || (AuthorName.current.isEmpty && e.draft.authorName.trimmingCharacters(in: .whitespaces).isEmpty) { editingEntry = e } else { publishingEntry = e } }, onDelete: { deletingEntry = e },
                                                         onDuplicate: saved.canCreate ? { withAnimation { _ = saved.duplicate(id: e.id) } } : nil) }
            }
        }
    }

    /// 見ているフォルダのステージ(フォルダが消えていれば、すべて)
    private var mineVisible: [SavedStage] {
        guard !mineFolder.isEmpty, saved.folderNames.contains(mineFolder) else { return saved.stages }
        return saved.stages.filter { $0.folder == mineFolder }
    }

    /// フォルダの切り替え: すべて・各フォルダ(数つき)・新しいフォルダ。フォルダを長押しで、名前の変更・削除
    private var folderBar: some View {
        let names = saved.folderNames
        let current = names.contains(mineFolder) ? mineFolder : ""
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button { gameTap(); mineFolder = "" } label: { Chip(title: L("mystage.folder.all"), selected: current.isEmpty) }
                    .buttonStyle(BounceButtonStyle())
                    .modifier(FolderDropTarget(folder: nil, target: $dropTarget) { id in saved.move(id: id, toFolder: nil) })
                ForEach(names, id: \.self) { name in
                    let n = saved.stages.filter { $0.folder == name }.count
                    Button { gameTap(); mineFolder = name } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "folder.fill").font(.system(size: 11, weight: .heavy))
                            Chip(title: "\(name) \(n)", selected: current == name)
                        }
                    }
                    .buttonStyle(BounceButtonStyle())
                    .simultaneousGesture(LongPressGesture().onEnded { _ in gameTap(); folderMenu = name })
                    .modifier(FolderDropTarget(folder: name, target: $dropTarget) { id in saved.move(id: id, toFolder: name) })
                    .accessibilityIdentifier("mystage.folder.\(name)")
                }
                if names.count < LocalStageStore.maxFolders {
                    Button { gameTap(); folderPrompt = .create(moving: nil) } label: { Chip(title: "＋ " + L("mystage.folder.new"), selected: false) }
                        .buttonStyle(BounceButtonStyle())
                        .accessibilityIdentifier("mystage.folder.new")
                }
            }
            .padding(.horizontal, 4)
        }
    }

    private func loadPosted() async {
        guard auth.isMember, Backend.isAvailable else { posted = MyStageSummary(); postedLoaded = false; return }
        let since = Date()
        if let s = try? await StageRepository().mine() {
            posted = s; postedLoaded = true
            // サーバーの一覧が全部そろっているとき(50件まで)だけ、世界から消えたステージの「投稿済み」の印を外す
            if s.complete { saved.reconcilePublished(openIDs: s.openIDs, keep: s.hiddenIDs, uid: auth.uid, since: since) }
            // 自分のステージが10回以上遊ばれていたら、評価をお願いする
            if s.list.contains(where: { $0.plays >= 10 }) { ReviewPrompt.maybeAsk(.ownStagePlayed10) }
        }
    }

    /// 自分が世界に投稿したステージ: もらったハート・遊ばれた数などの合計と、すぐ開ける一覧
    @ViewBuilder private var postedSection: some View {
        if auth.isMember && postedLoaded && !posted.list.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("mystats.title").font(.display(17)).foregroundStyle(GameStyle.text).padding(.horizontal, 4)
                HStack(spacing: 0) {
                    statCell("heart.fill", posted.likes, "mystats.likes", GameStyle.pinkColor)
                    statCell("gamecontroller.fill", posted.plays, "mystats.plays", GameStyle.cyanColor)
                    statCell("flag.checkered", posted.clears, "mystats.clears", GameStyle.yellow)
                    statCell("bubble.left.fill", posted.comments, "mystats.comments", GameStyle.green)
                }
                .padding(.vertical, 12)
                .gamePanel(radius: 16)
                Text(String(format: L("mystats.list"), posted.stages)).font(.system(size: 13, weight: .bold)).foregroundStyle(.secondary).padding(.horizontal, 4)
                ForEach(posted.list) { s in
                    Button { gameTap(); detail = s } label: { RemoteRow(stage: s) }
                        .buttonStyle(BounceButtonStyle())
                }
            }
            .padding(.top, 8)
        }
    }

    private func statCell(_ icon: String, _ value: Int, _ label: LocalizedStringKey, _ tint: Color) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon).foregroundStyle(tint)
            Text("\(value)").font(.display(19)).foregroundStyle(GameStyle.text)
            Text(label).font(.system(size: 10, weight: .bold)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var samples: some View {
        LazyVStack(alignment: .leading, spacing: 10) {
            Text("home.samples").font(.display(17)).foregroundStyle(GameStyle.text).padding(.horizontal, 4)
            ForEach(SampleStages.all) { s in
                Button { gameTap(); playing = s } label: { SampleRow(sample: s) }
                    .buttonStyle(BounceButtonStyle())
                    .accessibilityIdentifier("home.sample.\(s.id)")
            }
        }
    }

    /// この作者のステージだけを、世界のステージ一覧に出す(詳細画面は閉じる)
    private func showAuthor(_ s: RemoteStage) {
        detail = nil
        query = ""; world.query = ""
        world.author = AuthorFilter(uid: s.authorUid, name: s.authorName)
        world.likedBy = nil
        tab = .world
        Task { await world.reload() }
    }

    /// 自分がいいねしたステージだけを出す(サインイン済みの人だけ。いいねはサインインが要るため)
    private func showLiked() {
        guard let uid = auth.uid, auth.isMember else { return }
        query = ""; world.query = ""
        world.author = nil
        world.likedBy = uid
        Task { await world.reload() }
    }

    @ViewBuilder private var worldList: some View {
        if world.likedBy != nil {
            // いいねした一覧を表示中(解除すると、ふつうの一覧に戻る)
            HStack {
                Label("world.liked.show", systemImage: "heart.fill")
                    .font(.system(size: 13, weight: .bold)).foregroundStyle(GameStyle.yellow).lineLimit(1)
                Spacer()
                Button { gameTap(); world.likedBy = nil; Task { await world.reload() } } label: { Chip(title: L("world.author.clear"), selected: false) }
                    .buttonStyle(BounceButtonStyle())
                    .accessibilityIdentifier("home.liked.clear")
            }
        } else if auth.isMember && world.author == nil {
            Button { gameTap(); showLiked() } label: {
                Label("world.liked.show", systemImage: "heart")
                    .font(.system(size: 13, weight: .bold)).foregroundStyle(GameStyle.text)
                    .padding(.vertical, 8).padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .background(GameStyle.panel, in: PixelRect(cornerRadius: 16))
                    .overlay(PixelRect(cornerRadius: 16).stroke(GameStyle.edge))
            }
            .buttonStyle(BounceButtonStyle())
            .accessibilityIdentifier("home.liked.show")
        }
        if let a = world.author {
            // 作者で絞り込み中(解除すると、ふつうの一覧に戻る)
            HStack {
                Label(String(format: L("world.author.filter"), a.name), systemImage: "person.crop.rectangle.stack")
                    .font(.system(size: 13, weight: .bold)).foregroundStyle(GameStyle.yellow).lineLimit(1)
                Spacer()
                Button { gameTap(); world.author = nil; Task { await world.reload() } } label: { Chip(title: L("world.author.clear"), selected: false) }
                    .buttonStyle(BounceButtonStyle())
                    .accessibilityIdentifier("home.author.clear")
            }
        }
        if world.searching {
            HStack {
                Label(String(format: L("world.search.result"), world.query), systemImage: "magnifyingglass")
                    .font(.system(size: 13, weight: .bold)).foregroundStyle(GameStyle.yellow).lineLimit(1)
                Spacer()
                Button { gameTap(); query = ""; world.query = ""; Task { await world.reload() } } label: { Chip(title: L("world.search.clear"), selected: false) }
                    .buttonStyle(BounceButtonStyle())
            }
        }
        // クリア条件(モード)の絞り込みは、並び順のチップとは見た目も場所も分ける(同じチップが2段続くと、どちらが何か分かりにくかった)
        if world.likedBy == nil {
            filters
            // 並び順は、作者で絞り込んでいるとき(いいね順だけ)と、難しさで絞り込んでいるとき(クリア率の高い順だけ)は効かないので出さない
            if world.author == nil && world.difficulty == nil {
                VStack(alignment: .leading, spacing: 8) {
                    sectionLabel("world.sort.title", "arrow.up.arrow.down")
                    ChipGrid(items: StageSort.allCases.map { ($0, L($0.titleKey)) }, selection: $world.sort, idPrefix: "home.sort", minimum: 96)
                }
                .opacity(world.searching ? 0.4 : 1).disabled(world.searching)
            }
        }
        // 画面に映った行だけを作る(行のプレビューとタイトルを、映ったときに動かし、外れたら止めるため)
        LazyVStack(spacing: 10) {
            if !Backend.isAvailable {
                Text("world.unavailable").font(.footnote).foregroundStyle(.secondary)
            }
            #if DEBUG
            // 画面確認用: -world-demo で、公式ステージを世界のステージの行として並べる
            if ProcessInfo.processInfo.arguments.contains("-world-demo") {
                FrameMeter()
                ForEach(SampleStages.all) { s in
                    RemoteRow(stage: RemoteStage(id: s.id, authorUid: "", authorName: "demo", name: s.title, stage: s.stage, plays: 10, clears: 5, likes: 1, comments: 0))
                }
            }
            #endif
            let visible = world.stages.filter { !blocks.isBlocked($0.authorUid) && !blocks.isHiddenStage($0.id) }
            let showAds = !purchases.isPremium && ads.canShowBanner
            ForEach(Array(visible.enumerated()), id: \.element.id) { i, s in
                Button { gameTap(); detail = s } label: { RemoteRow(stage: s) }
                    .buttonStyle(.plain)
                    // 一覧に出ている最後の行が見えたら、続きを読む(ブロックした人のステージが最後でも止まらない)。
                    // 広告は、映った行から少し先の枠の分まで読む
                    .onAppear {
                        if s.id == visible.last?.id { Task { await loadMoreWorld() } }
                        if showAds { nativeAds.rowAppeared(i) }
                    }
                // ステージ N 行ごとに、ネイティブ広告を1枠(枠ごとに別の広告。読めていない枠・広告削除の購入者には出さない)
                if showAds, let slot = NativeAdStore.slot(afterRow: i), let ad = nativeAds.ad(slot: slot) {
                    NativeAdRow(ad: ad)
                }
            }
            .onAppear { if showAds { nativeAds.prepare() } }
            // 一覧が入れ替わったら(並び順・絞り込み・検索・引っぱって更新)、広告の枠も上からやり直す
            .onChange(of: visible.first?.id) { _ in if showAds { nativeAds.reset() } }
            if world.isLoading { HStack { Spacer(); ProgressView().tint(GameStyle.pinkColor); Spacer() }.padding(.vertical, 8) }
            // 念のため、続きがあるときは「もっと見る」も出す(自動で読まれなかったときに、古いステージまでたどれるように)
            if !world.isLoading && !world.reachedEnd && !world.failed && !world.searching && !visible.isEmpty {
                Button { gameTap(); Task { await loadMoreWorld() } } label: { Chip(title: L("world.more"), selected: false) }
                    .buttonStyle(BounceButtonStyle())
                    .accessibilityIdentifier("home.world.more")
            }
            if world.failed {
                VStack(spacing: 8) {
                    Text("world.error").font(.footnote).foregroundStyle(.secondary)
                    Button { gameTap(); Task { await loadMoreWorld() } } label: { Chip(title: L("world.retry"), selected: true) }.buttonStyle(BounceButtonStyle())
                }
            }
            if world.stages.isEmpty && !world.isLoading && !world.failed && Backend.isAvailable {
                Text(world.searching ? "world.search.empty" : world.likedBy != nil ? "world.liked.empty" : "world.empty").font(.footnote).foregroundStyle(.secondary).padding(.vertical, 20)
            }
        }
    }

    private func loadMoreWorld() async {
        await world.loadMore { !blocks.isBlocked($0.authorUid) && !blocks.isHiddenStage($0.id) }
    }

    private static let modeOptions: [(Mode?, String)] = [
        (nil, "world.filter.all"), (.survive, "editor.mode.survive"), (.boss, "editor.mode.boss"),
        (.damage, "editor.mode.damage"), (.sequence, "editor.mode.sequence"),
    ]

    /// 絞り込み(クリア条件・難しさ)。畳めるようにして、畳んでいる間は、今かけている条件を1行で見せる
    private var filters: some View {
        let modeText = world.mode.flatMap { m in Self.modeOptions.first { $0.0 == m }.map { L($0.1) } }
        // 作者で絞り込んでいるときと検索中は、難しさは効かない(難しさの欄も出さない・薄くする)ので、畳んだときの1行にも出さない
        let diffText = (world.author == nil && !world.searching) ? world.difficulty.map { L($0.titleKey) } : nil
        let active = [modeText, diffText].compactMap { $0 }
        return VStack(alignment: .leading, spacing: 10) {
            Button {
                gameTap()
                withAnimation(.easeInOut(duration: 0.2)) { filterOpen.toggle() }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "line.3.horizontal.decrease.circle\(active.isEmpty ? "" : ".fill")")
                        .foregroundStyle(active.isEmpty ? GameStyle.text.opacity(0.7) : GameStyle.yellow)
                    Text("world.filter.toggle").font(.display(14)).foregroundStyle(GameStyle.text)
                    if !filterOpen && !active.isEmpty {
                        Text(active.joined(separator: " / ")).font(.system(size: 12, weight: .bold)).foregroundStyle(GameStyle.yellow).lineLimit(1)
                    }
                    Spacer()
                    Image(systemName: "chevron.down").font(.system(size: 12, weight: .bold)).foregroundStyle(GameStyle.text.opacity(0.6))
                        .rotationEffect(.degrees(filterOpen ? 180 : 0))
                }
                .padding(.vertical, 10).padding(.horizontal, 14)
                .background(GameStyle.panel, in: PixelRect(cornerRadius: 16))
                .overlay(PixelRect(cornerRadius: 16).stroke(GameStyle.edge))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.filter.toggle")
            if filterOpen {
                modeFilter
                if world.author == nil {
                    difficultyFilter.opacity(world.searching ? 0.4 : 1).disabled(world.searching)
                }
            }
        }
    }

    /// クリア条件の絞り込み: 見出しと、今の条件を出すプルダウン。絞り込み中は色をつけて目立たせる
    private var modeFilter: some View {
        return VStack(alignment: .leading, spacing: 8) {
            sectionLabel("world.filter.title", "flag.checkered")
            ChipGrid(items: Self.modeOptions.map { ($0.0, L($0.1)) }, selection: $world.mode, idPrefix: "home.mode", minimum: 100)
        }
        .padding(.vertical, 10).padding(.horizontal, 14)
        .background(GameStyle.panel, in: PixelRect(cornerRadius: 16))
        .overlay(PixelRect(cornerRadius: 16).stroke(GameStyle.edge))
    }

    /// 難しさ(クリア率)の絞り込み。挑戦が10回以上のステージだけが対象
    private var difficultyFilter: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionLabel("world.filter.difficulty", "gauge.with.dots.needle.67percent")
            ChipGrid(items: [(nil as WorldDifficulty?, L("world.filter.all"))] + WorldDifficulty.allCases.map { ($0 as WorldDifficulty?, L($0.titleKey)) },
                     selection: $world.difficulty, idPrefix: "home.diff", minimum: 70)
            if world.difficulty != nil { Text("world.diff.note").font(.system(size: 11, weight: .semibold)).foregroundStyle(GameStyle.text.opacity(0.55)) }
        }
        .padding(.vertical, 10).padding(.horizontal, 14)
        .background(GameStyle.panel, in: PixelRect(cornerRadius: 16))
        .overlay(PixelRect(cornerRadius: 16).stroke(GameStyle.edge))
    }

    private func sectionLabel(_ key: LocalizedStringKey, _ symbol: String) -> some View {
        Label(key, systemImage: symbol)
            .font(.system(size: 13, weight: .heavy))
            .foregroundStyle(GameStyle.text.opacity(0.8))
    }

    #if DEBUG
    /// スクリーンショット撮影用: `-open-stage o29`（公式ステージを開く）、`-open-editor`、`-open-boss-editor` は DEBUG ビルドだけ
    private func applyLaunchArguments() {
        let args = ProcessInfo.processInfo.arguments
        func openRequested() {
            if let i = args.firstIndex(of: "-open-stage"), args.indices.contains(i + 1), playing == nil,
               let s = SampleStages.all.first(where: { $0.id == args[i + 1] }) { playing = s }
            if args.contains("-open-editor"), editingEntry == nil, let first = saved.stages.first ?? saved.create() { editingEntry = first }
            // 画面確認用: 連戦(雑魚 → 中ボス → 大ボス)のステージを作って、編集画面を開く
            if args.contains("-open-sequence-editor"), editingEntry == nil, var e = saved.create() {
                e.draft.mode = .sequence
                e.draft.name = "連戦テスト"
                e.draft.authorName = "Koshin"
                var w1 = DraftWave(kind: .survive); w1.duration = 20
                var w2 = DraftWave(kind: .boss); w2.bossHp = 200; w2.duration = 30; w2.defeat = DefeatEffect.fireworks.rawValue
                var w3 = DraftWave(kind: .boss); w3.bossHp = 800; w3.duration = 90; w3.warning = true; w3.defeat = DefeatEffect.explosion.rawValue
                e.draft.waves = [w1, w2, w3]
                saved.update(e)
                editingEntry = e
            }
            if args.contains("-demo-gif") { precondition(Demo170.installGifs(), "GIF を登録できない") }
            // 画面確認用(1.7.0): 新しい機能を使ったステージで遊ぶ(-demo170 <番号>)・編集する(-demo170-edit <番号>)
            for (flag, edit) in [("-demo170", false), ("-demo170-edit", true)] {
                if let i = args.firstIndex(of: flag), args.indices.contains(i + 1), let n = Int(args[i + 1]), playingMine == nil, editingEntry == nil, var e = saved.create() {
                    e.draft = Demo170.draft(n)
                    saved.update(e)
                    if edit { editingEntry = e } else { playingMine = e }
                }
            }
            if args.contains("-mine-tab") { tab = .mine }
            if args.contains("-world-demo") { tab = .world }
            // 画面確認用: 保存した最初のステージで遊ぶ
            if args.contains("-play-first-mine"), playingMine == nil, let first = saved.stages.first { playingMine = first }
            if args.contains("-open-store"), !showStoreDebug { showStoreDebug = true }
        }
        // 画面の準備前だと表示が無視されることがあるので、数回に分けて試す
        for delay in [1.5, 5.0, 10.0] { DispatchQueue.main.asyncAfter(deadline: .now() + delay) { openRequested() } }
    }
    #endif

    /// 上の検索欄: 5文字のステージIDならそのステージを開き、そうでなければ(見つからなければ)ステージ名で探す
    private func search() async {
        let raw = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return }
        let id = raw.uppercased()
        if id.range(of: "^[2-9A-HJKMNP-Z]{5}$", options: .regularExpression) != nil,
           let s = try? await StageRepository().find(id: id), !blocks.isBlocked(s.authorUid) {
            detail = s
            return
        }
        tab = .world
        world.likedBy = nil   // 名前で探すときは、いいね一覧をやめる
        world.query = raw
        await world.reload()
    }

    private func open(id: String) async {
        if let s = try? await StageRepository().find(id: id), !blocks.isBlocked(s.authorUid) {
            detail = s
        } else {
            searchError = true
        }
    }
}

struct ModeBadge: View {
    let mode: Mode
    private var tint: Color { GameStyle.tint(mode) }
    var body: some View {
        Text(mode == .boss ? "badge.boss" : mode == .damage ? "badge.damage" : mode == .sequence ? "badge.sequence" : "badge.survive")
            .font(.system(size: 10, weight: .black))
            .foregroundStyle(GameStyle.onTint)
            .padding(.horizontal, 7).padding(.vertical, 2)
            .background(tint, in: PixelRect(cornerRadius: 5))
    }
}

func detailText(_ st: Stage) -> String {
    var text: String
    switch st.mode {
    case .boss: text = st.durationSec == 0 ? String(format: L("detail.boss.unlimited"), st.bossHp ?? 0) : String(format: L("detail.boss"), st.bossHp ?? 0, st.durationSec)
    case .damage: text = String(format: L("detail.damage"), st.durationSec)
    case .survive: text = String(format: L("detail.survive"), st.durationSec)
    case .sequence: text = String(format: L("detail.sequence"), st.waves?.count ?? 1, st.durationSec)
    }
    // 標準(ライフ1)以外のときだけ、耐久を添える
    if st.effectiveLifeMode == .hp { text += " · " + String(format: L("detail.life.hp"), st.effectiveLifeCount) }
    else if st.effectiveLifeCount > 1 { text += " · " + String(format: L("detail.life.lives"), st.effectiveLifeCount) }
    return text
}

struct SampleRow: View {
    let sample: SampleStage
    var body: some View {
        StageCardShell(mode: sample.stage.mode) {
            VStack(alignment: .leading, spacing: 4) {
                Text(sample.title).font(.system(size: 16, weight: .heavy)).foregroundStyle(GameStyle.text).lineLimit(1)
                HStack(spacing: 6) {
                    ModeBadge(mode: sample.stage.mode)
                    Text(detailText(sample.stage)).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary).lineLimit(1)
                }
                Text(String(repeating: "★", count: sample.difficulty)).font(.system(size: 12)).foregroundStyle(GameStyle.yellow)
                Text(sample.aim).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(2).multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
            Image(systemName: "play.fill").font(.system(size: 14, weight: .heavy)).foregroundStyle(GameStyle.text.opacity(0.5))
        }
    }
}

struct RemoteRow: View {
    let stage: RemoteStage
    @Environment(\.listScrolling) private var scrolling
    @ObservedObject private var badges = ProfileBadgeStore.shared
    /// 画面に映っているか(行の位置で決める。マイステージの下の一覧のように、全部の行を先に作る一覧でも、映っている行だけになる)
    @State private var visible = false
    var body: some View {
        // 画面に映っていて、スクロール中でないときだけ、プレビューとタイトルを動かす
        let playing = visible && !scrolling
        StageCardShell(mode: stage.stage.mode,
                       thumbnail: stage.stage.hidesPreview
                           ? AnyView(SpoilerTile())
                           : AnyView(StageMiniPreview(stage: stage.stage, playing: playing, visible: visible))) {
            VStack(alignment: .leading, spacing: 4) {
                MarqueeTitle(text: stage.name, font: .system(size: 16, weight: .heavy), playing: playing, visible: visible)
                    .foregroundStyle(GameStyle.text)
                HStack(spacing: 6) {
                    ModeBadge(mode: stage.stage.mode)
                    // 作者の名前の横に、称号と王冠(あれば)
                    HStack(spacing: 0) {
                        Text("\(detailText(stage.stage)) · by ").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary).lineLimit(1).layoutPriority(1)
                        BadgedName(name: stage.authorName, badge: badges.badge(stage.authorUid), size: 11, weight: .semibold, baseColor: .secondary, inlineChip: true)
                    }
                }
                HStack(spacing: 12) {
                    Label("\(stage.plays)", systemImage: "gamecontroller")
                    Label("\(stage.clears)", systemImage: "flag.checkered")
                    Label("\(stage.likes)", systemImage: "heart")
                    Label("\(stage.comments)", systemImage: "bubble.left")
                }
                .font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            VStack(spacing: 2) {
                PercentRing(percent: stage.clearRatePercent)
                Text("world.clearrate").font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
            }
        }
        .background(GeometryReader { g in
            let on = g.frame(in: .global).intersects(EmitterPreview.screenBounds)
            Color.clear.onAppear { visible = on }.onChange(of: on) { visible = $0 }
        })
        .onAppear { badges.request([stage.authorUid]) }
        .onDisappear { visible = false }
    }
}


/// マイステージの1行。タップで遊ぶ。編集・投稿・削除のボタンつき
/// フォルダの名前を入れる画面の種類(新しいフォルダ / 名前の変更)
enum FolderPrompt: Identifiable {
    /// moving: 作ったら、そのステージを入れる
    case create(moving: UUID?)
    case rename(String)
    var id: String {
        switch self {
        case .create(let m): return "create.\(m?.uuidString ?? "")"
        case .rename(let n): return "rename.\(n)"
        }
    }
}

/// フォルダの名前を入れる(16文字まで)
struct FolderNameSheet: View {
    let prompt: FolderPrompt
    let onDone: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(isRename ? "mystage.folder.rename" : "mystage.folder.new").font(.display(18)).foregroundStyle(GameStyle.text)
            TextField("", text: $text, prompt: Text("mystage.folder.placeholder"))
                .font(.system(size: 16, weight: .bold))
                .padding(12)
                .background(GameStyle.panelHi, in: PixelRect(cornerRadius: 10))
                .focused($focused)
                .submitLabel(.done)
                .onSubmit(done)
                .onChange(of: text) { v in if v.count > LocalStageStore.maxFolderName { text = String(v.prefix(LocalStageStore.maxFolderName)) } }
                .accessibilityIdentifier("mystage.folder.name")
            HStack(spacing: 10) {
                GameActionButton(title: "common.cancel", systemImage: "xmark", fill: GameStyle.solid(GameStyle.panelHi)) { dismiss() }
                GameActionButton(title: "OK", systemImage: "checkmark", fill: GameStyle.accent, enabled: LocalStageStore.sanitizedFolderName(text) != nil) { done() }
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .background(GameStyle.night.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .compatMediumSheet()
        .onAppear {
            if case .rename(let n) = prompt { text = n }
            focused = true
        }
    }

    private var isRename: Bool { if case .rename = prompt { return true } else { return false } }

    private func done() {
        guard LocalStageStore.sanitizedFolderName(text) != nil else { return }
        onDone(text)
        dismiss()
    }
}

struct MyStageRow: View {
    let entry: SavedStage
    /// フォルダへ移す(1.5.1)
    var onFolder: () -> Void = {}
    let onPlay: () -> Void
    let onEdit: () -> Void
    let onPublish: () -> Void
    let onDelete: () -> Void
    /// 複製(1.7.0)。nil は、保存できる数がいっぱい
    var onDuplicate: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 10) {
            Button { gameTap(); onPlay() } label: {
                StageCardShell(mode: entry.stage.mode) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(entry.displayName).font(.system(size: 16, weight: .heavy)).foregroundStyle(GameStyle.text).lineLimit(1)
                        HStack(spacing: 6) {
                            ModeBadge(mode: entry.stage.mode)
                            Text(detailText(entry.stage)).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary).lineLimit(1)
                        }
                        HStack(spacing: 6) {
                            if entry.isPublished { tag("mystage.posted", GameStyle.yellow) }
                            else if entry.isVerified { tag("mystage.cleared", GameStyle.green) }
                            else { tag("mystage.notcleared", Color.white.opacity(0.5)) }
                            Text(entry.updatedAt, style: .relative).font(.system(size: 10)).foregroundStyle(.secondary)
                        }
                        // フォルダ(1.5.1): 入っているフォルダの名前。押すと、移す先を選ぶ
                        Button { gameTap(); onFolder() } label: {
                            HStack(spacing: 5) {
                                Image(systemName: entry.folder == nil ? "folder.badge.plus" : "folder.fill").font(.system(size: 14, weight: .heavy))
                                if let f = entry.folder { Text(f).font(.system(size: 13, weight: .heavy)).lineLimit(1) }
                                else { Text("mystage.folder.add").font(.system(size: 13, weight: .heavy)) }
                            }
                            .foregroundStyle(GameStyle.text.opacity(0.85))
                            .padding(.horizontal, 12).padding(.vertical, 7)
                            .frame(minHeight: 32)
                            .background(Color.white.opacity(0.1), in: PixelRect(cornerRadius: 9))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("mystage.folder.button")
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "play.fill").font(.system(size: 14, weight: .heavy)).foregroundStyle(GameStyle.text.opacity(0.5))
                }
            }
            .buttonStyle(BounceButtonStyle())
            // 長押しして持ち上げ、上のフォルダの札へドラッグすると、そのフォルダへ移る(1.5.1)。持ち上げている間は、名前だけの小さな札にする
            .onDrag({ NSItemProvider(object: entry.id.uuidString as NSString) }, preview: { dragPreview })
            HStack(spacing: 8) {
                action("mystage.edit", "pencil", GameStyle.cyanColor, onEdit)
                action(entry.isPublished ? "mystage.posted" : (entry.isVerified ? "mystage.publish" : "mystage.publish.unlisted"), "paperplane.fill", GameStyle.pinkColor, onPublish)
                    .opacity(entry.isPublished ? 0.4 : 1)
                    .disabled(entry.isPublished)
                action("mystage.duplicate", "plus.square.on.square", GameStyle.green) { onDuplicate?() }
                    .opacity(onDuplicate == nil ? 0.4 : 1).disabled(onDuplicate == nil)
                    .accessibilityIdentifier("mystage.duplicate")
                action("mystage.delete", "trash", GameStyle.pinkColor.opacity(0.8), onDelete)
            }
            .padding(.horizontal, 4)
        }
    }

    /// ドラッグ中に指の下に出す、小さな札(ステージ名だけ)
    private var dragPreview: some View {
        HStack(spacing: 6) {
            Image(systemName: "doc.fill").font(.system(size: 12, weight: .heavy)).foregroundStyle(GameStyle.yellow)
            Text(entry.displayName).font(.system(size: 13, weight: .heavy)).foregroundStyle(GameStyle.text).lineLimit(1)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .frame(maxWidth: 180)
        .background(GameStyle.night, in: PixelRect(cornerRadius: 10))
        .overlay(PixelRect(cornerRadius: 10).stroke(GameStyle.yellow.opacity(0.8), lineWidth: 1.5))
    }

    private func tag(_ key: LocalizedStringKey, _ color: Color) -> some View {
        Text(key).font(.system(size: 10, weight: .heavy)).foregroundStyle(color)
            .padding(.horizontal, 7).padding(.vertical, 1).overlay(PixelRect(cornerRadius: 8).stroke(color.opacity(0.7), lineWidth: 1))
    }

    private func action(_ key: LocalizedStringKey, _ symbol: String, _ color: Color, _ run: @escaping () -> Void) -> some View {
        Button { gameTap(); run() } label: {
            Label(key, systemImage: symbol).font(.system(size: 12, weight: .heavy)).foregroundStyle(color)
                .lineLimit(1).minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity).padding(.vertical, 8).padding(.horizontal, 4)
                .background(color.opacity(0.14), in: PixelRect(cornerRadius: 10))
        }
        .buttonStyle(BounceButtonStyle())
    }
}

/// ホームのいちばん上: 「つくって、世界に投稿」の一言と、ステージを作るボタン。後ろで弾の輪がゆっくり回る
struct CreateHero: View {
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("home.hero.tagline").font(.display(19)).foregroundStyle(GameStyle.text)
                .lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                .padding(.trailing, 96)
            Button { gameTap(); action() } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus").font(.system(size: 14, weight: .black))
                    Text("home.create").font(.display(14)).lineLimit(1).minimumScaleFactor(0.7)
                }
                .padding(.vertical, 10).padding(.horizontal, 16)
                .keyCap(GameStyle.yellow, radius: 12, depth: 4)
            }
            .buttonStyle(BounceButtonStyle())
            .accessibilityIdentifier("home.create")
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { HeroBullets() }
        .background(GameStyle.nightDeep)
        .clipShape(PixelRect(cornerRadius: 18))
        .overlay(PixelRect(cornerRadius: 18).strokeBorder(GameStyle.edge, lineWidth: 2))
        .hardShadow(radius: 18)
        .padding(.bottom, 4)
    }
}

/// 弾の輪が、互い違いにゆっくり回る飾り(右寄り。左へ行くほど薄くして、文字の邪魔をしない)
private struct HeroBullets: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { tl in
            Canvas { ctx, size in
                let t: Double = reduceMotion ? 0 : tl.date.timeIntervalSinceReferenceDate
                let cx = Double(size.width) - 70, cy = Double(size.height) * 0.5
                for ring in 0..<7 {
                    let n = 10 + ring * 4
                    let r = 24 + Double(ring) * 26
                    let dir: Double = ring % 2 == 0 ? 1 : -1
                    let a0 = t * 0.12 * dir + Double(ring) * 0.35
                    let alpha = max(0.14, 1 - Double(ring) * 0.15)
                    let col = Color(Palette.bullets[ring % Palette.bullets.count]).opacity(alpha)
                    let core = Color.white.opacity(alpha)
                    for i in 0..<n {
                        let a = a0 + Double(i) / Double(n) * 2 * Double.pi
                        let x = cx + cos(a) * r, y = cy + sin(a) * r
                        ctx.fill(Path(ellipseIn: CGRect(x: x - 4.5, y: y - 4.5, width: 9, height: 9)), with: .color(col))
                        ctx.fill(Path(ellipseIn: CGRect(x: x - 2, y: y - 2, width: 4, height: 4)), with: .color(core))
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// 期間限定の販売のお知らせ(クリスマスなど)。「あそぶ」画面の上に、目立つ赤い札を1枚だけ出す。
/// 出すのは、その期間が販売中(SeasonConfig。売り場と同じスイッチ)で、まだ買えるものが残っている人にだけ。
/// 期間が終わるか、全部入り・永久買い切りパックを持っていれば、何も出ない(場所も取らない)。
/// 広告(世界の一覧の中のネイティブ広告)とは離れた場所なので、広告と並ぶことはない
struct SeasonPromoBanner: View {
    @EnvironmentObject private var seasons: SeasonConfig
    @EnvironmentObject private var cosmetics: CosmeticsStore
    @State private var showShop = false
    @State private var focus = "bosses"

    /// 札の色と、文字・ボタンの下に敷く濃い色(アプリのテーマに関係なく、この札はこの色)。クリスマスは赤、お正月は羊王の藍色
    private var red: Color { Color(UIColor(hex: season == .newyear ? 0x2E2C7C : 0xC8263A)) }
    private var shade: Color { Color(UIColor(hex: season == .newyear ? 0x14123C : 0x7A1020)) }

    /// その期間で、まだ買えるものが残っているか。全部入りのある期間は全部入り、無い期間(お正月)はボス
    private func hasSomethingToBuy(_ s: SaleSeason) -> Bool {
        if s.hasPack { return cosmetics.ownership.canBuy(.seasonPack(s)) }
        return BossCharacter.allCases.contains { $0.season == s && cosmetics.ownership.canBuy(.boss($0)) }
    }
    /// いま案内する期間(販売中で、まだ買えるものがある人)。複数あれば、新しい期間から
    private var season: SaleSeason? {
        SaleSeason.allCases.reversed().first { seasons.open.contains($0) && hasSomethingToBuy($0) }
    }
    /// ショップで開く場所。全部入りのある期間は全部入りのカード、無い期間はボスのカード
    private func shopFocus(_ s: SaleSeason) -> String {
        if s.hasPack { return "pack." + s.rawValue }
        return BossCharacter.allCases.first { $0.season == s }.map { "boss." + $0.productKey } ?? "bosses"
    }

    var body: some View {
        if let season {
            Button {
                gameTap()
                focus = shopFocus(season)
                showShop = true
            } label: {
                HStack(spacing: 6) {
                    // その期間のボスの絵(1コマ目)を大きく。絵のコマは余白が広い(浮いて動く分)ので、1.6 倍にして札で切る
                    if let boss = BossCharacter.allCases.first(where: { $0.season == season }), let art = BossSprites.shopArt(boss, awakened: false) {
                        Image(decorative: art.frames[0], scale: 1).interpolation(.none).resizable().scaledToFit()
                            .scaleEffect(1.6)
                            .frame(width: 84, height: 80)
                    } else {
                        Image(systemName: season == .newyear ? "sun.max.fill" : "snowflake").font(.system(size: 30, weight: .heavy)).foregroundStyle(.white).frame(width: 84, height: 80)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text("shop.boss.seasonal").font(.system(size: 10, weight: .black)).foregroundStyle(Color(UIColor(hex: 0x0A0818)))
                            .padding(.horizontal, 7).padding(.vertical, 2)
                            .background(Color(UIColor(hex: 0xFFD23F)), in: PixelRect(cornerRadius: 5))
                        // 見出しは、肩書き(小さく)と名前(大きく)の2段。1つの文にすると、幅が足りずに変な所で折れる
                        VStack(alignment: .leading, spacing: 0) {
                            Text(L("home.season.\(season.rawValue).kicker")).font(.display(12)).foregroundStyle(Color.white.opacity(0.92))
                                .lineLimit(1).minimumScaleFactor(0.7)
                            Text(L("home.season.\(season.rawValue).title")).font(.display(19)).foregroundStyle(.white)
                                .shadow(color: shade, radius: 0, x: 0, y: 2)
                                .lineLimit(1).minimumScaleFactor(0.6)
                        }
                        Text(L("home.season.\(season.rawValue).body")).font(.system(size: 11.5, weight: .bold)).foregroundStyle(Color.white.opacity(0.9))
                            .lineLimit(2).minimumScaleFactor(0.85).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 4)
                    // 押せる場所だと分かるように、白いボタンの形にする(札のどこを押しても同じ)
                    Text("home.season.cta").font(.display(13)).foregroundStyle(red).lineLimit(1).minimumScaleFactor(0.7)
                        .padding(.vertical, 8).padding(.horizontal, 10)
                        .background(Color.white, in: PixelRect(cornerRadius: 10))
                        .background(PixelRect(cornerRadius: 10).fill(shade).offset(y: 3))
                        .padding(.bottom, 3)
                }
                .padding(.top, 13).padding(.bottom, 8).padding(.leading, 4).padding(.trailing, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background { SeasonBannerBackdrop(season: season) }
                .background(red)
                .clipShape(PixelRect(cornerRadius: 16))
                .overlay(PixelRect(cornerRadius: 16).strokeBorder(Color.white.opacity(0.92), lineWidth: 2))
                .hardShadow(radius: 16)
                .padding(.bottom, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.season.\(season.rawValue)")
            .sheet(isPresented: $showShop) { ShopView(initialTab: .bosses, focus: focus) }
        }
    }
}

/// 期間限定のお知らせの札の飾り: 上のふちに白と緑のしま(キャンディケイン風)、全体に雪の点。動かさない(軽くするため)
private struct SeasonBannerBackdrop: View {
    var season: SaleSeason = .xmas
    var body: some View {
        Canvas { ctx, size in
            if season == .newyear {
                // お正月: 夜空の星(金と白の点)と、上のふちの紅白のしま(しめ縄の色)。動かさない
                var seed: UInt64 = 20270101
                func next() -> Double { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Double(seed >> 33) / Double(1 << 31) }
                for i in 0..<40 {
                    let x = next() * Double(size.width), y = next() * Double(size.height), r = 0.8 + next() * 1.0
                    let c: Color = i % 3 == 0 ? Color(UIColor(hex: 0xFFE282)) : .white
                    ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(c.opacity(0.3 + next() * 0.4)))
                }
                let h: Double = 7, w: Double = 11
                ctx.fill(Path(CGRect(x: 0, y: 0, width: Double(size.width), height: h)), with: .color(.white))
                var x = -h, k = 0
                while x < Double(size.width) + h {
                    if k % 2 == 0 {
                        var p = Path()
                        p.move(to: CGPoint(x: x, y: h)); p.addLine(to: CGPoint(x: x + h, y: 0))
                        p.addLine(to: CGPoint(x: x + h + w, y: 0)); p.addLine(to: CGPoint(x: x + w, y: h)); p.closeSubpath()
                        ctx.fill(p, with: .color(Color(UIColor(hex: 0xE83840))))
                    }
                    x += w; k += 1
                }
                return
            }
            // 雪の点(場所は決め打ち。毎回同じ絵になる)
            var seed: UInt64 = 20261225
            func next() -> Double { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Double(seed >> 33) / Double(1 << 31) }
            for _ in 0..<46 {
                let x = next() * Double(size.width), y = next() * Double(size.height), r = 0.8 + next() * 1.0
                ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(.white.opacity(0.25 + next() * 0.3)))
            }
            // 上のふちのしま(幅 7)。斜めの平行四辺形を、白と緑で交互に並べる
            let h: Double = 7, w: Double = 11
            ctx.fill(Path(CGRect(x: 0, y: 0, width: Double(size.width), height: h)), with: .color(.white))
            var x = -h, k = 0
            while x < Double(size.width) + h {
                if k % 2 == 0 {
                    var p = Path()
                    p.move(to: CGPoint(x: x, y: h)); p.addLine(to: CGPoint(x: x + h, y: 0))
                    p.addLine(to: CGPoint(x: x + h + w, y: 0)); p.addLine(to: CGPoint(x: x + w, y: h)); p.closeSubpath()
                    ctx.fill(p, with: .color(Color(UIColor(hex: 0x2FA35A))))
                }
                x += w; k += 1
            }
        }
        .accessibilityHidden(true)
    }
}

/// 「あそぶ」画面の上の札3枚: 毎日のごほうび・スワイプ弾幕の今月のランキング戦・友だち招待。
/// ランキングと招待は奥の画面にしか入口がなく気づかれにくいので、ここに出しっぱなしにする。場所を取らないように横に3つ並べる
struct HomePromoCards: View {
    @EnvironmentObject private var swipeConfig: SwipeConfig
    @EnvironmentObject private var auth: AuthService
    @EnvironmentObject private var rewards: RewardStore
    @EnvironmentObject private var ads: AdsService
    @EnvironmentObject private var purchases: PurchaseService
    @Environment(\.scenePhase) private var scenePhase
    @State private var showPrizes = false
    @State private var showInvite = false
    @State private var busy = false

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            if let next = rewards.upcoming.first { dailyTile(next) }
            if swipeConfig.enabled {
                tile(id: "ranking", color: GameStyle.yellow, title: "home.promo.ranking.title", sub: Text("home.promo.ranking.body"),
                     icon: AnyView(symbol("trophy.fill", GameStyle.yellow))) { showPrizes = true }
            }
            tile(id: "invite", color: GameStyle.green, title: "home.promo.invite.title", sub: Text("home.promo.invite.body"),
                 icon: AnyView(symbol("person.2.fill", GameStyle.green))) { showInvite = true }
        }
        .onAppear { rewards.refreshDay() }
        .onChange(of: scenePhase) { if $0 == .active { rewards.refreshDay() } }
        .sheet(isPresented: $showPrizes) {
            SeasonPrizesView(openRanking: { NotificationService.shared.onOpenSwipe?() })
        }
        .sheet(isPresented: $showInvite) { InviteView().environmentObject(auth).environmentObject(CosmeticsStore.shared) }
    }

    /// 毎日のごほうび: 受け取れる日は押すと受け取る(広告削除の購入者は広告なし)。受け取ったあとは「もう1つ」(1日3つまで)。
    /// 全部受け取ったら「受け取り済み」で押せない
    private func dailyTile(_ next: Reward) -> some View {
        let available = rewards.canClaim || rewards.canClaimExtra
        let ready = available && (purchases.isPremium || ads.isReady) && !busy
        // 広告がまだ用意できていないときは「準備中」と出して暗くする(押せないのに押せそうに見えていた)
        let waitingAd = available && !purchases.isPremium && !ads.isReady
        let sub: Text = waitingAd ? Text("daily.loading")
            : rewards.canClaim ? Text(purchases.isPremium ? "daily.claim.free" : "daily.claim.ad")
            : rewards.canClaimExtra ? Text("home.daily.extra \(rewards.extraLeft)") : Text("home.daily.done")
        return tile(id: "daily", color: GameStyle.yellow, title: "daily.title", sub: sub,
                    icon: AnyView(RewardSwatch(reward: next, size: 30)), dim: !available || waitingAd) {
            Task { await claim() }
        }
        .disabled(!ready)
        .accessibilityIdentifier("home.daily.claim")
    }

    private func claim() async {
        busy = true
        defer { busy = false }
        await rewards.claimFromButton(ads: ads, purchases: purchases)
    }

    private func symbol(_ name: String, _ color: Color) -> some View {
        Image(systemName: name).font(.system(size: 15, weight: .heavy)).foregroundStyle(color)
            .frame(width: 30, height: 30)
            .background(color.opacity(0.16), in: PixelRect(cornerRadius: 9))
    }

    private func tile(id: String, color: Color, title: LocalizedStringKey, sub: Text, icon: AnyView, dim: Bool = false,
                      open: @escaping () -> Void) -> some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 6) {
                icon
                VStack(alignment: .leading, spacing: 1) {
                    // 長い言語(ドイツ語・ロシア語など)で、縮めすぎて読めなくならないように、題は2行まで折り返す。縮めるのは少しだけ
                    Text(title).font(.system(size: 12, weight: .heavy)).foregroundStyle(GameStyle.text)
                        .lineLimit(2).minimumScaleFactor(0.85).fixedSize(horizontal: false, vertical: true)
                    sub.font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                        .lineLimit(3).minimumScaleFactor(0.9).fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(10)
            .background(GameStyle.panel, in: PixelRect(cornerRadius: 12))
            .overlay(PixelRect(cornerRadius: 12).stroke(color.opacity(dim ? 0.2 : 0.5)))
            .opacity(dim ? 0.6 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.promo.\(id)")
    }
}

/// フォルダの札に、マイステージをドラッグで落とせるようにする(1.5.1)。重ねている間は札を光らせて少し大きくする
struct FolderDropTarget: ViewModifier {
    /// nil は「すべて」(フォルダから出す)
    let folder: String?
    @Binding var target: String?
    let onDrop: (UUID) -> Void

    private var key: String { folder ?? "" }

    func body(content: Content) -> some View {
        content
            .padding(3)
            .overlay(PixelRect(cornerRadius: 12).stroke(GameStyle.yellow, lineWidth: 2).opacity(target == key ? 1 : 0))
            .scaleEffect(target == key ? 1.12 : 1)
            .animation(.easeOut(duration: 0.15), value: target == key)
            .onDrop(of: ["public.plain-text", "public.utf8-plain-text"], isTargeted: Binding(get: { target == key }, set: { on in
                if on { target = key } else if target == key { target = nil }
            })) { providers in
                guard let p = providers.first else { return false }
                _ = p.loadObject(ofClass: NSString.self) { obj, _ in
                    guard let s = obj as? String, let id = UUID(uuidString: s) else { return }
                    DispatchQueue.main.async { gameTap(); onDrop(id) }
                }
                return true
            }
    }
}

#if DEBUG
/// 画面確認用: 直近2秒の、1秒あたりの描画回数と、いちばん長く止まった時間(ミリ秒)
struct FrameMeter: View {
    private final class Link: NSObject, ObservableObject {
        @Published var text = "fps -"
        private var link: CADisplayLink?, last = 0.0, start = 0.0, n = 0, worst = 0.0
        func begin() {
            guard link == nil else { return }
            link = CADisplayLink(target: self, selector: #selector(tick)); link?.add(to: .main, forMode: .common)
        }
        @objc private func tick(_ l: CADisplayLink) {
            if last > 0 { worst = max(worst, l.timestamp - last) } else { start = l.timestamp }
            last = l.timestamp; n += 1
            if l.timestamp - start >= 2 { text = String(format: "fps %.0f worst %.0fms", Double(n) / (l.timestamp - start), worst * 1000); n = 0; worst = 0; start = l.timestamp }
        }
    }
    @StateObject private var link = Link()
    var body: some View { Text(link.text).font(.caption).accessibilityIdentifier("frame.meter").onAppear { link.begin() } }
}
#endif
