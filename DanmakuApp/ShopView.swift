import SwiftUI
import PhotosUI
import DanmakuCore

/// ショップ。動く見本つきのカードを並べた画面で、見た目・撃ち方・自分の画像を買って、選ぶ
struct ShopView: View {
    @EnvironmentObject private var cosmetics: CosmeticsStore
    @EnvironmentObject private var purchases: PurchaseService
    @EnvironmentObject private var rewards: RewardStore
    @EnvironmentObject private var seasons: SeasonConfig
    /// ボスの売り場に並べる順。売り場に出すのは、いま販売中のボスと、持っている期間限定のボス。
    /// いま販売中で、まだ持っていない期間限定のボスは、いちばん上に(新しい期間から)
    private var shelfBosses: [BossCharacter] {
        let all = BossCharacter.allCases.filter { seasons.onShelf($0) || ($0.season != nil && cosmetics.ownership.has($0)) }
        let limited = all.filter { $0.season != nil && seasons.onShelf($0) && !cosmetics.ownership.has($0) }
        return Array(limited.reversed()) + all.filter { !limited.contains($0) }
    }
    @State private var showRemoveAds = false
    @State private var celebrate = false
    @State private var tab: ShopTab

    /// 開いたときに、自動で移動する商品のカード(エディタで持っていないパーツを押したとき、その商品まで連れていく)
    private let focus: String?

    init(initialTab: ShopTab = .deals, focus: String? = nil) {
        var start = focus.flatMap(ShopTab.containing) ?? initialTab
        var target = focus
        #if DEBUG
        // 画面確認・審査用スクリーンショット用: -shop-bosses でボスのタブ、-shop-focus <カード> でそのカードまで(製品ビルドには入らない)
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-shop-bosses") { start = .bosses }
        if let i = args.firstIndex(of: "-shop-focus"), args.indices.contains(i + 1) { target = args[i + 1]; start = ShopTab.containing(args[i + 1]) ?? start }
        #endif
        _tab = State(initialValue: start)
        self.focus = target
    }

    /// ショップの区切り。上のタブで切り替える
    enum ShopTab: Hashable {
        case deals, patterns, shots, looks, bosses, other

        /// 起動引数 -shop-focus で動かす先(画面確認用)が、どのタブにあるか
        static func containing(_ id: String) -> ShopTab? {
            switch id {
            case "lifetime", "packs": return .deals
            case "adpatterns", "patterns", "patterns2", "patterns3", "patterns4", "patterns5", "maker", "moves", "extras", "emitters", "bulletfx", "carrier": return .patterns
            case "talk", "removeads", "daily": return .other
            case "shots": return .shots
            case "customimages", "ships": return .looks
            case _ where id.hasPrefix("theme."): return .looks
            case "bosses": return .bosses
            case _ where id.hasPrefix("boss."): return .bosses
            case _ where id.hasPrefix("mooks.") || id.hasPrefix("pack."): return .bosses
            default: return nil
            }
        }
    }

    var body: some View {
        // ナビゲーションの入れ物で包まない(包むと、下の帯広告とタブの余白が中身に伝わらず、一番下のカードが帯広告の下に隠れていた)
        Group {
            VStack(spacing: 0) {
                header
                GameTabs(items: tabItems,
                         selection: $tab, idPrefix: "shop.tab",
                         badges: !purchases.isPremium && rewards.canClaim ? [.other] : [])
                    .padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 8)
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 26) {
                            content
                        }
                        // 下の帯広告とタブの分は、画面の外側(MainTabView)が空けるので、ここは少しだけ
                        .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 24)
                    }
                    .id(tab)
                    // 毎日のごほうびのお知らせから開いたときは、ごほうびのカードまで動かす
                    .onReceive(NotificationCenter.default.publisher(for: .openDailyReward)) { _ in
                        tab = .other
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { withAnimation { proxy.scrollTo("daily", anchor: .top) } }
                    }
                    .onAppear {
                        // 該当の商品のカードまで、自動で移動する(一覧は映るぶんだけ作るので、少し待ってから)
                        if let focus, ShopTab.containing(focus) == tab {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { withAnimation { proxy.scrollTo(focus, anchor: .top) } }
                        }
                    }
                }
            }
            .background(GameStyle.night.ignoresSafeArea())
            .overlay(alignment: .top) { GameStyle.night.ignoresSafeArea(edges: .top).frame(height: 1) }
            .compatHideNavigationBar()
            .task { await purchases.refresh() }
            .overlay {
                if celebrate {
                    ZStack {
                        ConfettiView()
                        Text("shop.got")
                            .font(.display(50)).lineLimit(1).minimumScaleFactor(0.5)
                            .thick(GameStyle.yellow, shade: GameStyle.yellowShade, depth: 6)
                            .transition(.scale.combined(with: .opacity))
                    }
                    .ignoresSafeArea()
                }
            }
            .onChange(of: purchases.celebration) { product in
                guard product != nil else { return }
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                AudioManager.shared.se(.get)
                withAnimation(.spring(response: 0.4, dampingFraction: 0.55)) { celebrate = true }
                Task {
                    try? await Task.sleep(nanoseconds: 2_600_000_000)
                    withAnimation { celebrate = false }
                    purchases.celebration = nil
                }
            }
        }
        .sheet(isPresented: $showRemoveAds) { StoreView() }
        .preferredColorScheme(.dark)
    }

    private var tabItems: [(ShopTab, LocalizedStringKey)] {
        var items: [(ShopTab, LocalizedStringKey)] = [(.deals, "shop.tab.deals"), (.patterns, "shop.tab.patterns"), (.shots, "shop.tab.shots"), (.looks, "shop.tab.looks")]
        if BossCharacter.editorEnabled { items.append((.bosses, "shop.tab.bosses")) }
        items.append((.other, "shop.tab.other"))
        return items
    }

    /// 上の見出し: 画面の名前と、購入の復元
    private var header: some View {
        VStack(spacing: 4) {
            HStack {
                Text("tab.shop").font(.display(24)).foregroundStyle(GameStyle.text)
                Spacer()
                Button { gameTap(); Task { await purchases.restore() } } label: {
                    Label("store.restore", systemImage: "arrow.clockwise")
                        .font(.system(size: 13, weight: .bold)).foregroundStyle(.secondary)
                        .frame(minHeight: 44).contentShape(Rectangle())   // 押せる範囲は 44pt
                }
                .buttonStyle(.plain)
                .disabled(purchases.isBusy)
                .accessibilityIdentifier("shop.restore")
            }
            if let m = purchases.message { Text(m).font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading) }
        }
        .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 6)
    }

    /// タブごとの中身。買うもの・無料でもらえるものを、種類ごとにまとめる
    @ViewBuilder private var content: some View {
        switch tab {
        case .deals:
            ShopHero()
            LifetimeCard().id("lifetime")
            // まとめ買い: 「弾幕・動き」タブの各カードにあるパックと同じもの。安く買いたい人が、ここでまとめて見られる
            PackShop().id("packs")
        case .patterns:
            AdPatternCard().id("adpatterns")
            PatternShop().id("patterns")
            PatternShop(patterns: Pattern.pack2, pack: .patternPack2, title: "shop.pattern2.title", footer: "shop.pattern2.footer",
                        packTitle: "shop.pattern2.pack").id("patterns2")
            PatternShop(patterns: Pattern.pack3, pack: .patternPack3, title: "shop.pattern3.title", footer: "shop.pattern3.footer",
                        packTitle: "shop.pattern3.pack").id("patterns3")
            PatternShop(patterns: Pattern.pack4, pack: .patternPack4, title: "shop.pattern4.title", footer: "shop.pattern4.footer",
                        packTitle: "shop.pattern4.pack").id("patterns4")
            // パック5(1.7.0)は、まとめてだけ売る(1つずつの商品はない)
            PatternShop(patterns: Pattern.pack5, pack: .patternPack5, title: "shop.pattern5.title", footer: "shop.pattern5.footer",
                        packTitle: "shop.pattern5.pack", packOnly: true).id("patterns5")
            EffectShop().id("bulletfx")
            MoveShop().id("moves")
            // 発射台を増やす(1.6.3): 16 → 24 → 32 → 40 と、40 個までのまとめ
            EmitterSlotShop().id("emitters")
            // ステージ作りの追加機能: ボスの動き「自機を追う」・回復の弾
            ExtraShop().id("extras")
            MakerCard().id("maker")
        case .shots:
            ShotSection().id("shots")
        case .bosses:
            // 売り場に出すのは、いま販売中のボスだけ。期間限定のボスは、期間外は出さない(持っている人には「購入済み」として残す)
            // 期間の全部入り(その期間のボス・雑魚の見た目をまとめたもの)は、販売中の期間だけ、いちばん上に出す
            // (全部入りの商品が無い期間 = お正月は、全部入りのカードを出さない)
            ForEach(SaleSeason.allCases.filter { seasons.open.contains($0) && $0.hasPack }, id: \.self) { SeasonPackCard(season: $0).id("pack." + $0.rawValue) }
            // いま販売中の期間限定のボスは、いちばん上に(新しい期間から)。そのあとに、いつも売っているボスと、持っている期間限定のボス
            ForEach(shelfBosses, id: \.self) { BossShopCard(boss: $0).id("boss." + $0.productKey) }
            // 雑魚の見た目のセットも同じ(販売中か、持っている人にだけ)
            ForEach(MookPack.allCases.filter { seasons.onShelf($0) || ($0.season != nil && cosmetics.ownership.has($0)) }, id: \.self) { MookShopCard(pack: $0).id("mooks." + $0.productKey) }
        case .looks:
            RemoteShopSection().id("remotenew")
            CustomImagesCard().id("customimages")
            RewardShop()
            // 期間限定の自機(クリスマスなど): 販売中か、持っている人にだけ
            if PaidShip.allCases.contains(where: { $0.onShelf(seasons.open) || cosmetics.ownership.has($0) }) { PaidShipSection().id("ships") }
            // 期間限定のテーマは、販売中か、部品をどれか持っている人にだけ
            ForEach(Theme.paid.filter { t in t.onShelf(seasons.open) || ThemePart.allCases.contains { cosmetics.ownership.has($0, of: t) } }, id: \.self) { ThemeCard(theme: $0, onSale: $0.onShelf(seasons.open)).id("theme.\($0.rawValue)") }
            ThemeCard(theme: .classic)
        case .other:
            // 中身で分けられないもの: ボスのせりふ(会話2種)・広告削除・毎日のごほうび
            TalkShop().id("talk")
            if !purchases.isPremium {
                Button { showRemoveAds = true } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "nosign").font(.title2.bold())
                        VStack(alignment: .leading, spacing: 2) {
                            Text("revive.removeads").font(.headline)
                            Text("store.benefit.revive").font(.caption).opacity(0.9)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote.bold())
                    }
                    .foregroundStyle(GameStyle.ink)
                    .padding(16)
                    .background(KeyCap(fill: GameStyle.pinkColor, radius: 18)).padding(.bottom, 4)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("shop.removeads")
                .id("removeads")
            }
            DailyRewardCard().id("daily")
        }
    }
}

