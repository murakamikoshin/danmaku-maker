import SwiftUI
import SpriteKit
import DanmakuCore

struct PlayResult {
    var outcome: Outcome
    var time: Double
    /// クリアまでの固定ステップ数(ランキングの記録に使う)
    var ticks: Int
    var hp: Int
    var duration: Int
    var isBoss: Bool
    var isDamage: Bool
    var damage: Int
    var shot: ShotType
    /// 復活を使ったか(使ったクリアは、ランキングとクリア数に数えない)
    var revived = false
    /// 「雑魚を全部倒したら次へ」の場面で終わったか(クリア・時間切れの文を変える)
    var byMooks = false
    /// 遊んだ月(ランダムの狙い方の並びを決める。記録を送るとき、サーバーが同じ月で再生して確かめる)
    var month = 0
}

/// ランキングに記録するために必要な情報(世界のステージを遊んでいるとき)
struct RankingContext {
    var stageID: String
    var stage: Stage
}

@MainActor
final class PlayModel: ObservableObject {
    let stage: Stage
    private let loadout: Loadout
    var onResult: ((PlayResult, [Move]) -> Void)?
    @Published private(set) var scene: GameScene
    @Published private(set) var generation = 0
    @Published private(set) var remaining: Double
    @Published private(set) var result: PlayResult?
    /// 結果が出たプレイの操作記録(ランキングへ送るため)
    @Published private(set) var finalMoves: [Move] = []
    /// ボスのお試し: 広告1回で3回遊べる(最初の1回 + もう一度2回)。残りの「もう一度」の回数
    @Published var trialFreeRetries = 2
    @Published private(set) var lifeLeft: Int
    @Published private(set) var damage = 0
    /// 被弾したときの「復活しますか？」の表示
    @Published private(set) var reviveOffer = false
    /// 復活を出せるか（テストプレイでは出さない。広告の準備ができているか／購入者かは view 側で判定）
    var canRevive: () -> Bool = { false }
    private var usedAdRevive = false
    /// このプレイで、復活を使ったか(広告でも、広告削除の購入者の無料復活でも)
    private var revivedThisRun = false
    private var pending: PlayResult?
    private var pendingMoves: [Move] = []

    /// エディタの「段階からテスト」: ボスを第何段階から始めるか(1 は最初から)
    private let startPhase: Int

    init(stage: Stage, loadout: Loadout = Loadout(), startPhase: Int = 1) {
        self.stage = stage
        self.loadout = loadout
        self.startPhase = startPhase
        remaining = stage.isUnlimitedTime ? 0 : Double(stage.durationSec)
        lifeLeft = stage.effectiveLifeCount
        scene = GameScene(stage: stage, loadout: loadout, effects: CosmeticsStore.shared.effectsOn, rewardFX: RewardFX.resolved(for: stage))
        scene.startAtPhase(startPhase)
        wire()
    }

    private func wire() {
        scene.onTime = { [weak self] t in
            guard let self else { return }
            let rounded = (t * 10).rounded() / 10
            if rounded != self.remaining { self.remaining = rounded }
        }
        scene.onStatus = { [weak self] left, _, dmg in
            guard let self else { return }
            if left != self.lifeLeft { self.lifeLeft = left }
            if dmg != self.damage { self.damage = dmg }
        }
        scene.onFinish = { [weak self] sim, moves in
            guard let self else { return }
            let r = PlayResult(outcome: sim.outcome, time: max(0, sim.t), ticks: sim.tick, hp: sim.hp,
                               duration: sim.stage.durationSec, isBoss: sim.stage.hasRanking, isDamage: sim.stage.mode == .damage,
                               damage: sim.damageDealt, shot: sim.shotType, revived: self.revivedThisRun, byMooks: sim.clearsByMooks, month: sim.month)
            if sim.outcome == .hit { AudioManager.shared.se(.hit) }
            if sim.outcome == .hit, self.canRevive() {
                self.pending = r; self.pendingMoves = moves
                self.reviveOffer = true
            } else {
                self.finalMoves = moves
                self.result = r
                self.onResult?(r, moves)
            }
        }
    }

