#if DEBUG
import DanmakuCore
import ImageIO
import UIKit
import UniformTypeIdentifiers

/// 画面確認用(製品ビルドには入らない): 1.7.0 の新しい機能を使ったステージ
enum Demo170 {
    /// 色のちがう3コマの GIF を作って、写真を選んだときと同じ道すじで登録する(ふだん・攻撃・移動)
    @MainActor static func installGifs() -> Bool {
        func gif(_ colors: [UIColor]) -> Data {
            let out = NSMutableData()
            guard let dst = CGImageDestinationCreateWithData(out, UTType.gif.identifier as CFString, colors.count, nil) else { return Data() }
            for c in colors {
                let img = UIGraphicsImageRenderer(size: CGSize(width: 200, height: 160)).image { x in
                    c.setFill(); x.fill(CGRect(x: 0, y: 0, width: 200, height: 160))
                    UIColor.white.setFill(); x.fill(CGRect(x: 80, y: 40, width: 40, height: 80))
                }
                CGImageDestinationAddImage(dst, img.cgImage!, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 0.3]] as CFDictionary)
            }
            CGImageDestinationFinalize(dst)
            return out as Data
        }
        let sets: [(CustomAnimState, [UIColor])] = [(.idle, [.systemBlue, .systemTeal, .systemIndigo]), (.attack, [.systemRed, .systemOrange]), (.move, [.systemGreen, .systemYellow])]
        var ok = true
        for slot in CustomSlot.allCases {
            for (state, colors) in sets where slot.animStates.contains(state) {
                ok = CosmeticsStore.shared.setCustomAnim(gif(colors), for: slot, state: state) && CustomAnimStore.frames(slot, state: state).count == colors.count && ok
            }
        }
        return ok
    }

    static func draft(_ n: Int) -> Draft {
        var d = Draft()
        d.name = "demo170-\(n)"; d.authorName = "demo"
        func em(_ t: Pattern, _ x: Double, _ y: Double, _ i: Double, _ c: Int, _ v: Double, _ r: Double, _ k: Int, _ edit: (inout Emitter) -> Void = { _ in }) -> Emitter {
            var m = Emitter(t: t, x: x, y: y, e: 60, i: i, c: c, v: v, r: r, k: k)
            edit(&m)
            return m
        }
        d.duration = 60
        switch n {
        case 0:   // 弾の演出
            d.emitters = [
                em(.ring, 0.2, 0.2, 1.2, 10, 1.6, 9, 1) { $0.fx = BulletFx([.longTail, .birth]).rawValue },
                em(.ring, 0.5, 0.35, 1.4, 8, 1.4, 9, 2) { $0.fx = BulletFx.spin.rawValue; $0.sh = 3 },
                em(.ring, 0.8, 0.2, 1.2, 10, 1.6, 9, 0) { $0.fx = BulletFx([.hue, .shortTail]).rawValue },
                em(.ring, 0.5, 0.6, 1.6, 8, 1.2, 9, 3) { $0.fx = BulletFx.pulse.rawValue },
            ]
            d.mooks = 1; d.mmo = EnemyMotion.spin.rawValue
        case 1:   // 発射台から発射台
            d.emitters = [em(.ring, 0.5, 0.25, 2.6, 5, 0.9, 20, 1), em(.ring, 0.5, 0.25, 0.7, 6, 1.4, 12, 2) { $0.cr = 1 }]
        case 2:   // パック5と、ボスの絵の動き・段階ごとの位置
            d.mode = .boss; d.bossHp = 400; d.bossMove = 0; d.bmo = EnemyMotion.tilt.rawValue
            d.hx = [0.5, 0.25, 0.75]; d.hy = [0.2, 0.2, 0.2]
            d.emitters = [em(.wideBeam, 0.5, 0.2, 3, 1, 2, 60, 4), em(.needleRing, 0.5, 0.2, 1, 12, 2.6, 8, 1), em(.spinBeam, 0.5, 0.2, 4.2, 3, 2, 40, 2) { $0.bs = 2; $0.bw = 60 }]
        case 4:   // 動くじぶんの画像: 雑魚と自機
            d.emitters = [em(.ring, 0.3, 0.2, 1.4, 6, 1.2, 9, 1), em(.ring, 0.7, 0.2, 1.4, 6, 1.2, 9, 2) { $0.mv = 1 }]
            d.mooks = 2; d.customMook = true; d.customShip = true
        case 5:   // 動くじぶんの画像: ボス
            d.mode = .boss; d.bossHp = 400; d.customBoss = true; d.bossSize = 2
            d.emitters = [em(.ring, 0.5, 0.2, 1.6, 10, 1.6, 9, 1)]
        case 10..<18:   // パック5を1つずつ(ボス戦)
            let p = Pattern.pack5[n - 10]
            var m = Emitter(t: .ring, x: 0.5, y: 0.2, e: 60)
            m.changePattern(to: p)
            m.fx = Emitter.beamPatterns.contains(p) ? nil : BulletFx([.shortTail]).rawValue
            d.mode = .boss; d.bossHp = 400; d.emitters = [m]
        case 20..<26:   // 前からある弾幕が変わっていないか(ボス戦・くの字つき)
            let old: [DanmakuCore.Pattern] = [.swirl, .sweep, .chargeBeam, .bounceBall, .trackLaser, .split]
            var m = Emitter(t: .ring, x: 0.5, y: 0.2, e: 60)
            m.changePattern(to: old[n - 20])
            if n % 2 == 0 { m.sh = 1 }
            d.mode = .boss; d.bossHp = 400; d.emitters = [m]
        case 100..<144:   // 1.8.0: 羊王。100 + 技の番号 × 4 + 姿(0〜3)。140〜143 は、技10個を全部(姿 0〜3)。ダメージ勝負(ボスが倒れない)
            let k = n - 100, form = k % 4, mv = k / 4
            d.mode = .damage; d.duration = 120; d.bossMove = 0; d.bossLook = BossCharacter.sheep.rawValue
            d.lifeMode = .lives; d.lifeCount = 9
            d.forms = [form, form, form]
            let moves = mv >= 10 ? DanmakuCore.Pattern.sheep : [DanmakuCore.Pattern.sheep[mv]]
            d.emitters = moves.map { p in var m = Emitter.make(p, end: 120); m.i = 0.5; return m }
        case 30:  // 必殺技の名前を付けた段階で覚醒する(覚醒の演出のあとに、名前が出る)
            d.mode = .boss; d.bossHp = 1500; d.bossMove = 0; d.bossLook = BossCharacter.fallenAngel.rawValue; d.awaken = 2
            d.phaseInfo = [PhaseInfo(), PhaseInfo(n: "TEST ARTS", sp: true), PhaseInfo()]
            d.emitters = [em(.ring, 0.95, 0.1, 6, 1, 1, 9, 1)]
        default:   // 編集: ロック・弾に乗せる
            d.emitters = [em(.ring, 0.5, 0.25, 1.6, 6, 1.2, 20, 1) { $0.lk = ["i", "c"]; $0.fx = BulletFx([.shortTail, .hue]).rawValue },
                          em(.ring, 0.5, 0.25, 0.7, 6, 1.4, 12, 2) { $0.cr = 1 }]
        }
        return d
    }
}
#endif