// MARK: 部品

/// 上のバナー: ゲームと同じ渦巻きの弾が、流れ続ける
private struct ShopHero: View {
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            BulletBurstView(theme: .classic)
            Rectangle().fill(Color.black.opacity(0.45)).frame(maxHeight: .infinity, alignment: .bottom)
            .mask(alignment: .bottom) { Rectangle().frame(height: 70) }
            VStack(alignment: .leading, spacing: 2) {
                Text("SHOP")
                    .font(.display(40))
                    .thick(GameStyle.yellow, shade: GameStyle.yellowShade, depth: 4)
                Text("shop.hero.sub").font(.footnote.bold()).foregroundStyle(.white.opacity(0.9))
            }
            .padding(16)
        }
        .frame(height: 190)
        .clipShape(PixelRect(cornerRadius: 24))
        .overlay(PixelRect(cornerRadius: 24).strokeBorder(GameStyle.edge, lineWidth: 2))
    }
}

/// カードの枠(見出し、中身、補足)
private struct ShopCard<Content: View>: View {
    let title: LocalizedStringKey
    var footer: LocalizedStringKey?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.display(20)).padding(.horizontal, 4)
            content
            if let footer { Text(footer).font(.caption).foregroundStyle(.secondary).padding(.horizontal, 4) }
        }
    }
}

private struct CardBody<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: 0) { content }
            .clipShape(PixelRect(cornerRadius: 18))
            .gamePanel(radius: 18)
    }
}

private struct CardDivider: View {
    var body: some View { Divider().overlay(Color.white.opacity(0.1)).padding(.leading, 14) }
}

private struct PriceButton: View {
    @EnvironmentObject private var purchases: PurchaseService
    let product: Product

    var body: some View {
        let available = purchases.prices[product] != nil
        Button { Task { await purchases.purchase(product) } } label: {
            // 価格は App Store から届いたもの(その人の国の通貨)だけを出す。届くまでは「…」、まだ売り出せない商品は「準備中」
            Text(purchases.prices[product] ?? (purchases.isComingSoon(product) ? L("shop.soon") : "…"))
                .font(.system(size: 15, weight: .heavy))
                .lineLimit(1).fixedSize()
                .foregroundStyle(GameStyle.ink)
                .frame(minWidth: 70)
                .padding(.vertical, 8).padding(.horizontal, 12)
                .background(KeyCap(fill: GameStyle.accent, radius: 10, depth: 3)).padding(.bottom, 3)
        }
        .buttonStyle(.plain)
        .opacity(available && !purchases.isBusy ? 1 : 0.5)
        .disabled(!available || purchases.isBusy)
        .accessibilityIdentifier("shop.buy.\(product.id)")
    }
}

private struct EquippedLabel: View {
    var body: some View {
        Label("shop.equipped", systemImage: "checkmark.circle.fill")
            .font(.footnote.bold()).foregroundStyle(GameStyle.green)
    }
}

private struct EquipButton: View {
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text("shop.equip").font(.footnote.bold()).padding(.vertical, 6).padding(.horizontal, 14)
                .background(GameStyle.panelHi, in: PixelRect(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }
}

// MARK: 撃ち方

private struct ShotSection: View {
    var body: some View {
        ShopCard(title: "shop.section.shot", footer: "shop.shot.footer") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(ShotType.allCases, id: \.self) { ShotTile(shot: $0) }
                }
                .padding(.horizontal, 2).padding(.vertical, 2)
            }
        }
    }
}

private struct ShotTile: View {
    @EnvironmentObject private var cosmetics: CosmeticsStore
    let shot: ShotType

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ShotPreviewView(shot: shot)
                .frame(height: 190)
                .background(GameStyle.night, in: PixelRect(cornerRadius: 12))
                .clipShape(PixelRect(cornerRadius: 12))
            Text(LocalizedStringKey(shot.nameKey)).font(.display(16))
            Text(LocalizedStringKey(shot.detailKey)).font(.caption).foregroundStyle(.secondary)
                .frame(minHeight: 48, alignment: .topLeading).fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                if cosmetics.ownership.has(shot) {
                    Label("shop.owned", systemImage: "checkmark.seal.fill").font(.footnote.bold()).foregroundStyle(GameStyle.green)
                } else {
                    PriceButton(product: .shot(shot))
                }
            }
        }
        .padding(12)
        .frame(width: 210)
        .background(GameStyle.panel, in: PixelRect(cornerRadius: 18))
        .overlay(PixelRect(cornerRadius: 18).stroke(GameStyle.edge, lineWidth: 1.5))
    }
}

// MARK: テーマ(弾・背景・自機)

/// ステージを投稿した数で、無料で解放される見た目
private struct RewardShop: View {
    @EnvironmentObject private var cosmetics: CosmeticsStore

    var body: some View {
        ShopCard(title: "shop.reward.title", footer: "shop.reward.footer") {
            CardBody {
                Text(String(format: L("shop.reward.count"), cosmetics.ownership.posts))
                    .font(.footnote.bold()).foregroundStyle(GameStyle.yellow)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(14)
                ForEach(Theme.reward, id: \.self) { t in
                    CardDivider()
                    HStack(spacing: 12) {
                        HStack(spacing: 2) {
                            ForEach(0..<3, id: \.self) { Image(uiImage: SpriteFactory.bulletImages(t)[$0]).resizable().frame(width: 16, height: 16) }
                            Image(uiImage: SpriteFactory.shipImage(t)).resizable().frame(width: 18, height: 21).padding(.leading, 4)
                        }
                        .frame(width: 100, alignment: .leading)
                        Text(LocalizedStringKey(t.nameKey)).font(.body.weight(.semibold))
                        Spacer()
                        if cosmetics.ownership.hasUnlocked(t) {
                            Label("shop.owned", systemImage: "checkmark.seal.fill").font(.footnote.bold()).foregroundStyle(GameStyle.green)
                        } else {
                            let need = (t.unlockPosts ?? 0)
                            VStack(alignment: .trailing, spacing: 2) {
                                Label(String(format: L("shop.reward.need"), max(0, need - cosmetics.ownership.posts)), systemImage: "lock.fill")
                                    .font(.footnote.bold()).foregroundStyle(GameStyle.yellow)
                                Text(String(format: L("shop.reward.condition"), need)).font(.caption2).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(14)
                }
            }
        }
        // 開くたびに、サーバーの投稿数を読み直す(投稿した直後でも、解放がすぐ分かるように)
        .task { await cosmetics.refreshPosts() }
    }
}

private struct ThemeCard: View {
    @EnvironmentObject private var cosmetics: CosmeticsStore
    @EnvironmentObject private var purchases: PurchaseService
    let theme: Theme
    /// 売り場に出しているか(期間限定のテーマは、期間外は持っている部品だけ並べ、買うボタンは出さない)
    var onSale = true

    private var parts: [Product] { ThemePart.allCases.map { Product.part(theme, $0) } }
    private var shownParts: [ThemePart] { ThemePart.allCases.filter { onSale || cosmetics.ownership.has($0, of: theme) } }
    private var showSet: Bool { theme != .classic && (onSale || !cosmetics.ownership.canBuy(.set(theme))) }
    private var offPercent: Int { theme == .classic ? 0 : purchases.discountPercent(bundle: .set(theme), singles: parts) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // 見本: そのテーマの背景・弾・自機で、実際の弾幕が流れる
            ZStack(alignment: .topLeading) {
                BulletBurstView(theme: theme)
                HStack {
                    Text(LocalizedStringKey(theme.nameKey))
                        .font(.display(23))
                        .foregroundStyle(.white).padding(.horizontal, 6).padding(.vertical, 2).background(Color.black.opacity(0.55))
                    Spacer()
                    if theme != .classic && onSale && cosmetics.ownership.canBuy(.set(theme)) {
                        Text(String(format: L("shop.off"), offPercent))
                            .font(.system(size: 12, weight: .black)).foregroundStyle(GameStyle.ink)
                            .padding(.vertical, 4).padding(.horizontal, 10)
                            .background(GameStyle.pinkColor, in: PixelRect(cornerRadius: 8))
                    }
                }
                .padding(14)
            }
            .frame(height: 170)

            VStack(spacing: 0) {
                ForEach(Array(shownParts.enumerated()), id: \.element) { idx, part in
                    PartRow(theme: theme, part: part)
                    if idx < shownParts.count - 1 || showSet { CardDivider() }
                }
                if showSet { setRow }
            }
            .background(GameStyle.panel)
        }
        .clipShape(PixelRect(cornerRadius: 22))
        .overlay(PixelRect(cornerRadius: 22).stroke(GameStyle.edge))
    }

    private var setRow: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text("shop.set").font(.display(15))
                // 単品の合計 → セットの価格(App Store の価格が届いてから出す)
                if let total = purchases.totalText(parts), let price = purchases.prices[.set(theme)] {
                    HStack(spacing: 6) {
                        Text(total).strikethrough().foregroundStyle(.secondary)
                        Text("→").foregroundStyle(.secondary)
                        Text(price).bold().foregroundStyle(GameStyle.yellow)
                    }.font(.caption)
                }
            }
            Spacer()
            if cosmetics.ownership.canBuy(.set(theme)) { PriceButton(product: .set(theme)) }
            else { Label("shop.owned", systemImage: "checkmark.seal.fill").font(.footnote.bold()).foregroundStyle(GameStyle.green) }
        }
        .padding(14)
        .background(GameStyle.yellow.opacity(0.10))
    }
}

private struct PartRow: View {
    @EnvironmentObject private var cosmetics: CosmeticsStore
    let theme: Theme
    let part: ThemePart

    var body: some View {
        HStack(spacing: 12) {
            preview.frame(width: 84, alignment: .leading)
            Text(LocalizedStringKey(part.nameKey)).font(.body.weight(.semibold))
            Spacer()
            if cosmetics.ownership.has(part, of: theme) {
                Label("shop.owned", systemImage: "checkmark.seal.fill").font(.footnote.bold()).foregroundStyle(GameStyle.green)
            } else {
                PriceButton(product: .part(theme, part))
            }
        }
        .padding(14)
    }