    /// 復活する（広告を見終えたあと／購入者）
    func revive(free: Bool) {
        revivedThisRun = true
        if !free { usedAdRevive = true }
        reviveOffer = false
        pending = nil
        scene.revive()
    }

    func giveUp() {
        reviveOffer = false
        if let r = pending { finalMoves = pendingMoves; result = r; onResult?(r, pendingMoves) }
        pending = nil
    }

    /// 広告での復活は1プレイ1回まで
    var adReviveAvailable: Bool { !usedAdRevive }

    func restart() {
        usedAdRevive = false
        revivedThisRun = false
        reviveOffer = false
        pending = nil
        result = nil
        finalMoves = []
        remaining = stage.isUnlimitedTime ? 0 : Double(stage.durationSec)
        lifeLeft = stage.effectiveLifeCount
        damage = 0
        scene = GameScene(stage: stage, loadout: loadout, effects: CosmeticsStore.shared.effectsOn, rewardFX: RewardFX.resolved(for: stage))
        scene.startAtPhase(startPhase)
        generation += 1
        wire()
    }
}

struct PlayView: View {
    let title: String
    let isTest: Bool
    /// ショップのボスのお試し(テストプレイと同じく記録・全画面広告・復活なし。もう一度はリワード広告を見てから)
    let trial: Bool
    /// テストプレイを途中(第2段階・2つ目の場面など)から始めたか。クリアしても、投稿できるクリア確認にはならない
    let partialTest: Bool
    let share: ShareContext?
    let ranking: RankingContext?
    let onStart: (() -> Void)?
    let onExit: () -> Void
    @StateObject private var model: PlayModel
    @State private var startedOnce = false
    @State private var leavingResult = false
    @EnvironmentObject private var ads: AdsService
    @EnvironmentObject private var purchases: PurchaseService
    @State private var showStore = false
    /// この結果画面に、レクタングル広告を出してよいか(結果が出たときに決める)
    @State private var mrecAllowed = false

    init(stage: Stage, title: String, isTest: Bool = false, trial: Bool = false, customs: CustomImageChoice = .none, share: ShareContext? = nil, ranking: RankingContext? = nil,
         startPhase: Int = 1, partialTest: Bool = false, onStart: (() -> Void)? = nil, onResult: ((PlayResult, [Move]) -> Void)? = nil, onExit: @escaping () -> Void) {
        self.title = title
        self.isTest = isTest || trial
        self.trial = trial
        self.partialTest = partialTest
        self.share = share
        self.ranking = ranking
        self.onStart = onStart
        self.onExit = onExit
        // StateObject の中身は、最初の1回だけ作る(ここで作ると、親の再描画のたびに使われないゲーム画面ができて、重くなる・音が鳴る)
        _model = StateObject(wrappedValue: {
            let m = PlayModel(stage: stage, loadout: CosmeticsStore.shared.forPlay(stage: stage, isTest: isTest || trial, customs: customs), startPhase: startPhase)
            m.onResult = onResult
            return m
        }())
    }

    var body: some View { screenContent.hidesBannerWhileShown() }

