import SwiftUI

/// OS の通知の許可の前に、何が届くかを見せて聞く画面(1.7.3)。
/// 限定キャラ・セールなど宣伝にあたるお知らせは、ここではっきり見せて「受け取る」を押してもらったときだけ送れる(Apple の規定 4.5.4)。
/// 届くものを増やすときは、ここの行にも足すこと。OS の許可の画面に似せた絵は出さない
struct NotificationPrimerView: View {
    let accept: () -> Void
    let decline: () -> Void
    @State private var shown = false

    var body: some View {
        ZStack {
            // 外側を押しても閉じない(知らないうちに「今はしない」を選んだことにならないように)
            Color.black.opacity(shown ? 0.6 : 0).ignoresSafeArea()
            VStack(spacing: 0) {
                // 札の上から顔を出すボス
                if let art = BossSprites.art(.fallenAngel, awakened: false) {
                    Image(uiImage: art.still)
                        .interpolation(.none).resizable()
                        // 元の絵(136×112)のちょうど2倍で出し、腰から下は札に隠れたように切る
                        .frame(width: 272, height: 224)
                        .frame(height: 140, alignment: .top).clipped()
                        .accessibilityHidden(true)
                }
                card
            }
            .frame(maxWidth: 340)
            .padding(.horizontal, 28)
            .scaleEffect(shown ? 1 : 0.9).opacity(shown ? 1 : 0)
        }
        .onAppear { withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) { shown = true } }
        .accessibilityAddTraits(.isModal)
    }

    private var card: some View {
        VStack(spacing: 14) {
            Text("notify.primer.title").font(.display(18)).foregroundStyle(GameStyle.text)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 14) {
                row("megaphone.fill", GameStyle.yellow, "notify.primer.events")
                row("gift.fill", GameStyle.green, "notify.primer.daily")
                row("heart.fill", GameStyle.pinkColor, "notify.primer.reactions")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text("notify.primer.message").font(.system(size: 12, weight: .semibold)).foregroundStyle(GameStyle.dim)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 8) {
                Button { answer(accept) } label: {
                    Text("notify.primer.yes").font(.display(15)).lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity).padding(.vertical, 12).padding(.horizontal, 10)
                        .keyCap(GameStyle.accent, radius: 12, depth: 3)
                }
                .buttonStyle(BounceButtonStyle())
                .accessibilityIdentifier("notify.primer.yes")
                Button { answer(decline) } label: {
                    Text("notify.primer.no").font(.display(15)).lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.8)
                        .foregroundStyle(GameStyle.text)
                        .frame(maxWidth: .infinity).padding(.vertical, 12).padding(.horizontal, 10)
                        .background(PixelRect(cornerRadius: 12).fill(GameStyle.panelHi))
                        .overlay(PixelRect(cornerRadius: 12).strokeBorder(GameStyle.edge, lineWidth: 1.5))
                }
                .buttonStyle(BounceButtonStyle())
                .accessibilityIdentifier("notify.primer.no")
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 20)
        .gamePanel(radius: 18, fill: GameStyle.panel, edge: GameStyle.yellow.opacity(0.6))
        .hardShadow(radius: 18, depth: 5)
    }

    /// その場で消してから答える(下へ滑り落ちる標準の動きは使わない。GameDialog と同じ)
    private func answer(_ action: @escaping () -> Void) {
        gameTap()
        withAnimation(.easeOut(duration: 0.12)) { shown = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            var t = Transaction(); t.disablesAnimations = true
            withTransaction(t) { action() }
        }
    }

    private func row(_ symbol: String, _ color: Color, _ text: LocalizedStringKey) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.system(size: 17, weight: .bold)).foregroundStyle(color).frame(width: 26)
            Text(text).font(.system(size: 14, weight: .bold)).foregroundStyle(GameStyle.text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