    @ViewBuilder private var preview: some View {
        let skin = Skin.of(theme)
        switch part {
        case .bullets:
            HStack(spacing: 2) {
                ForEach(0..<4, id: \.self) { Image(uiImage: SpriteFactory.bulletImages(theme)[$0]).resizable().frame(width: 16, height: 16) }
            }
        case .background:
            ZStack {
                PixelRect(cornerRadius: 4).fill(Color(skin.background))
                HStack(spacing: 7) {
                    ForEach(0..<5, id: \.self) { i in
                        Circle().fill(Color(skin.star)).frame(width: i % 2 == 0 ? 3 : 2, height: i % 2 == 0 ? 3 : 2)
                            .offset(y: CGFloat((i * 7) % 11) - 5)
                    }
                }
            }
            .frame(width: 44, height: 28)
            .overlay(PixelRect(cornerRadius: 4).stroke(GameStyle.edge))
        case .ship:
            Image(uiImage: SpriteFactory.shipImage(theme)).resizable().frame(width: 20, height: 24)
        }
    }
}

// MARK: じぶんの画像

/// ボス・弾・自機を、写真アプリから選んだ画像に差し替える(見た目だけ。画像は端末の中にだけ保存する)
private struct CustomImagesCard: View {
    @EnvironmentObject private var cosmetics: CosmeticsStore

    var body: some View {
        ShopCard(title: "shop.custom.title", footer: "shop.custom.footer") {
            CardBody {
                if cosmetics.ownership.hasCustomImages {
                    ForEach(Array(CustomSlot.allCases.enumerated()), id: \.element) { idx, slot in
                        CustomSlotRow(slot: slot)
                        if slot == .bullet { CustomBulletColors() }
                        if !slot.animStates.isEmpty && cosmetics.ownership.hasImageMotion { CustomAnimRows(slot: slot) }
                        if idx < CustomSlot.allCases.count - 1 { CardDivider() }
                    }
                    CardDivider()
                    // 動く画像(1.7.0): GIF と、攻撃・移動のときの画像
                    HStack(spacing: 12) {
                        Image(systemName: "square.stack.3d.forward.dottedline.fill").font(.system(size: 20, weight: .heavy)).foregroundStyle(GameStyle.yellow).frame(width: 34)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("shop.imagemotion").font(.display(15))
                            Text("shop.imagemotion.desc").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                        if cosmetics.ownership.canBuy(.imageMotion) { PriceButton(product: .imageMotion) }
                        else { Label("shop.owned", systemImage: "checkmark.seal.fill").font(.footnote.bold()).foregroundStyle(GameStyle.green) }
                    }
                    .padding(14)
                    .background(GameStyle.yellow.opacity(0.10))
                    .accessibilityIdentifier("shop.imagemotion")
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("shop.custom.intro").font(.footnote).foregroundStyle(.secondary)
                        HStack(spacing: 16) {
                            ForEach(CustomSlot.allCases) { slot in
                                VStack(spacing: 4) {
                                    ZStack {
                                        Circle().fill(Color.white.opacity(0.1))
                                        Circle().strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])).foregroundStyle(Color.white.opacity(0.35))
                                        Image(systemName: "sparkles").foregroundStyle(GameStyle.yellow)
                                    }.frame(width: 46, height: 46)
                                    Text(LocalizedStringKey(slot.nameKey)).font(.caption2.bold()).foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            PriceButton(product: .customImages)
                        }
                    }
                    .padding(14)
                }
            }
        }
    }
}

/// 弾の色ごとの画像(1.5.2)。発射台の弾の色で、画像を使い分けられる。開いたときだけ並べる
private struct CustomBulletColors: View {
    @State private var open = false

    var body: some View {
        VStack(spacing: 0) {
            Button { gameTap(); withAnimation(.easeInOut(duration: 0.15)) { open.toggle() } } label: {
                HStack {
                    Text("shop.custom.colors").font(.footnote.bold()).foregroundStyle(GameStyle.cyanColor)
                    Spacer()
                    Image(systemName: open ? "chevron.up" : "chevron.down").font(.system(size: 11, weight: .bold)).foregroundStyle(.secondary)
                }
                .padding(.horizontal, 14).padding(.vertical, 12).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("shop.custom.colors")
            if open {
                Text("shop.custom.colors.note").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 14)
                ForEach(Array(Emitter.colorOrder.enumerated()), id: \.element) { n, k in
                    CustomSlotRow(slot: .bullet, color: k, title: String(format: L("editor.color"), n + 1))
                }
            }
        }
    }
}

/// 動く画像(1.7.0): ふだんの動き(GIF)・攻撃・移動の画像を、場所(ボス・自機・雑魚)ごとに選ぶ
private struct CustomAnimRows: View {
    @EnvironmentObject private var cosmetics: CosmeticsStore
    let slot: CustomSlot
    @State private var picking: CustomAnimState?
    @State private var failed: CustomAnimState?

    var body: some View {
        let _ = cosmetics.customImageRevision
        VStack(spacing: 8) {
            ForEach(slot.animStates) { state in row(state) }
        }
        .padding(.horizontal, 14).padding(.bottom, 12)
        .sheet(item: $picking) { state in
            PhotoPickerSheet(isPresented: Binding(get: { picking != nil }, set: { if !$0 { picking = nil } }), onPickData: { data in
                failed = data.map { cosmetics.setCustomAnim($0, for: slot, state: state) } == true ? nil : state
            }, onPick: { _ in })
            .ignoresSafeArea()
        }
    }

    private func row(_ state: CustomAnimState) -> some View {
        let frames = CustomAnimStore.frames(slot, state: state)
        return HStack(spacing: 10) {
            ZStack {
                Circle().fill(Color.white.opacity(0.08))
                if frames.isEmpty { Image(systemName: "photo.stack").font(.system(size: 12)).foregroundStyle(.secondary) }
                else { AnimThumb(frames: frames).clipShape(Circle()) }
            }
            .frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 1) {
                Text(LocalizedStringKey(state.nameKey)).font(.system(size: 13, weight: .heavy)).foregroundStyle(GameStyle.text)
                if failed == state { Text("shop.custom.failed").font(.caption2).foregroundStyle(.red) }
            }
            Spacer()
            if !frames.isEmpty {
                Button(role: .destructive) { cosmetics.removeCustomAnim(slot, state: state) } label: { Image(systemName: "trash").frame(width: 36, height: 36) }
                    .buttonStyle(.borderless)
                    .accessibilityIdentifier("shop.custom.anim.delete.\(slot.rawValue).\(state.rawValue)")
                    .accessibilityLabel(Text("editor.delete"))
            }
            Button { picking = state } label: {
                Text(frames.isEmpty ? "shop.custom.pick" : "shop.custom.change").font(.footnote.bold())
                    .padding(.vertical, 6).padding(.horizontal, 12)
                    .background(GameStyle.panelHi, in: PixelRect(cornerRadius: 8))
            }
            .buttonStyle(.borderless)
            .accessibilityIdentifier("shop.custom.anim.\(slot.rawValue).\(state.rawValue)")
        }
    }
}

/// 動く画像の小さな見本
private struct AnimThumb: View {
    let frames: [CustomAnimStore.Frame]

    var body: some View {
        let total = frames.reduce(0) { $0 + $1.seconds }
        VisibleTimeline(interval: 1.0 / 20.0) { tl in
            Image(uiImage: frame(at: tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: max(0.02, total)))).resizable().scaledToFill()
        }
    }
    private func frame(at t: Double) -> UIImage {
        var end = 0.0
        for f in frames { end += f.seconds; if t < end { return f.image } }
        return frames[frames.count - 1].image
    }
}

private struct CustomSlotRow: View {
    @EnvironmentObject private var cosmetics: CosmeticsStore
    let slot: CustomSlot
    /// 弾の色ごとの画像なら、その色(nil は共通の画像)
    var color: Int? = nil
    var title: String? = nil
    @State private var picking = false
    @State private var failed = false

    var body: some View {
        // 画像が変わったら見た目を更新するため、番号を読む
        let _ = cosmetics.customImageRevision
        let name = CustomImageStore.name(slot, color: color)
        let image = CustomImageStore.load(name: name)
        VStack(alignment: .leading, spacing: 8) {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(color.map { Color(Skin.of(.classic).bulletColors[$0]).opacity(0.35) } ?? Color.white.opacity(0.08))
                if let image {
                    Image(uiImage: image).resizable().scaledToFill().clipShape(Circle())
                } else {
                    Image(systemName: "photo").foregroundStyle(.secondary)
                }
            }
            .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(title ?? L(slot.nameKey)).font(.body.weight(.semibold))
                if failed { Text("shop.custom.failed").font(.caption).foregroundStyle(.red) }
                else if image == nil { Text(color == nil ? "shop.custom.empty" : "shop.custom.empty.color").font(.caption).foregroundStyle(.secondary) }
            }
            Spacer()
            if image != nil {
                Button(role: .destructive) { cosmetics.removeCustomImage(slot, color: color) } label: { Image(systemName: "trash") }
                    .buttonStyle(.borderless)
            }
            Button { picking = true } label: {
                Text(image == nil ? "shop.custom.pick" : "shop.custom.change").font(.footnote.bold())
                    .padding(.vertical, 6).padding(.horizontal, 12)
                    .background(GameStyle.panelHi, in: PixelRect(cornerRadius: 8))
            }
            .buttonStyle(.borderless)
            .accessibilityIdentifier("shop.custom.pick.\(name)")
        }
        if slot == .bullet, image != nil {
            // 弾の画像の大きさ(見た目だけ)
            SliderRow(label: "shop.custom.size", value: Binding(get: { Double(CustomImageStore.bulletSize(name: name)) },
                                                                set: { cosmetics.setCustomBulletSize(Int($0), color: color) }),
                      range: Double(CustomImageStore.bulletSizeRange.lowerBound)...Double(CustomImageStore.bulletSizeRange.upperBound), step: 10) { "\(Int($0))%" }
            // 進む向きに合わせて回す(1.6.3。見た目だけ)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("shop.custom.rotate").font(.system(size: 14, weight: .heavy)).foregroundStyle(GameStyle.text)
                    Spacer()
                    GameToggle(isOn: Binding(get: { _ = cosmetics.customImageRevision; return CustomImageStore.bulletRotates(name: name) },
                                             set: { cosmetics.setCustomBulletRotates($0, color: color) }))
                }
                Text("shop.custom.rotate.note").font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityIdentifier("shop.custom.rotate.\(name)")
        }
        }
        .padding(14)
        // 写真の選択は PHPicker(iOS 15 でも使える)。iOS 16 からの PhotosPicker と同じ、写真ライブラリの許可が要らない画面
        .sheet(isPresented: $picking) {
            PhotoPickerSheet(isPresented: $picking) { ui in
                if let ui, cosmetics.setCustomImage(ui, for: slot, color: color) { failed = false } else { failed = true }
            }
            .ignoresSafeArea()
        }
    }
}