    /// ゲーム画面の外を触ったときも、自機を動かす(画面の中と同じ動き)。見た目は変えない
    private var outsideDragArea: some View {
        Color.clear
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .global)
                .onChanged { model.scene.externalDrag(to: $0.location) }
                .onEnded { _ in model.scene.externalDrag(to: nil) })
    }

    private var screenContent: some View {
        VStack(spacing: 0) {
            topBar
            hud
            SpriteView(scene: model.scene, preferredFramesPerSecond: UIScreen.main.maximumFramesPerSecond >= 120 ? 120 : 60, options: [.ignoresSiblingOrder],
                       debugOptions: Self.debugOptions)
                .id(model.generation)
                .aspectRatio(CGFloat(DanmakuConfig.width / DanmakuConfig.height), contentMode: .fit)
                .overlay {
                    if model.reviveOffer {
                        ReviveView(isPremium: purchases.isPremium, price: purchases.priceText,
                                   onRevive: { Task { await revive() } }, onGiveUp: { model.giveUp() }, onStore: { showStore = true })
                    }
                }
                .overlay {
                    if let r = model.result {
                        ResultView(result: r, isTest: isTest, trial: trial, partialTest: partialTest, mrecUnitID: mrecAllowed ? ads.mrecUnitID : nil, share: share, ranking: ranking, moves: model.finalMoves, boss: model.stage.usedBosses.first,
                                   retry: { leaveResult { await retryWithAdBreak() } },   // もう一度は、3回続けるごとに全画面広告を挟む
                                   back: { leaveResult { await adBreak(); onExit() } },
                                   trialNeedsAd: model.trialFreeRetries == 0, trialFreeLeft: model.trialFreeRetries)
                    }
                }
                .frame(maxHeight: .infinity)
                .background(outsideDragArea)   // ゲーム画面の上下の余白

            Text("play.hint")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .background(outsideDragArea)   // 説明の行を触っても、自機が動く
        }
        .background(GameStyle.night.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onAppear {
            if !startedOnce { startedOnce = true; onStart?() }
            AudioManager.shared.play(.forNumber(model.stage.effectiveBGM))
            // PlayView を丸ごと捕まえると PlayModel → この処理 → PlayView → PlayModel の輪になり、ゲーム画面が片付かない
            let test = isTest, purchases = purchases, ads = ads
            model.canRevive = { [weak model] in
                guard let model else { return false }
                return !test && (purchases.isPremium || (ads.isReady && model.adReviveAvailable))
            }
        }
        .sheet(isPresented: $showStore) { StoreView() }
        .onChange(of: model.result?.outcome) { outcome in
            guard let outcome else { return }
            AudioManager.shared.stopBGM()
            AudioManager.shared.se(outcome == .cleared ? .clear : .fail)
            if !isTest { ads.countPlay() }
            // 世界のステージをクリアした、気分の良い瞬間に、評価をお願いする(出すかどうかは ReviewPrompt の決まりと Apple が決める)
            if outcome == .cleared, ranking != nil, !isTest, !trial { ReviewPrompt.maybeAsk(.firstWorldClear) }
            // 広告削除の購入者・テストプレイ・このあと全画面広告が出る回には、結果画面のレクタングルを出さない
            mrecAllowed = !isTest && !purchases.isPremium && ads.canShowBanner && !ads.interstitialIsDue
        }
        .onChange(of: model.generation) { _ in AudioManager.shared.play(.forNumber(model.stage.effectiveBGM)) }
        .onDisappear { AudioManager.shared.play(.menu) }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            Button { gameTap(); onExit() } label: {
                Image(systemName: "xmark").font(.system(size: 14, weight: .heavy)).foregroundStyle(GameStyle.text)
                    .frame(width: 36, height: 36)
                    .gamePanel(radius: 10, fill: GameStyle.panelHi)
                    .padding(4).contentShape(Rectangle()).padding(-4)   // 押せる範囲は 44pt
            }
            .buttonStyle(BounceButtonStyle())
            .accessibilityLabel(Text("play.quit"))
            .accessibilityIdentifier("play.quit")
            Text(title).font(.system(size: 16, weight: .heavy)).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
            Text((model.stage.isUnlimitedTime ? "∞ " : "") + String(format: "%.1f", model.remaining))
                .font(.system(size: 18, weight: .heavy, design: .monospaced))
                .foregroundStyle(GameStyle.yellow)
                .padding(.vertical, 5).padding(.horizontal, 12)
                .background(GameStyle.panelHi, in: PixelRect(cornerRadius: 8))
                .overlay(PixelRect(cornerRadius: 8).strokeBorder(GameStyle.edge, lineWidth: 2))
        }
        .foregroundStyle(GameStyle.text)
        .padding(.horizontal, 16).padding(.vertical, 8)
    }

    /// ライフ(ハート)・HP(目盛り)・ダメージの表示
    @ViewBuilder private var hud: some View {
        let stage = model.stage
        let showLife = stage.effectiveLifeCount > 1 || stage.effectiveLifeMode == .hp
        let showDamage = stage.mode == .damage
        if showLife || showDamage {
            HStack(spacing: 12) {
                if showLife { lifeView(stage) }
                Spacer(minLength: 0)
                if showDamage {
                    HStack(spacing: 6) {
                        Image(systemName: "bolt.fill").foregroundStyle(GameStyle.yellow)
                        Text(model.damage, format: .number)
                            .font(.system(size: 20, weight: .heavy)).foregroundStyle(GameStyle.text)
                            .compatNumericTransition()
                    }
                    .padding(.vertical, 4).padding(.horizontal, 12)
                    .background(GameStyle.panelHi, in: PixelRect(cornerRadius: 8))
                    .accessibilityIdentifier("play.damage")
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 6)
        }
    }

    @ViewBuilder private func lifeView(_ stage: Stage) -> some View {
        let max = stage.effectiveLifeCount
        if stage.effectiveLifeMode == .lives {
            // 1UP で最初より増えたときは、増えた分のハートも出す
            let max = Swift.max(max, model.lifeLeft)
            HStack(spacing: 4) {
                ForEach(0..<max, id: \.self) { i in
                    Image(systemName: i < model.lifeLeft ? "heart.fill" : "heart")
                        .font(.system(size: 18))
                        .foregroundStyle(i < model.lifeLeft ? GameStyle.pinkColor : Color.white.opacity(0.3))
                }
            }
            .animation(.spring(response: 0.3, dampingFraction: 0.5), value: model.lifeLeft)
        } else {
            HStack(spacing: 2) {
                ForEach(0..<max, id: \.self) { i in
                    PixelRect(cornerRadius: 2)
                        .fill(i < model.lifeLeft ? GameStyle.green : Color.white.opacity(0.15))
                        .frame(width: max > 12 ? 7 : 10, height: 14)
                }
            }
            .padding(4)
            .background(Color.black.opacity(0.35), in: PixelRect(cornerRadius: 6))
            .animation(.easeOut(duration: 0.2), value: model.lifeLeft)
        }
    }

    /// 結果画面から進む(もう一度・戻る)。広告を待っている間に続けて押されても、1回だけにする(始まったプレイに広告が重ならないように)
    private func leaveResult(_ next: @escaping () async -> Void) {
        guard !leavingResult else { return }
        leavingResult = true
        Task { await next(); leavingResult = false }
    }

    /// 結果画面から次へ進むときの全画面広告。広告削除の購入者・テストプレイには出さない
    private func adBreak() async {
        guard !isTest, !purchases.isPremium else { return }
        await ads.showInterstitialIfDue()
    }

    /// 「もう一度」。広告削除の購入者・テストプレイ以外は、続けて3回押すごとに全画面広告を出してから始める
    private func retryWithAdBreak() async {
        // ボスのお試し: もう一度遊ぶにも、リワード広告を見る(広告削除の購入者はそのまま)
        // 広告1回で3回まで遊べる(すぐ負けるたびに広告になって、買う前にやめてしまわないように)
        if trial, !purchases.isPremium {
            if model.trialFreeRetries > 0 {
                model.trialFreeRetries -= 1
            } else {
                guard await ads.showRewarded() else { return }
                model.trialFreeRetries = 2
            }
            model.restart(); onStart?()
            return
        }
        if !isTest, !purchases.isPremium {
            if ads.countRetryIsDue() { await ads.showInterstitialNow() }
        }
        model.restart(); onStart?()
    }

    private func revive() async {
        if purchases.isPremium { model.revive(free: true); return }
        if await ads.showRewarded() { model.revive(free: false) }
    }

    private static var debugOptions: SpriteView.DebugOptions {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-no-debug-overlay") ? [] : [.showsFPS, .showsNodeCount]
        #else
        []
        #endif
    }
}