// MARK: 弾幕(ステージ作りで使える新しい弾のパターン)

/// 永久買い切りパック: いまある課金コンテンツ・広告削除・これから増える課金コンテンツが、全部使える
private struct LifetimeCard: View {
    @EnvironmentObject private var cosmetics: CosmeticsStore
    private let items = ["lifetime.item.1", "lifetime.item.2", "lifetime.item.3", "lifetime.item.5", "lifetime.item.4"]

    /// 値上げの日時(2026年12月1日 0:00 日本時間)。App Store Connect の値段の変更も、この日に予約してある
    static let priceUpDate: Date = {
        var c = DateComponents(); c.year = 2026; c.month = 12; c.day = 1
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        return cal.date(from: c)!
    }()
    static func beforePriceUp(now: Date = Date()) -> Bool { now < priceUpDate }

    var body: some View {
        ShopCard(title: "lifetime.title", footer: "lifetime.footer") {
            CardBody {
                VStack(alignment: .leading, spacing: 10) {
                    Text("lifetime.tagline").font(.system(size: 15, weight: .heavy)).foregroundStyle(GameStyle.yellow)
                    if cosmetics.ownership.canBuy(.lifetime) && LifetimeCard.beforePriceUp() {
                        // 値上げのお知らせ(12月1日 0時(日本時間)を過ぎたら、自動で消える)。値段は国ごとに違うので、日本語以外は日付だけ書く
                        Label("lifetime.priceup", systemImage: "clock.badge.exclamationmark.fill")
                            .font(.system(size: 13, weight: .heavy)).foregroundStyle(GameStyle.ink)
                            .padding(.vertical, 8).padding(.horizontal, 10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(GameStyle.pinkColor, in: PixelRect(cornerRadius: 10))
                            .accessibilityIdentifier("lifetime.priceup")
                    }
                    ForEach(items, id: \.self) { k in
                        Label(LocalizedStringKey(k), systemImage: "checkmark.circle.fill").font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(GameStyle.text)
                    }
                    HStack {
                        Spacer()
                        if cosmetics.ownership.canBuy(.lifetime) { PriceButton(product: .lifetime) }
                        else { Label("shop.owned", systemImage: "checkmark.seal.fill").font(.footnote.bold()).foregroundStyle(GameStyle.green) }
                    }
                }
                .padding(14)
                .background(GameStyle.yellow.opacity(0.10))
            }
        }
        .accessibilityIdentifier("shop.lifetime")
    }
}

/// 弾幕作成モード(有料)の販売カード。どう作るかを、動く見本で見せる(線を描く → 弾がその線の上を進む)
private struct MakerCard: View {
    @EnvironmentObject private var cosmetics: CosmeticsStore
    @State private var showMaker = false

    var body: some View {
        ShopCard(title: "maker.title", footer: "maker.footer") {
            CardBody {
                VStack(alignment: .leading, spacing: 12) {
                    Text("maker.tagline").font(.system(size: 15, weight: .heavy)).foregroundStyle(GameStyle.yellow)
                    MakerDemo()
                        .aspectRatio(PatternDemoEngine.fieldWidth / PatternDemoEngine.fieldHeight, contentMode: .fit)
                        .background(GameStyle.night, in: PixelRect(cornerRadius: 12))
                        .clipShape(PixelRect(cornerRadius: 12))
                    Text("maker.how").font(.caption).foregroundStyle(.secondary)
                    HStack {
                        Spacer()
                        if cosmetics.ownership.hasPatternMaker {
                            Button { gameTap(); showMaker = true } label: {
                                Label("maker.open", systemImage: "pencil.and.scribble").font(.system(size: 15, weight: .heavy)).foregroundStyle(GameStyle.ink)
                                    .padding(.vertical, 8).padding(.horizontal, 14)
                                    .background(KeyCap(fill: GameStyle.accent, radius: 10, depth: 3)).padding(.bottom, 3)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("maker.open")
                        } else {
                            PriceButton(product: .patternMaker)
                        }
                    }
                }
                .padding(14)
            }
        }
        .fullScreenCover(isPresented: $showMaker) { PatternMakerView() }
        #if DEBUG
        .onAppear { if ProcessInfo.processInfo.arguments.contains("-maker-demo") { showMaker = true } }
        #endif
    }
}

/// 販売画面の見本: 指で線を描く → 弾がその線の上を、描いた速さで進む(ゲームと同じ計算)
private struct MakerDemo: View {
    /// 見本の線: 左右に揺れながら下へ進む(0.1秒ごとの点)
    static let path: [Double] = PathData.sanitized((0..<40).flatMap { i -> [Double] in [60 * sin(Double(i) * 0.35), Double(i) * 6.5] }) ?? []
    static let drawSeconds = 4.0, cycle = 9.0
    @State private var engine = PatternDemoEngine(source: Point(x: 180, y: 40), player: Point(x: 180, y: 290), sweepPlayer: false)

    var body: some View {
        let images = SpriteFactory.bulletImages(.classic)
        VisibleTimeline(interval: 1.0 / 30.0) { tl in
            Canvas { ctx, size in
                let s = size.width / CGFloat(PatternDemoEngine.fieldWidth)
                let now = tl.date.timeIntervalSinceReferenceDate
                let t = now.truncatingRemainder(dividingBy: Self.cycle)
                let origin = CGPoint(x: 180, y: 40)
                let n = Self.path.count / 2
                let drawing = t < Self.drawSeconds
                let shown = drawing ? max(2, Int(Double(n) * t / Self.drawSeconds)) : n
                func pt(_ i: Int) -> CGPoint { CGPoint(x: (origin.x + Self.path[2 * i]) * s, y: (origin.y + Self.path[2 * i + 1]) * s) }
                var line = Path()
                line.move(to: pt(0))
                for i in 1..<shown { line.addLine(to: pt(i)) }
                ctx.stroke(line, with: .color(GameStyle.yellow.opacity(drawing ? 0.9 : 0.35)), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round, dash: drawing ? [] : [4, 4]))
                // 発射位置
                let bossSide = 38 * s
                ctx.fill(GameBossShape().path(in: CGRect(x: origin.x * s - bossSide / 2, y: origin.y * s - bossSide / 2, width: bossSide, height: bossSide)),
                         with: .color(GameStyle.pinkColor), style: FillStyle(eoFill: true))
                if drawing {
                    // 線を描いている指
                    let f = pt(shown - 1)
                    ctx.fill(Path(ellipseIn: CGRect(x: f.x - 9, y: f.y - 9, width: 18, height: 18)), with: .color(.white.opacity(0.85)))
                } else {
                    var m = Emitter(t: .custom, x: 0.5, y: 0.2, s: 0, e: 60, i: 0.9, c: 5, v: 2, r: 0, k: 1, path: Self.path)
                    m.a = 0
                    engine.advance(to: tl.date, emitters: [m], key: Int(floor(now / Self.cycle)))
                    let bs = 12 * s
                    for b in engine.bullets { ctx.draw(Image(uiImage: images[b.color % images.count]), in: CGRect(x: b.x * s - bs / 2, y: b.y * s - bs / 2, width: bs, height: bs)) }
                }
            }
            .overlay(alignment: .topLeading) {
                Text(tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: Self.cycle) < Self.drawSeconds ? "maker.demo.step1" : "maker.demo.step2")
                    .font(.system(size: 12, weight: .heavy)).foregroundStyle(.white)
                    .padding(.vertical, 3).padding(.horizontal, 8).background(Color.black.opacity(0.5), in: PixelRect(cornerRadius: 8)).padding(8)
            }
        }
    }
}

/// 広告を見て1日1つ解放する30パターン(広告削除・永久買い切りパックの購入者は、広告なしで)
private struct AdPatternCard: View {
    @EnvironmentObject private var adPatterns: AdPatternStore
    @EnvironmentObject private var ads: AdsService
    @EnvironmentObject private var purchases: PurchaseService
    @EnvironmentObject private var cosmetics: CosmeticsStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var busy = false

    private var all: Bool { cosmetics.ownership.hasLifetime }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("shop.adpattern.title").font(.display(20))
                Spacer()
                Text(String(format: L("shop.adpattern.progress"), all ? Pattern.ad.count : adPatterns.state.claimed, Pattern.ad.count))
                    .font(.footnote.bold()).foregroundStyle(GameStyle.yellow)
            }
            .padding(.horizontal, 4)

            VStack(alignment: .leading, spacing: 14) {
                if let next = adPatterns.state.next, !all {
                    HStack(spacing: 14) {
                        PatternDemo(pattern: next)
                            .aspectRatio(PatternDemoEngine.fieldWidth / PatternDemoEngine.fieldHeight, contentMode: .fit)
                            .frame(width: 150)
                            .background(GameStyle.night, in: PixelRect(cornerRadius: 12))
                            .clipShape(PixelRect(cornerRadius: 12))
                        VStack(alignment: .leading, spacing: 8) {
                            Text("shop.adpattern.next").font(.caption.bold()).foregroundStyle(.secondary)
                            Text(L("pattern.\(next.rawValue)")).font(.display(16))
                            claimButton
                        }
                        Spacer(minLength: 0)
                    }
                } else {
                    Label(all ? "shop.adpattern.lifetime" : "shop.adpattern.complete", systemImage: "crown.fill")
                        .font(.headline).foregroundStyle(GameStyle.yellow)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(Pattern.ad, id: \.self) { p in
                            let open = cosmetics.ownership.has(p)
                            VStack(spacing: 4) {
                                PatternDemo(pattern: p)
                                    .aspectRatio(PatternDemoEngine.fieldWidth / PatternDemoEngine.fieldHeight, contentMode: .fit)
                                    .frame(width: 92)
                                    .background(GameStyle.night, in: PixelRect(cornerRadius: 10))
                                    .clipShape(PixelRect(cornerRadius: 10))
                                    .opacity(open ? 1 : 0.4)
                                    .overlay { if !open { Image(systemName: "lock.fill").foregroundStyle(GameStyle.yellow) } }
                                Text(L("pattern.\(p.rawValue)")).font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(open ? GameStyle.text : .secondary).lineLimit(1).minimumScaleFactor(0.7)
                            }
                            .frame(width: 92)
                        }
                    }
                }
            }
            .padding(14)
            .background(GameStyle.panel, in: PixelRect(cornerRadius: 18))
            .overlay(PixelRect(cornerRadius: 18).stroke(GameStyle.edge))

            Text(purchases.isPremium ? "shop.adpattern.footer.premium" : "shop.adpattern.footer")
                .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 4)
        }
        .onAppear { adPatterns.refreshDay() }
        .onChange(of: scenePhase) { if $0 == .active { adPatterns.refreshDay() } }
        .accessibilityIdentifier("adpatterns.card")
    }

    @ViewBuilder private var claimButton: some View {
        if !adPatterns.canClaim {
            Label("shop.adpattern.claimed", systemImage: "checkmark.circle.fill")
                .font(.footnote.bold()).foregroundStyle(GameStyle.green)
        } else {
            let ready = purchases.isPremium || ads.isReady
            Button { Task { await claim() } } label: {
                Label(purchases.isPremium ? "shop.adpattern.claim.free" : "shop.adpattern.claim.ad", systemImage: purchases.isPremium ? "gift.fill" : "play.rectangle.fill")
                    .font(.system(size: 15, weight: .heavy)).foregroundStyle(GameStyle.ink)
                    .padding(.vertical, 8).padding(.horizontal, 14)
                    .background(KeyCap(fill: GameStyle.reward, radius: 10, depth: 3)).padding(.bottom, 3)
            }
            .buttonStyle(.plain)
            .disabled(!ready || busy)
            .opacity(ready && !busy ? 1 : 0.5)
            .accessibilityIdentifier("adpatterns.claim")
            if !ready { Text("daily.loading").font(.caption2).foregroundStyle(.secondary) }
        }
    }

    private func claim() async {
        busy = true
        defer { busy = false }
        if purchases.isPremium {
            adPatterns.claim()
        } else if await ads.showRewarded() {
            adPatterns.claim()
        }
        if adPatterns.justUnlocked != nil {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            AudioManager.shared.se(.get)
        }
    }
}

/// 買えるパターンのカード(バラと全部入り)。弾幕パック1とパック2で同じ形
private struct PatternShop: View {
    var patterns: [Pattern] = Pattern.paid
    var pack: Product = .patternPack
    var title: LocalizedStringKey = "shop.pattern.title"
    var footer: LocalizedStringKey = "shop.pattern.footer"
    var packTitle: LocalizedStringKey = "shop.pattern.pack"
    /// まとめてだけ売るか(1つずつの値段を出さない)
    var packOnly = false

    private var singles: [Product] { packOnly ? [] : patterns.map { Product.pattern($0) } }

    var body: some View {
        ShopCard(title: title, footer: footer) {
            VStack(spacing: 10) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) { ForEach(patterns, id: \.self) { PatternTile(pattern: $0, packOnly: packOnly) } }
                        .padding(.horizontal, 2).padding(.vertical, 2)
                }
                CardBody { PackRow(title: packTitle, singles: singles, pack: pack) }
            }
        }
    }
}

/// パックの行: 単品を全部買ったときの合計(打ち消し線)→ パックの値段。弾幕・動きの各カードの下と、「おトク」タブのまとめ買いで同じものを使う
private struct PackRow: View {
    @EnvironmentObject private var cosmetics: CosmeticsStore
    @EnvironmentObject private var purchases: PurchaseService
    let title: LocalizedStringKey
    let singles: [Product]
    let pack: Product

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.display(15))
                if !singles.isEmpty, let total = purchases.totalText(singles), let price = purchases.prices[pack] {
                    HStack(spacing: 6) {
                        Text(total).strikethrough().foregroundStyle(.secondary)
                        Text("→").foregroundStyle(.secondary)
                        Text(price).bold().foregroundStyle(GameStyle.yellow)
                    }.font(.caption)
                }
            }
            Spacer()
            if cosmetics.ownership.canBuy(pack) { PriceButton(product: pack) }
            else { Label("shop.owned", systemImage: "checkmark.seal.fill").font(.footnote.bold()).foregroundStyle(GameStyle.green) }
        }
        .padding(14)
        .background(GameStyle.yellow.opacity(0.10))
    }
}

/// 「おトク」タブのまとめ買い: 弾幕パック1〜4と、発射台の動きのパック(「弾幕・動き」タブのものと同じ)
private struct PackShop: View {
    @EnvironmentObject private var cosmetics: CosmeticsStore
    var body: some View {
        ShopCard(title: "shop.packs.title", footer: "shop.packs.footer") {
            CardBody {
                PackRow(title: "shop.pattern.pack", singles: Pattern.paid.map { Product.pattern($0) }, pack: .patternPack)
                CardDivider()
                PackRow(title: "shop.pattern2.pack", singles: Pattern.pack2.map { Product.pattern($0) }, pack: .patternPack2)
                CardDivider()
                PackRow(title: "shop.pattern3.pack", singles: Pattern.pack3.map { Product.pattern($0) }, pack: .patternPack3)
                CardDivider()
                PackRow(title: "shop.pattern4.pack", singles: Pattern.pack4.map { Product.pattern($0) }, pack: .patternPack4)
                CardDivider()
                PackRow(title: "shop.pattern5.pack", singles: [], pack: .patternPack5)
                CardDivider()
                PackRow(title: "shop.move.pack", singles: EmitterMove.paid.map { Product.move($0) }, pack: .movePack)
                if cosmetics.ownership.showsEmitterPack {
                    CardDivider()
                    PackRow(title: "shop.emitters.pack", singles: Product.emitterSlotRange.map { Product.emitterSlots($0) }, pack: .emitterPack)
                }
            }
        }
    }
}