// MARK: 結果

struct ResultView: View {
    let result: PlayResult
    var isTest = false
    /// ショップのボスのお試し(isTest と一緒に true)
    var trial = false
    /// 途中から始めたテストプレイ(クリアしても、投稿できるようにはならない)
    var partialTest = false
    /// 結果のパネルの下に出すレクタングル広告のユニット ID(nil は出さない)。下に空きがあるときだけ出す
    var mrecUnitID: String?
    var share: ShareContext?
    var ranking: RankingContext?
    var moves: [Move] = []
    /// このステージのボスがキャラクターなら、それ(クリア画面から「このボスを使う」でショップへ行ける)
    var boss: BossCharacter?
    let retry: () -> Void
    let back: () -> Void

    @EnvironmentObject private var cosmetics: CosmeticsStore
    @EnvironmentObject private var seasons: SeasonConfig
    @State private var showBossShop = false
    @EnvironmentObject private var rewardStore: RewardStore
    @EnvironmentObject private var ads: AdsService
    @EnvironmentObject private var purchases: PurchaseService
    @State private var claiming = false
    /// ボスのお試しで、次の「もう一度」に広告が要るか(広告1回で3回遊べる)
    var trialNeedsAd = true
    /// ボスのお試しで、広告なしで遊べる残りの「もう一度」の回数
    var trialFreeLeft = 0
    /// レクタングル広告: 結果の画面の高さと、パネルの高さ(空きがあるときだけ出す。一度出したら、パネルが伸びても消さない)
    @State private var areaHeight: CGFloat = 0
    @State private var panelHeight: CGFloat = 0
    @State private var mrecShown = false
    private var win: Bool { result.outcome == .cleared }
    private var timeText: String { String(format: "%.1f", result.time) }