/// ステージ作りの追加機能(1.6.0): ボスの動き「自機を追う」・回復の弾。どれも1つずつ(ボスのせりふは「その他」タブの TalkShop)。
/// 見本は、ゲームと同じ計算(ボスの動きの見本・発射台の見本)で動かす
private struct ExtraShop: View {
    var body: some View {
        ShopCard(title: "shop.extra.title", footer: "shop.extra.footer") {
            HStack(alignment: .top, spacing: 10) {   // 2つの高さをそろえる(下の fixedSize と、タイルの maxHeight)
                ExtraTile(product: .bossChase, name: "shop.extra.chase", desc: "shop.extra.chase.desc") {
                    BossChaseDemo()
                }
                ExtraTile(product: .healShot, name: "shop.extra.heal", desc: "shop.extra.heal.desc") {
                    EmitterPreview(emitter: ExtraShop.healDemo, isBoss: false, look: PreviewLook())
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// 回復の弾の見本: 自機を狙う扇の弾が、回復の弾になる
    static var healDemo: Emitter {
        var m = Emitter(t: .aim, x: 0.5, y: 0.15, e: 60, i: 1.2, c: 3, v: 1.6, r: 40, k: 3)
        m.hl = 1
        return m
    }
}

/// 弾の演出セットと、発射台から発射台(1.7.0)。見本は、エディタの見本と同じ計算で動かす
private struct EffectShop: View {
    var body: some View {
        ShopCard(title: "shop.fx.title", footer: "shop.fx.footer") {
            HStack(alignment: .top, spacing: 10) {
                ExtraTile(product: .bulletFx, name: "shop.fx.set", desc: "shop.fx.set.desc") {
                    VisibleTimeline(interval: 0.5) { tl in
                        let n = Int(tl.date.timeIntervalSinceReferenceDate / 4) % EffectShop.fxDemos.count
                        EmitterPreview(emitter: EffectShop.fxDemos[n], isBoss: false, look: PreviewLook())
                    }
                }
                ExtraTile(product: .carrier, name: "shop.fx.carrier", desc: "shop.fx.carrier.desc") {
                    EmitterPreview(emitter: EffectShop.rider, carrier: EffectShop.carrier, isBoss: false, look: PreviewLook())
                }
                .id("carrier")
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// 演出を1つずつ、4秒ごとに切り替えて見せる
    static let fxDemos: [Emitter] = {
        func demo(_ fx: BulletFx, _ sh: Int?, _ k: Int) -> Emitter {
            var m = Emitter(t: .ring, x: 0.5, y: 0.3, e: 60, i: 0.9, c: 10, v: 1.6, r: 9, k: k)
            m.fx = fx.rawValue; m.sh = sh
            return m
        }
        return [demo([.longTail, .birth], nil, 1), demo([.spin], 3, 2), demo([.hue, .shortTail], nil, 0), demo([.pulse], nil, 3)]
    }()
    static let carrier = Emitter(t: .ring, x: 0.5, y: 0.25, e: 60, i: 2.6, c: 5, v: 0.9, r: 20, k: 1)
    static let rider: Emitter = {
        var m = Emitter(t: .ring, x: 0.5, y: 0.25, e: 60, i: 0.7, c: 6, v: 1.4, r: 12, k: 2)
        m.cr = 1
        return m
    }()
}

/// ボスのせりふ(「その他」タブ): ボス前の会話・やられる直前のせりふを、2つ横に並べる
private struct TalkShop: View {
    var body: some View {
        ShopCard(title: "shop.talk.title", footer: "shop.extra.footer") {
            HStack(alignment: .top, spacing: 10) {   // 2つの高さをそろえる(下の fixedSize と、タイルの maxHeight)
                ExtraTile(product: .bossTalk, name: "shop.extra.talk", desc: "shop.extra.talk.desc") {
                    TalkDemo(lines: TalkDemo.before)
                }
                ExtraTile(product: .bossLastWords, name: "shop.extra.lastwords", desc: "shop.extra.lastwords.desc") {
                    TalkDemo(lines: TalkDemo.lastWords, explodes: true)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct ExtraTile<Demo: View>: View {
    @EnvironmentObject private var cosmetics: CosmeticsStore
    let product: Product
    let name: LocalizedStringKey
    let desc: LocalizedStringKey
    @ViewBuilder var demo: Demo

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            demo
                .background(GameStyle.night, in: PixelRect(cornerRadius: 12))
                .clipShape(PixelRect(cornerRadius: 12))
            Text(name).font(.display(16))
            Text(desc).font(.caption).foregroundStyle(.secondary)
                .frame(minHeight: 44, alignment: .topLeading).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            HStack {
                Spacer()
                if cosmetics.ownership.canBuy(product) { PriceButton(product: product) }
                else { Label("shop.owned", systemImage: "checkmark.seal.fill").font(.footnote.bold()).foregroundStyle(GameStyle.green) }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)   // 2つで横幅いっぱい(横スクロールにしない)・高さもそろえる
        .background(GameStyle.panel, in: PixelRect(cornerRadius: 18))
        .overlay(PixelRect(cornerRadius: 18).stroke(GameStyle.edge, lineWidth: 1.5))
    }
}

/// ボス前の会話・やられる直前のせりふの見本。ゲームの会話(GameScene の会話の枠)と同じ位置・色・文字の大きさで話す。
/// explodes なら、せりふのあとでボスが爆発する(ゲームの撃破の演出「爆発」の輪と同じ大きさ・色・時間)
private struct TalkDemo: View {
    var lines: [TalkLine]
    var explodes = false

    static var before: [TalkLine] { [
        TalkLine(w: 0, n: L("shop.extra.talk.demo.boss"), x: L("shop.extra.talk.demo.1")),
        TalkLine(w: 1, n: L("shop.extra.talk.demo.player"), x: L("shop.extra.talk.demo.2")),
        TalkLine(w: 0, n: L("shop.extra.talk.demo.boss"), x: L("shop.extra.talk.demo.3")),
    ] }
    static var lastWords: [TalkLine] { [
        TalkLine(w: 0, n: L("shop.extra.talk.demo.boss"), x: L("shop.extra.lastwords.demo.1")),
        TalkLine(w: 0, n: L("shop.extra.talk.demo.boss"), x: L("shop.extra.lastwords.demo.2")),
    ] }

    private static let lineSeconds = 2.2, boomSeconds = 1.2

    var body: some View {
        VisibleTimeline(interval: explodes ? 1.0 / 30.0 : 0.5) { tl in
            Canvas { ctx, size in
                let W = DanmakuConfig.width, H = DanmakuConfig.height
                let s = size.width / W
                let cycle = Double(lines.count) * Self.lineSeconds + (explodes ? Self.boomSeconds : 0)
                let t = tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: cycle)
                let talking = t < Double(lines.count) * Self.lineSeconds
                let side = EnemyArt.bossPoints(size: 1) * s
                let bossCenter = CGPoint(x: W / 2 * s, y: H * 0.18 * s)
                // ボス(上)・自機(下)の目印。爆発のあいだは、ボスを消す
                if talking {
                    ctx.fill(GameBossShape().path(in: CGRect(x: bossCenter.x - side / 2, y: bossCenter.y - side / 2, width: side, height: side)),
                             with: .color(GameStyle.pinkColor.opacity(0.5)), style: FillStyle(eoFill: true))
                }
                ctx.draw(Image(uiImage: SpriteFactory.shipImage(.classic)), in: CGRect(x: W / 2 * s - 10 * s, y: (H - 60) * s, width: 20 * s, height: 24 * s))
                guard talking else {
                    // 撃破の演出「爆発」: 金色の輪(半径150・太さ6・0.55秒)と、桃色の輪(半径100・太さ4・0.45秒)
                    let e = t - Double(lines.count) * Self.lineSeconds
                    for (r, w, d, c) in [(150.0, 6.0, 0.55, Color(UIColor(hex: 0xFFD166))), (100.0, 4.0, 0.45, Color(UIColor(hex: 0xFF6B9D)))] where e < d {
                        // ゲームは半径4の輪を、最後に半径 r になるまで拡大する(線の太さも同じ倍率で太る)
                        let k = e / d
                        let scale = 1 + (r / 4 - 1) * k
                        let rr = 4 * scale * s
                        ctx.stroke(Path(ellipseIn: CGRect(x: bossCenter.x - rr, y: bossCenter.y - rr, width: rr * 2, height: rr * 2)),
                                   with: .color(c.opacity(1 - k)), lineWidth: w * scale * s)
                    }
                    // 画面の白い光(0.35秒。最初の2割で 0.55 まで明るくなり、残りで消える)
                    if e < 0.35 {
                        let a = e < 0.07 ? 0.55 * e / 0.07 : 0.55 * (1 - (e - 0.07) / 0.28)
                        ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white.opacity(a)))
                    }
                    return
                }
                let line = lines[Int(t / Self.lineSeconds) % lines.count]
                let boss = line.w == 0
                // 会話の枠: ゲームと同じく、ボスは上から 150、自機は下から 120 の位置が枠の中心。幅は画面 - 24、高さ 88
                let cy = boss ? 150.0 : H - 120
                let rect = CGRect(x: 12 * s, y: (cy - 44) * s, width: (W - 24) * s, height: 88 * s)
                let color = boss ? Color(red: 1, green: 0.36, blue: 0.62) : Color(red: 0.45, green: 0.85, blue: 1)
                let path = RoundedRectangle(cornerRadius: 10 * s).path(in: rect)
                ctx.fill(path, with: .color(Color(white: 0.04, opacity: 0.88)))
                ctx.stroke(path, with: .color(color), lineWidth: 2 * s)
                let left = rect.minX + 12 * s
                if let n = line.n {
                    ctx.draw(Text(n).font(.system(size: 13 * s, weight: .heavy)).foregroundColor(color), at: CGPoint(x: left, y: (cy - 38) * s), anchor: .topLeading)
                }
                let textY = cy - (line.n == nil ? 34 : 18)
                ctx.draw(Text(line.x).font(.system(size: 15 * s, weight: .bold)).foregroundColor(.white), in: CGRect(x: left, y: textY * s, width: (W - 52) * s, height: 44 * s))
                ctx.draw(Text("▼").font(.system(size: 11 * s, weight: .heavy)).foregroundColor(Color(Palette.gold)), at: CGPoint(x: rect.maxX - 10 * s, y: rect.maxY - 4 * s), anchor: .bottomTrailing)
            }
        }
        .aspectRatio(DanmakuConfig.width / DanmakuConfig.height, contentMode: .fit)
    }
}

/// ボスの動き「自機を追う」の見本。左右に動く自機を、ゲームと同じ速さ・幅の上限で追う
private struct BossChaseDemo: View {
    var body: some View {
        let ship = SpriteFactory.shipImage(.classic)
        VisibleTimeline(interval: 1.0 / 30.0) { tl in
            Canvas { ctx, size in
                let t = tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 600)
                let s = size.width / DanmakuConfig.width
                let px = BossMoveCards.chaseDemoPlayer(t: t)
                let bx = BossMoveCards.chaseDemoX(t: t)
                let side = EnemyArt.bossPoints(size: 1) * s
                let by = DanmakuConfig.height * 0.18 * s
                ctx.fill(GameBossShape().path(in: CGRect(x: bx * s - side / 2, y: by - side / 2, width: side, height: side)),
                         with: .color(GameStyle.pinkColor), style: FillStyle(eoFill: true))
                ctx.draw(Image(uiImage: ship), in: CGRect(x: px * s - 10 * s, y: size.height - 50 * s, width: 20 * s, height: 24 * s))
            }
        }
        .aspectRatio(DanmakuConfig.width / PatternDemoEngine.fieldHeight, contentMode: .fit)
    }
}

/// 発射台の動き(1.5.4): 円・8の字・ジグザグ・自機を追う。1つずつと、全部入り。左右・上下の往復は無料
/// 発射台を増やす(1.6.3): 1つで置ける発射台が 8 個増える(500円。3つまで)。40 個までのまとめ(1,200円)もある。
/// 遊ぶのは誰でもできる(買うのは作る人だけ)
private struct EmitterSlotShop: View {
    @EnvironmentObject private var cosmetics: CosmeticsStore

    var body: some View {
        let limit = cosmetics.ownership.emitterLimit
        ShopCard(title: "shop.emitters.title", footer: "shop.emitters.footer") {
            CardBody {
                HStack(spacing: 12) {
                    Image(systemName: "square.stack.3d.up.fill").font(.system(size: 22, weight: .heavy)).foregroundStyle(GameStyle.yellow)
                        .frame(width: 34)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("shop.emitters.single").font(.display(15))
                        Text(String(format: L("shop.emitters.now"), limit, DanmakuConfig.maxEmitters)).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if let next = cosmetics.ownership.nextEmitterSlots {
                        PriceButton(product: next)
                    } else {
                        Label("shop.owned", systemImage: "checkmark.seal.fill").font(.footnote.bold()).foregroundStyle(GameStyle.green)
                    }
                }
                .padding(14)
                .accessibilityIdentifier("shop.emitters.single")
                if cosmetics.ownership.showsEmitterPack {
                    CardDivider()
                    PackRow(title: "shop.emitters.pack", singles: Product.emitterSlotRange.map { Product.emitterSlots($0) }, pack: .emitterPack)
                }
            }
        }
    }
}

private struct MoveShop: View {
    private var singles: [Product] { EmitterMove.paid.map { Product.move($0) } }

    var body: some View {
        ShopCard(title: "shop.move.title", footer: "shop.move.footer") {
            VStack(spacing: 10) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) { ForEach(EmitterMove.paid, id: \.self) { MoveTile(move: $0) } }
                        .padding(.horizontal, 2).padding(.vertical, 2)
                }
                CardBody { PackRow(title: "shop.move.pack", singles: singles, pack: .movePack) }
            }
        }
    }
}

private struct MoveTile: View {
    @EnvironmentObject private var cosmetics: CosmeticsStore
    let move: EmitterMove

    /// 見本の発射台(エディタの見本と同じ計算で動かす)。自機を追う動きは、自機を狙う弾で見せる
    private var demo: Emitter {
        var m = move == .chase ? Emitter(t: .aim, x: 0.5, y: 0.15, e: 60, i: 0.5, c: 3, v: 2.5, r: 20, k: 1)
                               : Emitter(t: .ring, x: 0.5, y: 0.18, e: 60, i: 0.45, c: 8, v: 2, r: 9, k: 2)
        m.mv = move.rawValue
        return m
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            EmitterPreview(emitter: demo, isBoss: false, look: PreviewLook())
                .background(GameStyle.night, in: PixelRect(cornerRadius: 12))
                .clipShape(PixelRect(cornerRadius: 12))
            Text(L(move.nameKey)).font(.display(16))
            Text(L("shop.move.\(move.productKey)")).font(.caption).foregroundStyle(.secondary)
                .frame(minHeight: 44, alignment: .topLeading).fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                if cosmetics.ownership.has(move) {
                    Label("shop.owned", systemImage: "checkmark.seal.fill").font(.footnote.bold()).foregroundStyle(GameStyle.green)
                } else {
                    PriceButton(product: .move(move))
                }
            }
        }
        .padding(12)
        .frame(width: 200)
        .background(GameStyle.panel, in: PixelRect(cornerRadius: 18))
        .overlay(PixelRect(cornerRadius: 18).stroke(GameStyle.edge, lineWidth: 1.5))
    }
}

private struct PatternTile: View {
    @EnvironmentObject private var cosmetics: CosmeticsStore
    let pattern: Pattern
    var packOnly = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            PatternDemo(pattern: pattern)
                .aspectRatio(PatternDemoEngine.fieldWidth / PatternDemoEngine.fieldHeight(for: pattern), contentMode: .fit)
                .background(GameStyle.night, in: PixelRect(cornerRadius: 12))
                .clipShape(PixelRect(cornerRadius: 12))
            Text(L("pattern.\(pattern.rawValue)")).font(.display(16))
            Text(L("shop.pattern.\(pattern.rawValue)")).font(.caption).foregroundStyle(.secondary)
                .frame(minHeight: 44, alignment: .topLeading).fixedSize(horizontal: false, vertical: true)
            if pattern == .bubble {
                // 膨らむ泡を持っている人の特典(1.6.0): 弾をだんだん大きく・小さくする設定も使える
                Label("shop.bubble.bonus", systemImage: "gift.fill").font(.caption2.bold()).foregroundStyle(GameStyle.yellow)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !packOnly {
                HStack {
                    Spacer()
                    if cosmetics.ownership.has(pattern) {
                        Label("shop.owned", systemImage: "checkmark.seal.fill").font(.footnote.bold()).foregroundStyle(GameStyle.green)
                    } else {
                        PriceButton(product: .pattern(pattern))
                    }
                }
            }
        }
        .padding(12)
        .frame(width: 200)
        .background(GameStyle.panel, in: PixelRect(cornerRadius: 18))
        .overlay(PixelRect(cornerRadius: 18).stroke(GameStyle.edge, lineWidth: 1.5))
    }
}

/// そのパターンを、実際のゲームと同じ計算で動かして見せる(DanmakuCore の emit をそのまま使う)
private struct PatternDemo: View {
    let pattern: Pattern
    @State private var engine = PatternDemoEngine()

    var body: some View {
        let images = SpriteFactory.bulletImages(.classic)
        let boomerangs = SpriteFactory.boomerangImages(.classic)
        let ship = SpriteFactory.shipImage(.classic)
        VisibleTimeline(interval: 1.0 / 30.0) { tl in
            Canvas { ctx, size in
                engine.advance(to: tl.date, pattern: pattern)
                // 縦横同じ倍率で描く(実際の画面の一部。幅 360 を枠いっぱいに使う)
                let s = size.width / CGFloat(PatternDemoEngine.fieldWidth)
                // 弾・自機・ボスは、ゲームと同じ大きさ(弾 12×12、自機 20×24、ボス = 中サイズの 48)
                let c = engine.source
                let bossSide = EnemyArt.bossPoints(size: 1) * s
                ctx.fill(GameBossShape().path(in: CGRect(x: c.x * s - bossSide / 2, y: c.y * s - bossSide / 2, width: bossSide, height: bossSide)),
                         with: .color(GameStyle.pinkColor), style: FillStyle(eoFill: true))
                let p = engine.player
                ctx.draw(Image(uiImage: ship), in: CGRect(x: p.x * s - 10 * s, y: p.y * s - 12 * s, width: 20 * s, height: 24 * s))
                for b in engine.bullets {
                    ctx.drawBullet(b, images: images, boomerangs: boomerangs, colors: Skin.of(.classic).bulletColors, scale: s,
                                   time: tl.date.timeIntervalSinceReferenceDate)
                }
            }
        }
    }
}

/// ショップの見本用に、ゲーム本体と同じ計算(Emit.emit と Bullet.advance)で弾を動かす。複数の発射台も扱える
final class PatternDemoEngine {
    /// 見せる範囲(論理px)。実際の画面は 360×540 で、その上の 360×fieldHeight を縦横同じ倍率で見せる
    static let fieldWidth = 360.0
    static let fieldHeight = 330.0
    /// 弾幕パック4は、画面の下の端・画面全体を使うので、ゲームと同じ 540 の高さで見せる
    static func fieldHeight(for p: Pattern) -> Double { p.isPack4 ? DanmakuConfig.height : fieldHeight }
    private var height = PatternDemoEngine.fieldHeight

    private var t = 0.0
    private var next: [Double] = []
    private var shot: [Int] = []
    private var rng = Mulberry32(seed: 5)
    private var last: Date?
    private(set) var bullets: [Bullet] = []
    private(set) var player: Point
    var source: Point
    private var emitters: [Emitter] = []
    private var key: AnyHashable?
    private let sweepPlayer: Bool

    /// source: 発射位置、player: 自機の位置、sweepPlayer: 自機を左右に動かす(狙う弾を見せるため)
    init(source: Point = Point(x: 180, y: 50), player: Point = Point(x: 180, y: 290), sweepPlayer: Bool = true) {
        self.source = source
        self.player = player
        self.sweepPlayer = sweepPlayer
    }

    func advance(to now: Date, pattern: Pattern) {
        if key != AnyHashable(pattern) {
            height = Self.fieldHeight(for: pattern)
            player = Point(x: player.x, y: height - 40)
        }
        var m = Emitter.make(pattern, end: 60)
        m.k = pattern == .heart ? 0 : (pattern == .flower ? 3 : pattern == .star ? 2 : 1)
        advance(to: now, emitters: [m], key: pattern)
    }

    func advance(to now: Date, emitters list: [Emitter], key: AnyHashable) {
        if self.key != key {
            emitters = list; self.key = key; bullets = []; t = 0
            next = Array(repeating: 0, count: list.count); shot = Array(repeating: 0, count: list.count)
        }
        let dt = min(0.05, last.map { now.timeIntervalSince($0) } ?? 0)
        last = now
        t += dt
        if sweepPlayer { player = Point(x: 180 + sin(t * 0.8) * 100, y: player.y) }
        for (n, m) in emitters.enumerated() {
            while t >= next[n] {
                Emit.emit(m, shot: shot[n], cx: source.x, cy: source.y, px: player.x, py: player.y, rng: &rng, into: &bullets)
                shot[n] += 1
                next[n] += max(0.05, m.i)
            }
        }
        var w = 0
        var born: [Bullet] = []
        for i in 0..<bullets.count {
            var b = bullets[i]
            // ゲーム本体と同じ動き(止まる・分裂・追尾・加速・反射)
            let motion = b.advance(dt: dt, width: DanmakuConfig.width, playerX: player.x, playerY: player.y)
            if motion == .burst {
                born.append(contentsOf: b.fragments())
                continue
            }
            if motion == .gone { continue }   // 撃ち終わったチャージビーム
            if !b.stepScale(dt: dt) { continue }
            if b.x < -20 || b.x > DanmakuConfig.width + 20 || b.y < -20 || b.y > height + 20 { continue }
            bullets[w] = b; w += 1
        }
        bullets.removeSubrange(w...)
        bullets.append(contentsOf: born)
    }
}


/// ボスの販売カード。待機アニメと覚醒した姿を見せる。買うと、公開するステージで使える(置いて試すのは、買う前からできる)
/// 期間の全部入り(例: クリスマスパック)。その期間のボスと雑魚の見た目を、単品で全部買うより安く
private struct SeasonPackCard: View {
    let season: SaleSeason
    @EnvironmentObject private var cosmetics: CosmeticsStore

    var body: some View {
        ShopCard(title: LocalizedStringKey(L("shop.pack.\(season.rawValue).title")), footer: "shop.pack.footer") {
            CardBody {
                VStack(alignment: .leading, spacing: 10) {
                    Text(LocalizedStringKey(L("shop.pack.\(season.rawValue).desc"))).font(.system(size: 15, weight: .heavy)).foregroundStyle(GameStyle.yellow)
                    ForEach(BossCharacter.allCases.filter { $0.season == season }, id: \.self) { b in
                        Label(L("enemy.boss.\(b.rawValue)"), systemImage: "checkmark.circle.fill").font(.system(size: 13, weight: .semibold)).foregroundStyle(GameStyle.text)
                    }
                    ForEach(MookPack.allCases.filter { $0.season == season }, id: \.self) { m in
                        Label(L("shop.mooks.\(m.productKey).title"), systemImage: "checkmark.circle.fill").font(.system(size: 13, weight: .semibold)).foregroundStyle(GameStyle.text)
                    }
                    if PaidShip.allCases.contains(where: { $0.season == season }) {
                        Label(PaidShip.allCases.filter { $0.season == season }.map { ShipSkin.name($0.rawValue) }.joined(separator: " / "), systemImage: "checkmark.circle.fill")
                            .font(.system(size: 13, weight: .semibold)).foregroundStyle(GameStyle.text)
                    }
                    ForEach(Theme.paid.filter { $0.season == season }, id: \.self) { t in
                        Label(String(format: L("shop.pack.theme"), L(t.nameKey)), systemImage: "checkmark.circle.fill").font(.system(size: 13, weight: .semibold)).foregroundStyle(GameStyle.text)
                    }
                    Label("shop.boss.seasonal", systemImage: "snowflake").font(.system(size: 12, weight: .heavy)).foregroundStyle(GameStyle.cyanColor)
                    HStack {
                        Spacer()
                        if cosmetics.ownership.canBuy(.seasonPack(season)) { PriceButton(product: .seasonPack(season)) }
                        else { Label("shop.owned", systemImage: "checkmark.seal.fill").font(.footnote.bold()).foregroundStyle(GameStyle.green) }
                    }
                }
                .padding(14)
                .background(GameStyle.yellow.opacity(0.10))
            }
        }
        .accessibilityIdentifier("shop.pack.\(season.rawValue)")
    }
}

/// 買って手に入れる、ドット絵の自機(1機ずつ)。買うと、自機の選択(招待の画面の「自機」)と、ステージの見た目で選べる
private struct PaidShipSection: View {
    @EnvironmentObject private var cosmetics: CosmeticsStore
    @EnvironmentObject private var seasons: SeasonConfig