    private var headline: String {
        switch result.outcome {
        case .cleared: return L(result.isDamage ? "result.damage.win" : result.isBoss ? "result.boss.win" : "result.clear")
        case .timeUp: return L(result.byMooks ? "result.timeup.mooks" : "result.timeup")
        default: return L("result.hit")
        }
    }

    private var message: String {
        if trial { return L(win ? "result.trial.ok" : "result.trial.ng") }
        if isTest { return L(win ? (partialTest ? "result.test.partial" : "result.test.ok") : "result.test.ng") }
        switch result.outcome {
        case .cleared:
            if result.isDamage { return L("result.msg.damage") }
            if result.isBoss { return String(format: L("result.msg.boss"), RankingService.clearSecondsText(ticks: result.ticks)) }   // ランキングの記録と同じ表示
            return result.byMooks ? String(format: L("result.msg.mooks"), timeText) : String(format: L("result.msg.survive"), result.duration)
        case .timeUp: return result.byMooks ? L("result.msg.timeup.mooks") : String(format: L("result.msg.timeup"), result.hp)
        default: return String(format: L("result.msg.hit"), timeText)
        }
    }

    var body: some View {
        ZStack {
            GameStyle.night.opacity(0.78)
            ScrollView {
                VStack(spacing: 14) {
                    // 広告でもらった称号(自分の画面だけ)
                    if !isTest, let badge = rewardStore.selected(.badge) {
                        HStack(spacing: 8) {
                            RewardSwatch(reward: badge, size: 34)
                            Text(RewardArt.name(badge)).font(.system(size: 13, weight: .heavy)).foregroundStyle(RewardArt.color(badge))
                        }
                        .accessibilityIdentifier("result.badge")
                    }
                    Text(headline)
                        .font(.display(34)).multilineTextAlignment(.center).minimumScaleFactor(0.6)
                        .thick(win ? GameStyle.yellow : GameStyle.pinkColor, shade: win ? GameStyle.yellowShade : GameStyle.pinkShade, depth: 4)
                        .accessibilityIdentifier("result.headline")
                    if win && result.isDamage {
                        VStack(spacing: 0) {
                            Text("result.damage.label").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary)
                            Text(result.damage, format: .number)
                                .font(.display(41)).foregroundStyle(GameStyle.text)
                        }
                    } else if win && result.isBoss {
                        VStack(spacing: 0) {
                            Text("result.time.label").font(.system(size: 12, weight: .bold)).foregroundStyle(.secondary)
                            Text(timeText + L("unit.s")).font(.display(41)).foregroundStyle(GameStyle.text)
                        }
                    }
                    Text(message).font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary).multilineTextAlignment(.center)

                    if result.revived && win && !isTest {
                        Label("result.revived", systemImage: "arrow.counterclockwise.circle.fill")
                            .font(.system(size: 12, weight: .bold)).foregroundStyle(GameStyle.cyanColor)
                            .padding(.vertical, 6).padding(.horizontal, 12).background(GameStyle.cyanColor.opacity(0.14), in: PixelRect(cornerRadius: 8))
                    }
                    if !isTest, win, result.isBoss, ranking != nil {
                        if result.revived {
                            Text("ranking.revived").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        } else if let ranking {
                            RankingSubmitPanel(context: ranking, result: result, moves: moves)
                        }
                    }

                    if let share, !isTest {
                        let text = ShareText.player(share, result: result)
                        HStack(spacing: 8) {
                            CompatShareLink(item: text) { smallButton("detail.share", "square.and.arrow.up") }
                            if let url = ShareText.xIntentURL(text) { Link(destination: url) { smallButton("detail.share.x", "xmark") } }
                        }
                        InviteShareHint()
                    }
                    if win, !isTest, rewardStore.canClaim || (rewardStore.justClaimed != nil && rewardStore.canClaimExtra), let next = rewardStore.upcoming.first {
                        // クリアしたごほうびに、今日の報酬を広告つきでその場で受け取れる。受け取ったあとは「もう1つ」(1日3つまで)
                        let ready = purchases.isPremium || ads.isReady
                        let title: LocalizedStringKey = rewardStore.canClaim ? (purchases.isPremium ? "daily.claim.free" : "daily.claim.ad")
                            : purchases.isPremium ? "daily.extra.free \(rewardStore.extraLeft)" : "daily.extra.ad \(rewardStore.extraLeft)"
                        HStack(spacing: 12) {
                            RewardSwatch(reward: next, size: 44)
                            GameActionButton(title: title,
                                             systemImage: purchases.isPremium ? "gift.fill" : "play.rectangle.fill", fill: GameStyle.reward) {
                                Task { await claimReward() }
                            }
                            .disabled(!ready || claiming).opacity(ready && !claiming ? 1 : 0.5)
                            .accessibilityIdentifier(rewardStore.canClaim ? "result.claim" : "result.extra")
                        }
                    } else if win, !isTest, rewardStore.justClaimed != nil {
                        Label("daily.claimed", systemImage: "checkmark.circle.fill")
                            .font(.system(size: 13, weight: .bold)).foregroundStyle(GameStyle.green)
                    }
                    if win, !isTest, BossCharacter.editorEnabled, let boss, !cosmetics.ownership.has(boss) {
                        // ボスを倒したあと、自分のステージにも置きたくなったときの入り口
                        GameActionButton(title: "result.useboss", systemImage: "crown.fill", fill: GameStyle.cyan) { showBossShop = true }
                            .accessibilityIdentifier("result.useboss")
                    }
                    HStack(spacing: 10) {
                        if trial && !purchases.isPremium && trialNeedsAd {
                            // お試しのもう一度は、広告1回で3回分
                            GameActionButton(title: "result.trial.retry", systemImage: "play.rectangle.fill", fill: GameStyle.reward, enabled: ads.isReady, action: retry)
                                .accessibilityIdentifier("result.retry")
                        } else if trial && !purchases.isPremium {
                            // お試しの残り回数を出す(3回目のあと、急に広告のボタンに変わって驚かないように)
                            GameActionButton(title: "result.trial.free \(trialFreeLeft)", systemImage: "arrow.counterclockwise", fill: GameStyle.accent, action: retry)
                                .accessibilityIdentifier("result.retry")
                        } else {
                            GameActionButton(title: "result.retry", systemImage: "arrow.counterclockwise", fill: GameStyle.accent, action: retry)
                                .accessibilityIdentifier("result.retry")
                        }
                        Button { gameTap(); back() } label: {
                            Text("result.back").font(.display(14)).foregroundStyle(GameStyle.text)
                                .frame(maxWidth: .infinity).padding(.vertical, 13)
                                .background(KeyCap(fill: GameStyle.panelHi, radius: 14)).padding(.bottom, 4)
                        }
                        .buttonStyle(BounceButtonStyle())
                        .accessibilityIdentifier("result.back")
                    }
                }
                .padding(20)
                .gamePanel(radius: 22, edge: win ? GameStyle.yellow : GameStyle.edge)
                .hardShadow(radius: 22, depth: 5)
                .background(GeometryReader { g in Color.clear.onAppear { panelHeight = g.size.height }.onChange(of: g.size.height) { panelHeight = $0 } })
                .padding(24)
                if let unit = mrecUnitID, mrecShown {
                    // ボタンから離して、パネルの下に置く(押し間違いを防ぐ。1.4.2 から間を 24pt にし、結果が出て 1 秒たってから出す)。「広告」の印つき
                    VStack(spacing: 4) {
                        Text("ad.badge").font(.system(size: 10, weight: .heavy)).foregroundStyle(.secondary)
                        MrecAdView(unitID: unit)
                            .frame(width: MrecAdView.size.width, height: MrecAdView.size.height)
                    }
                    .padding(.top, 24).padding(.bottom, 16)
                    .transition(.opacity)
                    .accessibilityIdentifier("result.mrec")
                }
            }
            .compatBounceBasedOnSize()
        }
        .background(GeometryReader { g in Color.clear.onAppear { areaHeight = g.size.height }.onChange(of: g.size.height) { areaHeight = $0 } })
        .onChange(of: mrecFits) { if $0 { showMrecSoon() } }
        .onAppear { if mrecFits { showMrecSoon() } }
        .sheet(isPresented: $showBossShop) { ShopView(initialTab: .bosses, focus: boss.map { seasons.shopFocus(for: $0) }) }   // 期間外の限定ボスは、永久買い切りパックへ
    }

    /// パネルの下に、レクタングル(印と余白を含めて約 290pt)が収まるか。小さい画面や、パネルが長いときは出さない
    private var mrecFits: Bool {
        guard mrecUnitID != nil, areaHeight > 0, panelHeight > 0, MrecAdView.size.width + 16 <= UIScreen.main.bounds.width else { return false }
        return areaHeight - (panelHeight + 48) >= MrecAdView.size.height + 60
    }

    /// 結果が出てすぐの指の動き(ボタンを押そうとした指)が広告に当たらないよう、1 秒待ってから出す
    private func showMrecSoon() {
        guard !mrecShown else { return }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            withAnimation(.easeIn(duration: 0.25)) { mrecShown = true }
        }
    }

    private func claimReward() async {
        claiming = true
        defer { claiming = false }
        await rewardStore.claimFromButton(ads: ads, purchases: purchases)
    }

    private func smallButton(_ title: LocalizedStringKey, _ image: String) -> some View {
        Label(title, systemImage: image).font(.system(size: 13, weight: .heavy)).foregroundStyle(GameStyle.text)
            .padding(.vertical, 8).padding(.horizontal, 14)
            .background(GameStyle.panelHi, in: PixelRect(cornerRadius: 8))
            .overlay(PixelRect(cornerRadius: 8).stroke(GameStyle.edge))
    }
}

struct ReviveView: View {
    let isPremium: Bool
    let price: String?
    let onRevive: () -> Void
    let onGiveUp: () -> Void
    let onStore: () -> Void

    var body: some View {
        ZStack {
            GameStyle.night.opacity(0.78)
            VStack(spacing: 14) {
                Text("result.hit")
                    .font(.display(34)).multilineTextAlignment(.center).minimumScaleFactor(0.6)
                    .thick(GameStyle.pinkColor, shade: GameStyle.pinkShade, depth: 4)
                GameActionButton(title: isPremium ? "revive.free" : "revive.ad", systemImage: "play.rectangle.fill", fill: GameStyle.cyan, action: onRevive)
                    .accessibilityIdentifier("revive.button")
                Button { gameTap(); onGiveUp() } label: {
                    Text("revive.giveup").font(.display(14)).foregroundStyle(GameStyle.text)
                        .frame(maxWidth: .infinity).padding(.vertical, 13)
                        .background(KeyCap(fill: GameStyle.panelHi, radius: 14)).padding(.bottom, 4)
                }
                .buttonStyle(BounceButtonStyle())
                .accessibilityIdentifier("revive.giveup")
                if !isPremium {
                    Button(action: onStore) {
                        Text("revive.removeads").font(.system(size: 13, weight: .bold)).underline().foregroundStyle(GameStyle.yellow)
                    }
                }
            }
            .padding(22)
            .gamePanel(radius: 22)
            .hardShadow(radius: 22, depth: 5)
            .padding(30)
        }
    }
}