    var body: some View {
        ShopCard(title: "shop.ships.title", footer: "shop.ships.footer") {
            CardBody {
                let list = PaidShip.allCases.filter { $0.onShelf(seasons.open) || cosmetics.ownership.has($0) }
                ForEach(Array(list.enumerated()), id: \.element) { i, ship in
                    if i > 0 { CardDivider() }
                    HStack(spacing: 12) {
                        SkinThumb(id: ship.rawValue).frame(width: 56, height: 56)
                            .background(GameStyle.night, in: PixelRect(cornerRadius: 10))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(ShipSkin.name(ship.rawValue)).font(.system(size: 15, weight: .heavy)).foregroundStyle(GameStyle.text)
                            if ship.season != nil {
                                Label("shop.boss.seasonal", systemImage: "snowflake").font(.system(size: 11, weight: .heavy)).foregroundStyle(GameStyle.cyanColor)
                            }
                        }
                        Spacer(minLength: 0)
                        if cosmetics.ownership.has(ship) {
                            if cosmetics.shipSkin == ship.rawValue { EquippedLabel() }
                            else { EquipButton { gameTap(); cosmetics.selectSkin(ship.rawValue) } }
                        } else {
                            PriceButton(product: .ship(ship))
                        }
                    }
                    .padding(12)
                    .accessibilityIdentifier("shop.ship.\(ship.rawValue)")
                }
            }
        }
    }
}

/// 雑魚の見た目のセット(ステージ作りで、雑魚の見た目に選べる。公開するのに持っている必要がある)
private struct MookShopCard: View {
    let pack: MookPack
    @EnvironmentObject private var cosmetics: CosmeticsStore

    var body: some View {
        ShopCard(title: LocalizedStringKey(L("shop.mooks.\(pack.productKey).title")), footer: "shop.mooks.footer") {
            CardBody {
                VStack(alignment: .leading, spacing: 12) {
                    Text(LocalizedStringKey(L("shop.mooks.\(pack.productKey).desc"))).font(.system(size: 15, weight: .heavy)).foregroundStyle(GameStyle.yellow)
                    HStack(spacing: 14) {
                        ForEach(Array(pack.looks), id: \.self) { n in
                            VStack(spacing: 4) {
                                Image(uiImage: EnemyArt.mookImage(look: n, size: 2)).resizable().interpolation(.none).frame(width: 48, height: 48)
                                Text(L("enemy.mook.\(n)")).font(.system(size: 10, weight: .heavy)).foregroundStyle(GameStyle.text.opacity(0.75)).lineLimit(1).minimumScaleFactor(0.6)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity)
                    .background(GameStyle.night, in: PixelRect(cornerRadius: 12))
                    if pack.season != nil {
                        VStack(alignment: .leading, spacing: 4) {
                            Label("shop.boss.seasonal", systemImage: "snowflake").font(.system(size: 12, weight: .heavy)).foregroundStyle(GameStyle.cyanColor)
                            Text("shop.mooks.seasonal.note").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    HStack {
                        Spacer()
                        if cosmetics.ownership.has(pack) { Label("shop.owned", systemImage: "checkmark.circle.fill").font(.footnote.bold()).foregroundStyle(GameStyle.green) }
                        else { PriceButton(product: .mooks(pack)) }
                    }
                }
                .padding(14)
            }
        }
        .accessibilityIdentifier("shop.mooks.\(pack.productKey)")
    }
}

private struct BossShopCard: View {
    let boss: BossCharacter
    @EnvironmentObject private var cosmetics: CosmeticsStore
    @EnvironmentObject private var ads: AdsService
    @EnvironmentObject private var purchases: PurchaseService
    /// チケットを使う前の確認(チケットは1枚しかないので、押し間違いを防ぐ)
    @State private var confirmTicket = false
    /// お試しで戦うステージ(広告を見たあとに出す)
    @State private var trialStage: TrialPlay?
    @State private var trialBusy = false

    var body: some View {
        ShopCard(title: LocalizedStringKey(L("enemy.boss.\(boss.rawValue)")), footer: "shop.boss.footer") {
            CardBody {
                VStack(alignment: .leading, spacing: 12) {
                    Text(L("shop.boss.\(boss.rawValue).desc")).font(.system(size: 15, weight: .heavy)).foregroundStyle(GameStyle.yellow)
                    HStack(spacing: 0) {
                        sprite(awakened: false)
                        sprite(awakened: true)
                    }
                    .frame(maxWidth: .infinity)
                    .background(GameStyle.night, in: PixelRect(cornerRadius: 12))
                    Text(L("shop.boss.\(boss.rawValue).moves")).font(.caption).foregroundStyle(.secondary)
                    if boss.season != nil {
                        // 期間限定: 買えるのは期間中だけ。買ったあとは、ずっと使える。永久買い切りパックにも入っている
                        VStack(alignment: .leading, spacing: 4) {
                            Label("shop.boss.seasonal", systemImage: boss.season == .newyear ? "sun.max.fill" : "snowflake").font(.system(size: 12, weight: .heavy)).foregroundStyle(GameStyle.cyanColor)
                            Text("shop.boss.seasonal.note").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityIdentifier("shop.boss.seasonal")
                    }
                    if boss == .santa {
                        // おまけ: ステージの BGM にクリスマスの曲
                        Label("shop.boss.santa.bgm", systemImage: "music.note").font(.system(size: 12, weight: .heavy)).foregroundStyle(GameStyle.cyanColor)
                    }
                    if boss == .dragon {
                        // おまけ: ステージの BGM に竜王の曲 2 つ
                        Label("shop.boss.dragon.bgm", systemImage: "music.note").font(.system(size: 12, weight: .heavy)).foregroundStyle(GameStyle.cyanColor)
                    }
                    if !cosmetics.ownership.has(boss) { trialButton }
                    // チケットの枚数は上の行に分ける(ボタン 2 つと同じ行だと、狭い画面で文字が縦に折れる)
                    VStack(alignment: .trailing, spacing: 8) {
                        if cosmetics.ownership.has(boss) {
                            // ボスは「使用中」ではなく「購入済み」(ステージを作るときに選ぶもので、装備するものではない)
                            Label("shop.owned", systemImage: "checkmark.circle.fill")
                                .font(.footnote.bold()).foregroundStyle(GameStyle.green)
                        } else {
                            let ticket = cosmetics.canClaim(boss)
                            if ticket { TicketCount() }
                            if boss.ticketEligible && boss.ticketCost > 1 {
                                // 竜王はチケット 3 枚。足りなくても、何枚で交換できるかは見せる
                                Text(ticket ? String(format: L("shop.boss.ticket.cost"), boss.ticketCost, cosmetics.availableBossClaims)
                                     : String(format: L("shop.boss.ticket.short"), boss.ticketCost, cosmetics.availableBossClaims, boss.ticketCost - cosmetics.availableBossClaims))
                                    .font(.system(size: 12, weight: .heavy)).foregroundStyle(ticket ? GameStyle.green : GameStyle.text.opacity(0.6))
                            }
                            HStack(spacing: 10) {
                                if ticket {
                                    Button { gameTap(); confirmTicket = true } label: {
                                        HStack(spacing: 6) { TicketArtView(height: 16); Text("shop.boss.ticket").lineLimit(1).minimumScaleFactor(0.6) }
                                            .font(.system(size: 15, weight: .heavy)).foregroundStyle(GameStyle.ink)
                                            .padding(.vertical, 8).padding(.horizontal, 12)
                                            .background(KeyCap(fill: GameStyle.green, radius: 10, depth: 3)).padding(.bottom, 3)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityIdentifier("shop.boss.ticket")
                                }
                                PriceButton(product: .boss(boss))
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .padding(14)
            }
        }
        .accessibilityIdentifier("shop.boss.\(boss.productKey)")
        .fullScreenCover(item: $trialStage) { t in
            PlayView(stage: t.stage, title: L("shop.boss.trial.prefix") + t.stage.name, trial: true) { trialStage = nil }
        }
        .gameDialog(LocalizedStringKey(String(format: L("ticket.confirm.title"), L("enemy.boss.\(boss.rawValue)"))), isPresented: $confirmTicket, message: boss.ticketCost > 1 ? LocalizedStringKey(String(format: L("ticket.confirm.message.n"), boss.ticketCost)) : "ticket.confirm.message") {
            [GameDialogAction(title: "ticket.confirm.use") { Task { await cosmetics.claimBossTicket(boss) } }, .cancel()]
        }
    }

    /// 広告を見て、このボスと1回戦ってみる(広告削除の購入者は、広告なし)
    @ViewBuilder private var trialButton: some View {
        let ready = purchases.isPremium || ads.isReady
        VStack(spacing: 4) {
            Button { Task { await startTrial() } } label: {
                Label(purchases.isPremium ? "shop.boss.trial.free" : "shop.boss.trial.ad", systemImage: purchases.isPremium ? "gamecontroller.fill" : "play.rectangle.fill")
                    .font(.system(size: 15, weight: .heavy)).foregroundStyle(GameStyle.ink)
                    .lineLimit(1).minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity).padding(.vertical, 9).padding(.horizontal, 12)
                    .background(KeyCap(fill: GameStyle.reward, radius: 10, depth: 3)).padding(.bottom, 3)
            }
            .buttonStyle(.plain)
            .disabled(!ready || trialBusy)
            .opacity(ready && !trialBusy ? 1 : 0.5)
            .accessibilityIdentifier("shop.boss.trial")
            if !ready { Text("daily.loading").font(.caption2).foregroundStyle(.secondary) }
        }
    }

    private func startTrial() async {
        trialBusy = true
        defer { trialBusy = false }
        if !purchases.isPremium {
            guard await ads.showRewarded() else { return }
        }
        trialStage = TrialPlay(stage: BossTrial.stage(for: boss))
    }

    private func sprite(awakened: Bool) -> some View {
        VisibleTimeline(interval: boss.isGiant ? DragonArt.frameSeconds : (boss.smoothFrameDuration ?? BossSprites.frameDuration)) { tl in
            if let art = BossSprites.shopArt(boss, awakened: awakened) {
                let i = art.frameIndex(at: tl.date.timeIntervalSinceReferenceDate)
                Image(decorative: art.frames[i], scale: 1)
                    .interpolation(.none).resizable().aspectRatio(art.size, contentMode: .fit)
                    .frame(maxWidth: .infinity)
            }
        }
    }
}

/// ボスのお試しで遊ぶステージ(fullScreenCover の item 用)
private struct TrialPlay: Identifiable {
    let id = UUID()
    let stage: Stage
}

extension Notification.Name {
    /// 毎日のごほうびのお知らせを開いた(ショップのごほうびのカードへ)
    static let openDailyReward = Notification.Name("openDailyReward")
}
